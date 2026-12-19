import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recipe_test_support.dart';

class _Storage extends TokenStorage {
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Object? body;
  int status = 200;
  bool offline = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException.connectionTimeout(
        requestOptions: options,
        timeout: const Duration(seconds: 12),
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late ApiClient api;
  late RecipesRepository repository;
  setUp(() {
    adapter = _Adapter();
    api = ApiClient(tokenStorage: _Storage());
    api.dio.httpClientAdapter = adapter;
    repository = ApiRecipesRepository(api);
  });
  tearDown(() => api.dio.close(force: true));
  test(
    'list uses shared JWT, pageSize, uppercase scope, search without groupId',
    () async {
      adapter.body = recipePageJson([recipeJson()], page: 2, total: 21);
      final result = await repository.getRecipes(
        const RecipeQuery(page: 2, scope: RecipeScope.GROUP, search: ' canh '),
      );
      final request = adapter.requests.single;
      expect(request.uri.path, '/it4788/recipes');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.queryParameters, {
        'page': 2,
        'pageSize': 20,
        'scope': 'GROUP',
        'search': 'canh',
      });
      expect(result.items.single.name, 'Canh rau');
    },
  );
  test('detail reads direct response without data wrapper', () async {
    adapter.body = recipeJson(groupId: null);
    final result = await repository.getRecipe('recipe-1');
    expect(adapter.requests.single.uri.path, '/it4788/recipes/recipe-1');
    expect(result.scope, RecipeScope.COMMON);
  });
  test(
    'create sends decimal strings and ingredients with no client group/user id',
    () async {
      adapter.body = recipeJson();
      await repository.create(
        CreateRecipe(
          name: ' Canh ',
          scope: RecipeScope.COMMON,
          servings: '2.50',
          instructionsHtml: '<p>Nấu</p>',
          ingredients: [
            const RecipeIngredientInput(
              foodId: 'food-1',
              unitId: 'unit-1',
              quantity: '0.125',
              sortOrder: 0,
              note: 'Thái nhỏ',
            ),
          ],
        ),
      );
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.data, {
        'name': 'Canh',
        'scope': 'COMMON',
        'servings': '2.50',
        'instructionsHtml': '<p>Nấu</p>',
        'ingredients': [
          {
            'foodId': 'food-1',
            'unitId': 'unit-1',
            'quantity': '0.125',
            'sortOrder': 0,
            'note': 'Thái nhỏ',
          },
        ],
      });
    },
  );
  test('patch omission preserves ingredients/html/images while explicit null clears', () async {
    adapter.body = recipeJson();
    await repository.update('recipe-1', UpdateRecipe(name: 'Mới'));
    expect(adapter.requests.last.method, 'PATCH');
    expect(adapter.requests.last.data, {'name': 'Mới'});
    await repository.update(
      'recipe-1',
      UpdateRecipe(
        instructionsHtml: const RecipeChange.set(null),
        servings: const RecipeChange.set(null),
        ingredients: [],
      ),
    );
    expect(adapter.requests.last.data, {
      'instructionsHtml': null,
      'servings': null,
      'ingredients': [],
    });
  });
  test(
    'delete validates acknowledgement instead of pretending success',
    () async {
      adapter.body = {'deleted': true};
      await repository.remove('recipe-1');
      expect(adapter.requests.last.method, 'DELETE');
      adapter.body = {'deleted': false};
      await expectLater(repository.remove('recipe-1'), throwsFormatException);
    },
  );
  test(
    '403/400 and network mutations are not retried or replaced with fixtures',
    () async {
      for (final status in [403, 400, 500]) {
        adapter.status = status;
        adapter.body = {'message': 'failure'};
        await expectLater(
          repository.update('recipe-1', UpdateRecipe(name: 'X')),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', status),
          ),
        );
      }
      adapter.offline = true;
      await expectLater(
        repository.create(CreateRecipe(name: 'X', ingredients: [])),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'status', isNull),
        ),
      );
      expect(adapter.requests.length, 4);
    },
  );
  test('malformed recipe response fails without mocked fallback', () async {
    adapter.body = {'data': recipeJson()};
    await expectLater(repository.getRecipe('recipe-1'), throwsFormatException);
    adapter.body = recipeJson()..['servings'] = 2;
    await expectLater(repository.getRecipe('recipe-1'), throwsFormatException);
  });
}
