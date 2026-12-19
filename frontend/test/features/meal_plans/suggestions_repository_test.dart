import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'suggestions_test_support.dart';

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
  late ApiClient api;
  late _Adapter adapter;
  late MealSuggestionsRepository meals;
  late ShoppingSuggestionsRepository shopping;
  setUp(() {
    api = ApiClient(tokenStorage: _Storage());
    adapter = _Adapter();
    api.dio.httpClientAdapter = adapter;
    meals = ApiMealSuggestionsRepository(api);
    shopping = ApiShoppingSuggestionsRepository(api);
  });
  tearDown(() => api.dio.close(force: true));
  test('meal preview uses shared JWT and exact POST body without group/page fields', () async {
    adapter.body = mealPreviewJson();
    final result = await meals.preview(const MealSuggestionsQuery());
    expect(result.suggestions.single.recipeName, 'Canh rau');
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/it4788/meal-suggestions/preview');
    expect(request.data, {'maxResults': 10});
    expect(request.queryParameters, isEmpty);
    expect(request.headers['Authorization'], 'Bearer test-token');
  });
  test('meal request retains exact servings string; rounded zero/large aggregate response is valid', () async {
    adapter.body = mealPreviewJson(
      suggestions: [
        suggestedMealJson(
          ingredients: [
            suggestedIngredientJson()
              ..['required'] = '99999999999999999999.000'
              ..['missing'] = '0.000',
          ],
        )..['requestedServings'] = '0.00',
      ],
    );
    final result = await meals.preview(
      const MealSuggestionsQuery(maxResults: 1, servings: '0.0001'),
    );
    expect(adapter.requests.single.data, {
      'maxResults': 1,
      'servings': '0.0001',
    });
    expect(result.suggestions.single.ingredients.single.missing, '0.000');
  });
  test('shopping preview posts date-only range and parses allocated stock, never writes a list', () async {
    adapter.body = shoppingPreviewJson();
    final result = await shopping.preview(suggestionPeriod);
    expect(result.suggestions.single.availableUsed, '3.000');
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/it4788/shopping-suggestions/preview');
    expect(request.data, {'from': '2026-12-20', 'to': '2026-12-26'});
    expect(request.queryParameters, isEmpty);
  });
  test('period mismatch is rejected instead of displaying results under the requested dates', () async {
    adapter.body = shoppingPreviewJson(
      period: const ShoppingSuggestionsQuery(
        from: '2026-12-01',
        to: '2026-12-10',
      ),
    );
    await expectLater(
      shopping.preview(suggestionPeriod),
      throwsFormatException,
    );
  });
  test(
    'invalid max/date order/servings fail before any HTTP request',
    () async {
      await expectLater(
        meals.preview(const MealSuggestionsQuery(maxResults: 51)),
        throwsFormatException,
      );
      await expectLater(
        meals.preview(const MealSuggestionsQuery(servings: '0')),
        throwsFormatException,
      );
      await expectLater(
        shopping.preview(
          const ShoppingSuggestionsQuery(from: '2026-12-26', to: '2026-12-20'),
        ),
        throwsFormatException,
      );
      expect(adapter.requests, isEmpty);
    },
  );
  test('status errors/network failure do not retry previews or return fixture success', () async {
    for (final status in [400, 403, 409, 500]) {
      adapter.status = status;
      adapter.body = {
        'message': ['server error', 'detail'],
      };
      await expectLater(
        meals.preview(const MealSuggestionsQuery()),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'status',
            status,
          ),
        ),
      );
    }
    adapter.offline = true;
    await expectLater(
      shopping.preview(suggestionPeriod),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'status',
          isNull,
        ),
      ),
    );
    expect(adapter.requests, hasLength(5));
    expect(
      adapter.requests.every((request) => request.path.endsWith('/preview')),
      isTrue,
    );
  });
  test('malformed direct response, numeric quantities or changed policy remain errors', () async {
    for (final body in [
      {'data': mealPreviewJson()},
      mealPreviewJson(
        suggestions: [
          suggestedMealJson(
            ingredients: [suggestedIngredientJson()..['required'] = 2],
          ),
        ],
      ),
      mealPreviewJson()
        ..['policy'] = (mealPolicyJson()..['mutation'] = 'mutates inventory'),
    ]) {
      adapter.body = body;
      await expectLater(
        meals.preview(const MealSuggestionsQuery()),
        throwsFormatException,
      );
    }
    adapter.body = {'data': shoppingPreviewJson()};
    await expectLater(
      shopping.preview(suggestionPeriod),
      throwsFormatException,
    );
  });
  test('server result count cannot exceed requested maximum', () async {
    adapter.body = mealPreviewJson(
      suggestions: [
        suggestedMealJson(),
        suggestedMealJson(id: 'recipe-2'),
      ],
    );
    await expectLater(
      meals.preview(const MealSuggestionsQuery(maxResults: 1)),
      throwsFormatException,
    );
  });
}
