import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'meal_plan_test_support.dart';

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
  late MealPlansRepository repository;
  setUp(() {
    adapter = _Adapter();
    api = ApiClient(tokenStorage: _Storage());
    api.dio.httpClientAdapter = adapter;
    repository = ApiMealPlansRepository(api);
  });
  tearDown(() => api.dio.close(force: true));
  test(
    'list uses shared JWT and domain pageSize/range/status without groupId',
    () async {
      adapter.body = mealPageJson([mealPlanJson()], page: 2, total: 41);
      final page = await repository.getPlans(
        const MealPlanQuery(
          from: '2026-12-01',
          to: '2026-12-31',
          status: MealPlanStatus.PLANNED,
          page: 2,
        ),
      );
      final request = adapter.requests.single;
      expect(request.uri.path, '/it4788/meal-plans');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.queryParameters, {
        'from': '2026-12-01',
        'to': '2026-12-31',
        'status': 'PLANNED',
        'page': 2,
        'pageSize': 20,
      });
      expect(page.items.single.items.last.draft.recipe?.name, 'Canh rau');
    },
  );
  test('create sends exclusive food/recipe targets and exact decimal/date-only fields', () async {
    adapter.body = mealPlanJson();
    await repository.create(
      CreateMealPlan(
        plannedDate: '2026-12-20',
        mealPeriod: MealPeriod.DINNER,
        note: 'Cả nhà',
        items: [
          const MealPlanItemInput(
            foodId: 'food-1',
            unitId: 'unit-1',
            quantity: '0.125',
            sortOrder: 0,
          ),
          const MealPlanItemInput(
            recipeId: 'recipe-1',
            servings: '4.50',
            sortOrder: 1,
          ),
        ],
      ),
    );
    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.data, {
      'plannedDate': '2026-12-20',
      'mealPeriod': 'DINNER',
      'note': 'Cả nhà',
      'items': [
        {
          'foodId': 'food-1',
          'unitId': 'unit-1',
          'quantity': '0.125',
          'sortOrder': 0,
        },
        {'recipeId': 'recipe-1', 'servings': '4.50', 'sortOrder': 1},
      ],
    });
  });
  test(
    'detail direct response and metadata PATCH do not replace items',
    () async {
      adapter.body = mealPlanJson();
      final plan = await repository.getPlan('plan-1');
      expect(adapter.requests.last.uri.path, '/it4788/meal-plans/plan-1');
      expect(plan.plannedDate, '2026-12-20');
      await repository.update(
        'plan-1',
        UpdateMealPlan(plannedDate: '2026-12-21', mealPeriod: MealPeriod.LUNCH),
      );
      expect(adapter.requests.last.method, 'PATCH');
      expect(adapter.requests.last.data, {
        'plannedDate': '2026-12-21',
        'mealPeriod': 'LUNCH',
      });
    },
  );
  test('explicit null note clear and empty replacement stay distinct from omission', () async {
    adapter.body = mealPlanJson();
    await repository.update(
      'plan-1',
      UpdateMealPlan(note: const MealPlanChange.set(null), items: []),
    );
    expect(adapter.requests.single.data, {'note': null, 'items': []});
  });
  test('completion/cancellation use dedicated status route and direct updated plan', () async {
    for (final status in [MealPlanStatus.COMPLETED, MealPlanStatus.CANCELLED]) {
      adapter.body = mealPlanJson(status: status.name);
      final plan = await repository.transition('plan-1', status);
      expect(plan.status, status);
      expect(adapter.requests.last.method, 'PATCH');
      expect(
        adapter.requests.last.uri.path,
        '/it4788/meal-plans/plan-1/status',
      );
      expect(adapter.requests.last.data, {'status': status.name});
    }
  });
  test('network/403/409/500 failures never retry a status mutation or return fixtures', () async {
    for (final status in [403, 409, 500]) {
      adapter.status = status;
      adapter.body = {
        'message': ['failure', 'detail'],
      };
      await expectLater(
        repository.transition('plan-1', MealPlanStatus.COMPLETED),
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
      repository.transition('plan-1', MealPlanStatus.COMPLETED),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'status',
          isNull,
        ),
      ),
    );
    expect(adapter.requests, hasLength(4));
  });
  test('malformed responses and inconsistent transition acknowledgements fail parsing', () async {
    for (final body in [
      {'data': mealPlanJson()},
      mealPlanJson(items: [mealFoodJson()..['quantity'] = 1.25]),
      mealPlanJson(items: [mealRecipeJson()..['recipeId'] = 'other']),
    ]) {
      adapter.body = body;
      await expectLater(repository.getPlan('plan-1'), throwsFormatException);
    }
    adapter.body = mealPlanJson();
    await expectLater(
      repository.transition('plan-1', MealPlanStatus.COMPLETED),
      throwsFormatException,
    );
    adapter.body = mealPlanJson(items: [], status: 'COMPLETED')
      ..['id'] = 'other';
    await expectLater(
      repository.transition('plan-1', MealPlanStatus.COMPLETED),
      throwsFormatException,
    );
  });
  test(
    'invalid query, targets and reopening are rejected before network',
    () async {
      await expectLater(
        repository.getPlans(
          const MealPlanQuery(from: '2026-12-02', to: '2026-12-01'),
        ),
        throwsFormatException,
      );
      await expectLater(
        repository.create(
          CreateMealPlan(
            plannedDate: '2026-12-20',
            mealPeriod: MealPeriod.DINNER,
            items: [
              const MealPlanItemInput(foodId: 'f', recipeId: 'r', sortOrder: 0),
            ],
          ),
        ),
        throwsFormatException,
      );
      await expectLater(
        repository.transition('plan-1', MealPlanStatus.PLANNED),
        throwsFormatException,
      );
      expect(adapter.requests, isEmpty);
    },
  );
}
