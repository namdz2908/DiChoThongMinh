import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_test_support.dart';

class _Storage extends TokenStorage {
  @override
  Future<String?> readAccessToken() async => 'test-access-token';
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
  late CatalogRepository repository;

  setUp(() {
    adapter = _Adapter();
    api = ApiClient(tokenStorage: _Storage());
    api.dio.httpClientAdapter = adapter;
    repository = ApiCatalogRepository(api);
  });
  tearDown(() => api.dio.close(force: true));

  test(
    'uses shared authenticated client and exact catalog query fields',
    () async {
      adapter.body = pageJson([foodJson()], page: 2, limit: 10, total: 11);
      final result = await repository.getFoods(
        const CatalogQuery(
          page: 2,
          pageSize: 10,
          search: ' cà ',
          groupId: 'group-1',
          categoryId: 'category-1',
        ),
      );
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.uri.path, '/it4788/foods');
      expect(request.headers['Authorization'], 'Bearer test-access-token');
      expect(request.queryParameters, {
        'page': 2,
        'limit': 10,
        'search': 'cà',
        'groupId': 'group-1',
        'categoryId': 'category-1',
        'isActive': 'true',
        'sortBy': 'name',
        'sortOrder': 'asc',
      });
      expect(result.pageSize, 10);
      expect(result.items.single.name, 'Cà rốt');
    },
  );

  test(
    'global catalog omits groupId and units never receive family/food filters',
    () async {
      adapter.body = pageJson([categoryJson()]);
      await repository.getCategories(const CatalogQuery());
      expect(
        adapter.requests.last.queryParameters.containsKey('groupId'),
        isFalse,
      );
      adapter.body = pageJson([unitJson()]);
      await repository.getUnits(
        const CatalogQuery(groupId: 'group-1', categoryId: 'category-1'),
      );
      expect(adapter.requests.last.uri.path, '/it4788/units');
      expect(
        adapter.requests.last.queryParameters.containsKey('groupId'),
        isFalse,
      );
      expect(
        adapter.requests.last.queryParameters.containsKey('categoryId'),
        isFalse,
      );
      adapter.body = pageJson([categoryJson()]);
      await repository.getCategories(const CatalogQuery(groupId: 'group-1'));
      expect(adapter.requests.last.queryParameters['groupId'], 'group-1');
    },
  );

  test('food image lookup selects the primary signed URL', () async {
    adapter.body = [
      {'id': 'other', 'isPrimary': false, 'url': 'https://example.test/other'},
      {'id': 'primary', 'isPrimary': true, 'url': 'https://example.test/main'},
    ];
    final url = await repository.getPrimaryFoodImageUrl('food-1');
    expect(url, 'https://example.test/main');
    expect(adapter.requests.single.uri.path, '/it4788/foods/food-1/images');
    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer test-access-token',
    );
  });

  test(
    'food image lookup treats no images as empty and rejects malformed URL',
    () async {
      adapter.body = [];
      expect(await repository.getPrimaryFoodImageUrl('food-1'), isNull);
      adapter.body = [
        {'id': 'primary', 'isPrimary': true, 'url': 'not-a-url'},
      ];
      await expectLater(
        repository.getPrimaryFoodImageUrl('food-1'),
        throwsFormatException,
      );
    },
  );

  test('forbidden and validation errors propagate without retry or fake empty success', () async {
    adapter.status = 403;
    adapter.body = {'message': 'Forbidden'};
    await expectLater(
      repository.getFoods(const CatalogQuery()),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    expect(adapter.requests.length, 1);
    adapter.status = 400;
    adapter.body = {
      'message': ['Tên không hợp lệ', 'Kiểm tra bộ lọc'],
    };
    await expectLater(
      repository.getCategories(const CatalogQuery()),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Tên không hợp lệ\nKiểm tra bộ lọc',
        ),
      ),
    );
  });

  test('timeout and malformed response never become an empty list', () async {
    adapter.offline = true;
    await expectLater(
      repository.getUnits(const CatalogQuery()),
      throwsA(isA<ApiException>()),
    );
    adapter.offline = false;
    adapter.body = {'data': [], 'meta': {}};
    await expectLater(
      repository.getUnits(const CatalogQuery()),
      throwsFormatException,
    );
  });
}
