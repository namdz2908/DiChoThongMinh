import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:flutter_test/flutter_test.dart';

import 'meal_plan_test_support.dart';

void main() {
  test(
    'parses direct foods, complete nested Recipe and immutable item list',
    () {
      final plan = MealPlan.fromJson(mealPlanJson());
      expect(plan.plannedDate, '2026-12-20');
      expect(plan.items.first.draft.quantity, '1.250');
      expect(
        plan.items.last.draft.recipe!.ingredients.single.food.name,
        'Cà rốt',
      );
      expect(plan.items.last.draft.servings, '4');
      expect(() => plan.items.clear(), throwsUnsupportedError);
    },
  );
  test('date-only accepts strict leap dates and Prisma UTC midnight without shifting', () {
    expect(mealDate('2024-02-29T00:00:00.000Z'), '2024-02-29');
    for (final value in [
      '2026-02-29',
      '0000-01-01',
      '2026-04-31',
      '2026-12-20T00:00:00+07:00',
      '2026-12-20T01:00:00Z',
      '20/12/2026',
    ]) {
      expect(() => mealDate(value), throwsFormatException, reason: value);
    }
  });
  test('rejects unknown enums, wrong parent, missing relation and numeric decimals', () {
    for (final data in [
      mealPlanJson()..['status'] = 'UNKNOWN',
      mealPlanJson()..['mealPeriod'] = 'SNACK',
      mealPlanJson(items: [mealFoodJson()..['mealPlanId'] = 'other']),
      mealPlanJson(items: [mealFoodJson()..['food'] = null]),
      mealPlanJson(items: [mealFoodJson()..['quantity'] = 1.25]),
    ]) {
      expect(() => MealPlan.fromJson(data), throwsFormatException);
    }
  });
  test('response rejects both targets and inconsistent foreign keys', () {
    expect(
      () => MealPlan.fromJson(
        mealPlanJson(items: [mealFoodJson()..['recipeId'] = 'recipe-1']),
      ),
      throwsFormatException,
    );
    expect(
      () => MealPlan.fromJson(
        mealPlanJson(items: [mealFoodJson()..['unitId'] = 'other']),
      ),
      throwsFormatException,
    );
    expect(
      () => MealPlan.fromJson(
        mealPlanJson(items: [mealRecipeJson()..['quantity'] = '1']),
      ),
      throwsFormatException,
    );
  });
  test(
    'direct-food request requires positive quantity/unit and forbids servings',
    () {
      for (final input in [
        const MealPlanItemInput(sortOrder: 0),
        const MealPlanItemInput(foodId: 'f', recipeId: 'r', sortOrder: 0),
        const MealPlanItemInput(foodId: 'f', quantity: '1', sortOrder: 0),
        const MealPlanItemInput(
          foodId: 'f',
          unitId: 'u',
          quantity: '0',
          sortOrder: 0,
        ),
        const MealPlanItemInput(
          foodId: 'f',
          unitId: 'u',
          quantity: '1',
          servings: '2',
          sortOrder: 0,
        ),
      ]) {
        expect(input.toJson, throwsFormatException);
      }
      expect(
        const MealPlanItemInput(
          foodId: 'f',
          unitId: 'u',
          quantity: '999999999.999',
          sortOrder: 0,
        ).toJson()['quantity'],
        '999999999.999',
      );
    },
  );
  test('direct-food meal plan supports a custom unit label', () {
    expect(
      const MealPlanItemInput(
        foodId: 'food-1',
        customUnit: 'chén',
        quantity: '2',
        sortOrder: 0,
      ).toJson(),
      {
        'foodId': 'food-1',
        'quantity': '2',
        'customUnit': 'chén',
        'sortOrder': 0,
      },
    );
  });
  test('recipe request forbids quantity/unit and bounds positive optional servings', () {
    for (final input in [
      const MealPlanItemInput(recipeId: 'r', quantity: '1', sortOrder: 0),
      const MealPlanItemInput(recipeId: 'r', unitId: 'u', sortOrder: 0),
      const MealPlanItemInput(recipeId: 'r', servings: '0', sortOrder: 0),
      const MealPlanItemInput(recipeId: 'r', servings: '1000000', sortOrder: 0),
      const MealPlanItemInput(recipeId: 'r', servings: '1.001', sortOrder: 0),
    ]) {
      expect(input.toJson, throwsFormatException);
    }
    expect(const MealPlanItemInput(recipeId: 'r', sortOrder: 0).toJson(), {
      'recipeId': 'r',
      'sortOrder': 0,
    });
    expect(
      const MealPlanItemInput(
        recipeId: 'r',
        servings: '999999.99',
        sortOrder: 0,
      ).toJson()['servings'],
      '999999.99',
    );
  });
  test('create allows empty items and duplicate food rows as backend contract does', () {
    expect(
      CreateMealPlan(
        plannedDate: '2026-12-20',
        mealPeriod: MealPeriod.DINNER,
        items: [],
      ).toJson(),
      {'plannedDate': '2026-12-20', 'mealPeriod': 'DINNER', 'items': []},
    );
    const row = MealPlanItemInput(
      foodId: 'f',
      unitId: 'u',
      quantity: '1',
      sortOrder: 0,
    );
    expect(
      CreateMealPlan(
        plannedDate: '2026-12-20',
        mealPeriod: MealPeriod.LUNCH,
        items: [row, row],
      ).toJson()['items'],
      hasLength(2),
    );
  });
  test(
    'patch distinguishes omitted items, empty replacement and null note clear',
    () {
      expect(UpdateMealPlan(plannedDate: '2026-12-21').toJson(), {
        'plannedDate': '2026-12-21',
      });
      expect(
        UpdateMealPlan(
          note: const MealPlanChange.set(null),
          items: [],
        ).toJson(),
        {'note': null, 'items': []},
      );
      expect(() => UpdateMealPlan().toJson(), throwsFormatException);
    },
  );
  test(
    'semantic decimal formatting preserves item rows and original order values',
    () {
      final source = MealPlan.fromJson(mealPlanJson()).items
          .map((item) => item.draft)
          .toList();
      final food = source.first;
      expect(
        sameMealItems(source, [
          MealPlanItemDraft.food(
            food: food.food!,
            unit: food.unit!,
            quantity: '1.25',
            note: food.note,
          ),
          source.last,
        ]),
        isTrue,
      );
      expect(sameMealItems(source, source.reversed.toList()), isFalse);
      expect(sameMealItems(source, []), isFalse);
    },
  );
  test('domain pagination requires meta.pageSize and a valid direct list', () {
    final page = mealPlanPage(
      mealPageJson([mealPlanJson()], page: 2, total: 41),
    );
    expect(page.hasNextPage, isTrue);
    expect(page.page, 2);
    expect(
      () => mealPlanPage({
        'data': [],
        'meta': {'page': 1, 'limit': 20, 'total': 0},
      }),
      throwsFormatException,
    );
    expect(
      () => mealPlanPage(mealPageJson([mealPlanJson()], total: 0)),
      throwsFormatException,
    );
  });
  test(
    'query validates date order and serializes only required range/filter/page',
    () {
      const query = MealPlanQuery(
        from: '2026-12-01',
        to: '2026-12-31',
        status: MealPlanStatus.PLANNED,
      );
      expect(query.atPage(2).toQuery(), {
        'from': '2026-12-01',
        'to': '2026-12-31',
        'status': 'PLANNED',
        'page': 2,
        'pageSize': 20,
      });
      expect(
        () =>
            const MealPlanQuery(from: '2026-12-02', to: '2026-12-01').toQuery(),
        throwsFormatException,
      );
      expect(
        () => const MealPlanQuery(
          from: '2026-12-01',
          to: '2026-12-31',
          pageSize: 101,
        ).toQuery(),
        throwsFormatException,
      );
    },
  );
  test(
    'default week uses local calendar fields across month/year boundaries',
    () {
      final week = MealPlanQuery.thisWeek(DateTime(2027, 1, 1, 23, 30));
      expect(week.from, '2026-12-28');
      expect(week.to, '2027-01-03');
    },
  );
  test(
    'any member can change own group planned meals regardless of creator',
    () {
      expect(mealMember.canChange(MealPlan.fromJson(mealPlanJson())), isTrue);
      expect(
        mealMember.canChange(MealPlan.fromJson(mealPlanJson(groupId: 'other'))),
        isFalse,
      );
      expect(
        mealMember.canChange(
          MealPlan.fromJson(mealPlanJson(status: 'COMPLETED')),
        ),
        isFalse,
      );
      expect(
        mealMember.canChange(
          MealPlan.fromJson(mealPlanJson(status: 'CANCELLED')),
        ),
        isFalse,
      );
    },
  );
}
