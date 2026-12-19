// Invoked only by backend/tool/run-live-modules.cjs with an isolated DB.
// HTTP, JWT, repositories and business services are real. Only secure token
// persistence is replaced by memory; there are no HTTP/DB/service mocks.
import 'dart:convert';
import 'dart:io';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_repository.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge_models.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge_repository.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plan_models.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plan_repository.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_suggestions_models.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_suggestions_repository.dart';
import 'package:di_cho_thong_minh/features/notifications/notification_models.dart';
import 'package:di_cho_thong_minh/features/notifications/notification_repository.dart';
import 'package:di_cho_thong_minh/features/recipes/recipe_models.dart';
import 'package:di_cho_thong_minh/features/recipes/recipe_repository.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping_models.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping_repository.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping_suggestions_models.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping_suggestions_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryTokens extends TokenStorage {
  MemoryTokens(Map<String, dynamic> json)
    : access = json['accessToken'] as String,
      refresh = json['refreshToken'] as String;
  String? access;
  String? refresh;
  int rotations = 0;
  @override
  Future<String?> readAccessToken() async => access;
  @override
  Future<String?> readRefreshToken() async => refresh;
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
    rotations++;
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

class Actor {
  Actor(String baseUrl, Map<String, dynamic> session)
    : id = session['id'] as String,
      tokens = MemoryTokens(session) {
    api = ApiClient(tokenStorage: tokens, baseUrl: baseUrl);
  }
  final String id;
  final MemoryTokens tokens;
  late final ApiClient api;
  ApiCatalogRepository get catalog => ApiCatalogRepository(api);
  ApiFridgeRepository get fridge => ApiFridgeRepository(api);
  ApiShoppingRepository get shopping => ApiShoppingRepository(api);
  ApiRecipesRepository get recipes => ApiRecipesRepository(api);
  ApiMealPlansRepository get meals => ApiMealPlansRepository(api);
  ApiNotificationsRepository get notifications =>
      ApiNotificationsRepository(api);
}

Matcher status(int code) =>
    isA<ApiException>().having((e) => e.statusCode, 'HTTP status', code);
BigInt qty(String s) => quantityThousandths(s);

void main() {
  const configPath = String.fromEnvironment('LIVE_API_CONFIG');
  if (configPath.isEmpty) {
    test(
      'Live API requires isolated environment runner',
      () {},
      skip: 'Run backend/tool/run-live-modules.cjs',
    );
    return;
  }
  late Map<String, dynamic> config;
  late Actor leader, member, other, solo;
  late String food, food2, unit, alternateUnit, groupId;
  setUpAll(() {
    config =
        jsonDecode(File(configPath).readAsStringSync()) as Map<String, dynamic>;
    Actor actor(String role) => Actor(
      config['baseUrl'] as String,
      config['sessions'][role] as Map<String, dynamic>,
    );
    leader = actor('leader');
    member = actor('member');
    other = actor('other');
    solo = actor('solo');
    food = config['foodId'] as String;
    food2 = config['food2Id'] as String;
    unit = config['unitId'] as String;
    alternateUnit = config['alternateUnitId'] as String;
    groupId = config['groupId'] as String;
  });
  tearDownAll(() {
    for (final actor in [leader, member, other, solo]) {
      actor.api.dio.close(force: true);
    }
  });

  Future<FridgeItem> stock(
    String amount, {
    String? foodId,
    String? expiry,
    String? unitId,
  }) => member.fridge.create(
    CreateFridgeItem(
      foodId: foodId ?? food,
      unitId: unitId ?? unit,
      quantity: amount,
      expiryDate: expiry,
    ),
  );
  Future<Recipe> recipe({
    RecipeScope scope = RecipeScope.GROUP,
    Actor? actor,
    String amount = '0.5',
  }) => (actor ?? member).recipes.create(
    CreateRecipe(
      name: 'Live recipe',
      scope: scope,
      servings: '2',
      ingredients: [
        RecipeIngredientInput(
          foodId: food,
          unitId: unit,
          quantity: amount,
          sortOrder: 0,
        ),
      ],
    ),
  );
  Future<BigInt> total(String foodId, {String? unitId}) async {
    final lots = await member.fridge.getItems(
      FridgeQuery(foodId: foodId, includeEmpty: true, pageSize: 100),
    );
    return lots.items
        .where((i) => i.unit.id == (unitId ?? unit))
        .fold<BigInt>(BigInt.zero, (sum, i) => sum + qty(i.quantity));
  }

  test(
    'Catalog: real pages, scoped visibility, search and alternate units',
    () async {
      final foods = await member.catalog.getFoods(
        CatalogQuery(groupId: groupId),
      );
      expect(foods.items.map((f) => f.id), containsAll([food, food2]));
      expect(
        foods.items.map((f) => f.id),
        isNot(contains(config['privateFoodId'])),
      );
      final search = await member.catalog.getFoods(
        CatalogQuery(groupId: groupId, search: 'carrot', pageSize: 1),
      );
      expect(search.items.single.id, food);
      expect(search.pageSize, 1);
      expect(
        (await member.catalog.getUnits(const CatalogQuery())).items
            .map((u) => u.id),
        containsAll([unit, alternateUnit]),
      );
      expect(
        (await member.catalog.getCategories(CatalogQuery(groupId: groupId)))
            .items,
        isNotEmpty,
      );
    },
  );

  test(
    'Fridge: persisted decimal/date, nullable patch and inventory history',
    () async {
      final lot = await member.fridge.create(
        CreateFridgeItem(
          foodId: food,
          unitId: unit,
          quantity: '1.125',
          expiryDate: '2099-12-31',
          note: 'clear me',
          storageLocation: 'Freezer',
        ),
      );
      expect(qty(lot.quantity), qty('1.125'));
      expect(lot.expiryDate, '2099-12-31');
      final patched = await member.fridge.update(
        lot.id,
        const UpdateFridgeItem(
          quantity: '1.250',
          note: FridgeChange.set(null),
          storageLocation: FridgeChange.set(null),
          expiryDate: FridgeChange.set(null),
        ),
      );
      expect(patched.note, isNull);
      expect(patched.expiryDate, isNull);
      expect(patched.storageLocation, isNull);
      expect(
        qty((await member.fridge.getDetail(lot.id)).item.quantity),
        qty('1.25'),
      );
      final consumed = await member.fridge.consume(
        lot.id,
        '0.125',
        note: 'Live consume',
      );
      expect(qty(consumed.quantity), qty('1.125'));
      final history = await member.fridge.getHistory(
        InventoryQuery(fridgeItemId: lot.id),
      );
      expect(
        history.items.map((e) => e.type),
        containsAll([InventoryEventType.ADJUSTED, InventoryEventType.CONSUMED]),
      );
      expect(
        history.items
            .where((e) => e.type == InventoryEventType.CONSUMED)
            .single
            .quantityDelta,
        '-0.125',
      );
      await member.fridge.getStatistics(const InventoryQuery());
      await member.fridge.getOverview(3);
    },
  );

  test(
    'Fridge: insufficient stock fails atomically; other group cannot access',
    () async {
      final lot = await stock('0.333');
      await expectLater(
        member.fridge.consume(lot.id, '9'),
        throwsA(status(409)),
      );
      expect(
        qty((await member.fridge.getDetail(lot.id)).item.quantity),
        qty('0.333'),
      );
      await expectLater(other.fridge.getDetail(lot.id), throwsA(status(404)));
      await expectLater(
        solo.fridge.getItems(const FridgeQuery()),
        throwsA(status(404)),
      );
      await expectLater(
        other.fridge.update(lot.id, const UpdateFridgeItem(quantity: '7')),
        throwsA(status(404)),
      );
    },
  );

  test('Fridge: bulk, discard and creator/Leader delete permissions', () async {
    final lots = await leader.fridge.createMany([
      CreateFridgeItem(foodId: food, unitId: unit, quantity: '0.2'),
      CreateFridgeItem(foodId: food2, unitId: unit, quantity: '0.3'),
    ]);
    expect(lots, hasLength(2));
    await expectLater(
      member.fridge.remove(lots.first.id),
      throwsA(status(403)),
    );
    final partial = await leader.fridge.discard(lots.first.id, quantity: '0.1');
    expect(qty(partial.quantity), qty('0.1'));
    expect(
      qty((await leader.fridge.discard(lots.first.id)).quantity),
      BigInt.zero,
    );
    await leader.fridge.remove(lots.first.id);
    await expectLater(
      leader.fridge.getDetail(lots.first.id),
      throwsA(status(404)),
    );
  });

  test(
    'Fridge: consume-by-food uses FEFO and does not consume expired lots',
    () async {
      // Use the alternate unit to isolate allocation from other tests' lots.
      final expired = await stock(
        '8',
        expiry: '2000-01-01',
        unitId: alternateUnit,
      );
      final first = await stock(
        '0.4',
        expiry: '2098-01-01',
        unitId: alternateUnit,
      );
      final second = await stock(
        '0.6',
        expiry: '2099-01-01',
        unitId: alternateUnit,
      );
      await member.fridge.consumeByFood(
        foodId: food,
        unitId: alternateUnit,
        quantity: '0.5',
      );
      expect(
        qty((await member.fridge.getDetail(first.id)).item.quantity),
        BigInt.zero,
      );
      expect(
        qty((await member.fridge.getDetail(second.id)).item.quantity),
        qty('0.5'),
      );
      expect(
        qty((await member.fridge.getDetail(expired.id)).item.quantity),
        qty('8'),
      );
    },
  );

  test('Shopping: assignment permissions, real notification and cross-group isolation', () async {
    final list = await member.shopping.create(
      const CreateShoppingList(
        name: 'Live assignment',
        plannedDate: '2099-02-01',
        budgetAmount: '100000.25',
      ),
    );
    await expectLater(
      member.shopping.assign(list.id, member.id),
      throwsA(status(403)),
    );
    final assigned = await leader.shopping.assign(list.id, member.id);
    expect(assigned.assignedToUserId, member.id);
    final logs = await member.notifications.getNotifications(
      const NotificationQuery(notificationType: 'SHOPPING_LIST_ASSIGNED'),
    );
    expect(logs.items, isNotEmpty);
    expect(logs.items.first.status, NotificationDeliveryStatus.PENDING);
    await expectLater(other.shopping.getList(list.id), throwsA(status(404)));
    await expectLater(
      leader.shopping.assign(list.id, other.id),
      throwsA(status(400)),
    );
    final unassigned = await leader.shopping.assign(list.id, null);
    expect(unassigned.assignedToUserId, isNull);
  });

  test('Shopping: item purchase, status transitions, decimal money and terminal guard', () async {
    final list = await member.shopping.create(
      const CreateShoppingList(
        name: 'Live shopping',
        plannedDate: '2099-02-02',
        note: 'remove',
      ),
    );
    final item = await member.shopping.addItem(
      list.id,
      CreateShoppingItem(
        foodId: food,
        unitId: unit,
        quantityPlanned: '1.125',
        estimatedUnitPrice: '12000.50',
      ),
    );
    await expectLater(
      member.shopping.transition(list.id, ShoppingListStatus.COMPLETED),
      throwsA(status(409)),
    );
    final bought = await member.shopping.updateItem(
      list.id,
      item.id,
      const UpdateShoppingItem(
        status: ShoppingItemStatus.PURCHASED,
        quantityPurchased: ShoppingChange.set('1.250'),
        actualUnitPrice: ShoppingChange.set('11999.75'),
      ),
    );
    expect(qty(bought.quantityPurchased!), qty('1.25'));
    expect(bought.actualUnitPrice, '11999.75');
    final changed = await member.shopping.update(
      list.id,
      const UpdateShoppingList(note: ShoppingChange.set(null)),
    );
    expect(changed.note, isNull);
    expect(changed.items.single.id, item.id);
    expect(
      (await member.shopping.transition(
        list.id,
        ShoppingListStatus.COMPLETED,
      )).status,
      ShoppingListStatus.COMPLETED,
    );
    await expectLater(
      member.shopping.update(
        list.id,
        const UpdateShoppingList(name: 'Late edit'),
      ),
      throwsA(status(409)),
    );
    expect(
      (await member.shopping.transition(
        list.id,
        ShoppingListStatus.ARCHIVED,
      )).status,
      ShoppingListStatus.ARCHIVED,
    );
    expect(
      (await member.shopping.getLists(
        const ShoppingQuery(status: ShoppingListStatus.ARCHIVED),
      )).items.map((l) => l.id),
      contains(list.id),
    );
  });

  test(
    'Shopping: reset purchase clears fields and DELETE acknowledgements decode',
    () async {
      final list = await member.shopping.create(
        const CreateShoppingList(
          name: 'Live delete',
          plannedDate: '2099-02-03',
        ),
      );
      final item = await member.shopping.addItem(
        list.id,
        CreateShoppingItem(foodId: food2, unitId: unit, quantityPlanned: '1'),
      );
      await member.shopping.updateItem(
        list.id,
        item.id,
        const UpdateShoppingItem(
          status: ShoppingItemStatus.PURCHASED,
          quantityPurchased: ShoppingChange.set('1'),
          actualUnitPrice: ShoppingChange.set('10'),
        ),
      );
      final reset = await member.shopping.updateItem(
        list.id,
        item.id,
        const UpdateShoppingItem(status: ShoppingItemStatus.PENDING),
      );
      expect(reset.quantityPurchased, isNull);
      expect(reset.actualUnitPrice, isNull);
      await member.shopping.removeItem(list.id, item.id);
      expect((await member.shopping.getList(list.id)).items, isEmpty);
      await member.shopping.remove(list.id);
      await expectLater(member.shopping.getList(list.id), throwsA(status(404)));
    },
  );

  test(
    'Recipes: member CRUD, metadata-only patch preserves ingredients',
    () async {
      final r = await recipe();
      expect(r.scope, RecipeScope.GROUP);
      final updated = await leader.recipes.update(
        r.id,
        UpdateRecipe(description: const RecipeChange.set('Shared edit')),
      );
      expect(updated.ingredients.single.id, r.ingredients.single.id);
      expect(updated.description, 'Shared edit');
      final cleared = await member.recipes.update(
        r.id,
        UpdateRecipe(
          description: const RecipeChange.set(null),
          servings: const RecipeChange.set(null),
        ),
      );
      expect(cleared.description, isNull);
      expect(cleared.servings, isNull);
      expect(
        (await member.recipes.getRecipes(
          const RecipeQuery(scope: RecipeScope.GROUP),
        )).items.map((r) => r.id),
        contains(r.id),
      );
      await expectLater(other.recipes.getRecipe(r.id), throwsA(status(404)));
      await member.recipes.remove(r.id);
      await expectLater(member.recipes.getRecipe(r.id), throwsA(status(404)));
    },
  );

  test('Recipes: COMMON requires System Admin, readable by Member', () async {
    await expectLater(recipe(scope: RecipeScope.COMMON), throwsA(status(403)));
    final common = await recipe(scope: RecipeScope.COMMON, actor: leader);
    expect(
      (await member.recipes.getRecipe(common.id)).scope,
      RecipeScope.COMMON,
    );
    await expectLater(
      member.recipes.update(common.id, UpdateRecipe(name: 'Forbidden edit')),
      throwsA(status(403)),
    );
    await expectLater(member.recipes.remove(common.id), throwsA(status(403)));
  });

  test('Meal plans: create, unique slot, metadata patch, date range and foreign group', () async {
    final r = await recipe();
    final draft = CreateMealPlan(
      plannedDate: '2099-03-01',
      mealPeriod: MealPeriod.LUNCH,
      items: [MealPlanItemInput(recipeId: r.id, servings: '2', sortOrder: 0)],
    );
    final plan = await member.meals.create(draft);
    expect(plan.plannedDate, '2099-03-01');
    await expectLater(leader.meals.create(draft), throwsA(status(409)));
    final updated = await leader.meals.update(
      plan.id,
      UpdateMealPlan(note: const MealPlanChange.set('Family lunch')),
    );
    expect(updated.items.single.id, plan.items.single.id);
    await expectLater(other.meals.getPlan(plan.id), throwsA(status(404)));
    expect(
      (await member.meals.getPlans(
        const MealPlanQuery(from: '2099-03-01', to: '2099-03-01'),
      )).items.single.id,
      plan.id,
    );
    await expectLater(member.recipes.remove(r.id), throwsA(status(400)));
  });

  test('Meal plans: completion scales recipe, consumes exact stock once and logs events', () async {
    await stock('5');
    final before = await total(food);
    final r = await recipe(amount: '0.5');
    final plan = await member.meals.create(
      CreateMealPlan(
        plannedDate: '2099-03-02',
        mealPeriod: MealPeriod.DINNER,
        items: [
          MealPlanItemInput(
            foodId: food,
            unitId: unit,
            quantity: '0.125',
            sortOrder: 0,
          ),
          MealPlanItemInput(recipeId: r.id, servings: '4', sortOrder: 1),
        ],
      ),
    );
    final done = await member.meals.transition(
      plan.id,
      MealPlanStatus.COMPLETED,
    );
    expect(done.completedAt, isNotNull);
    expect(done.status, MealPlanStatus.COMPLETED);
    expect(before - await total(food), qty('1.125'));
    // Repeating an already applied transition must not debit inventory again.
    expect(
      (await member.meals.transition(plan.id, MealPlanStatus.COMPLETED)).status,
      MealPlanStatus.COMPLETED,
    );
    expect(before - await total(food), qty('1.125'));
    await expectLater(
      member.meals.update(
        plan.id,
        UpdateMealPlan(note: const MealPlanChange.set('Late')),
      ),
      throwsA(status(409)),
    );
  });

  test('Meal plans: insufficient ingredient rolls back entire transaction; cancel preserves stock', () async {
    final beforeFood = await total(food), beforeFood2 = await total(food2);
    final plan = await member.meals.create(
      CreateMealPlan(
        plannedDate: '2099-03-03',
        mealPeriod: MealPeriod.BREAKFAST,
        items: [
          MealPlanItemInput(
            foodId: food,
            unitId: unit,
            quantity: '0.1',
            sortOrder: 0,
          ),
          MealPlanItemInput(
            foodId: food2,
            unitId: unit,
            quantity: '999999',
            sortOrder: 1,
          ),
        ],
      ),
    );
    await expectLater(
      member.meals.transition(plan.id, MealPlanStatus.COMPLETED),
      throwsA(status(409)),
    );
    expect(await total(food), beforeFood);
    expect(await total(food2), beforeFood2);
    expect(
      (await member.meals.getPlan(plan.id)).status,
      MealPlanStatus.PLANNED,
    );
    expect(
      (await member.meals.transition(plan.id, MealPlanStatus.CANCELLED)).status,
      MealPlanStatus.CANCELLED,
    );
    expect(await total(food), beforeFood);
    expect(await total(food2), beforeFood2);
  });

  test('Suggestions: actual DTO parsers, scaling, shortage and no implicit unit conversion', () async {
    final r = await recipe(amount: '100');
    final beforeStock = await total(food);
    final beforeLists = (await member.shopping.getLists(const ShoppingQuery()))
        .total;
    final meals = await ApiMealSuggestionsRepository(member.api)
        .preview(const MealSuggestionsQuery(servings: '4', maxResults: 50));
    final suggestion = meals.suggestions.singleWhere((s) => s.recipeId == r.id);
    expect(qty(suggestion.ingredients.single.requiredAmount), qty('200'));
    expect(suggestion.canCookNow, isFalse);
    final plan = await member.meals.create(
      CreateMealPlan(
        plannedDate: '2099-04-01',
        mealPeriod: MealPeriod.LUNCH,
        items: [MealPlanItemInput(recipeId: r.id, servings: '4', sortOrder: 0)],
      ),
    );
    final shopping = await ApiShoppingSuggestionsRepository(member.api).preview(
      const ShoppingSuggestionsQuery(from: '2099-04-01', to: '2099-04-01'),
    );
    final shortage = shopping.suggestions.singleWhere(
      (s) => s.foodId == food && s.unitId == unit,
    );
    expect(qty(shortage.requiredAmount), qty('200'));
    expect(qty(shortage.missing), greaterThan(BigInt.zero));
    expect(await total(food), beforeStock);
    expect(
      (await member.shopping.getLists(const ShoppingQuery())).total,
      beforeLists,
    );
    expect(
      (await member.meals.getPlan(plan.id)).status,
      MealPlanStatus.PLANNED,
    );
    await member.meals.transition(plan.id, MealPlanStatus.CANCELLED);
    expect(
      (await ApiShoppingSuggestionsRepository(member.api).preview(
        const ShoppingSuggestionsQuery(from: '2099-04-01', to: '2099-04-01'),
      )).suggestions,
      isEmpty,
    );
  });

  test('Notifications: per-user history, filtering, pagination, nullable group and no-group user', () async {
    final history = await member.notifications.getNotifications(
      const NotificationQuery(notificationType: 'LIVE_HISTORY'),
    );
    expect(history.total, 2);
    expect(
      history.items.map((n) => n.status),
      containsAll([
        NotificationDeliveryStatus.SENT,
        NotificationDeliveryStatus.FAILED,
      ]),
    );
    final sent = await member.notifications.getNotifications(
      const NotificationQuery(
        notificationType: 'LIVE_HISTORY',
        status: NotificationDeliveryStatus.SENT,
        pageSize: 1,
      ),
    );
    expect(sent.items.single.sentAt, isNotNull);
    expect(sent.total, 1);
    final failed = await member.notifications.getNotifications(
      const NotificationQuery(status: NotificationDeliveryStatus.FAILED),
    );
    expect(failed.items.single.groupId, isNull);
    expect(failed.items.single.sentAt, isNull);
    final page2 = await member.notifications.getNotifications(
      const NotificationQuery(
        notificationType: 'LIVE_HISTORY',
        pageSize: 1,
        page: 2,
      ),
    );
    expect(page2.items.single.id, isNot(history.items.first.id));
    final outsider = await other.notifications.getNotifications(
      const NotificationQuery(),
    );
    expect(
      outsider.items
          .map((n) => n.id)
          .toSet()
          .intersection(history.items.map((n) => n.id).toSet()),
      isEmpty,
    );
    expect(
      (await solo.notifications.getNotifications(const NotificationQuery()))
          .items
          .single
          .groupId,
      isNull,
    );
  });

  test(
    'Shopping concurrency: successful patches preserve both fields',
    () async {
      final list = await member.shopping.create(
        const CreateShoppingList(
          name: 'Concurrent patches',
          plannedDate: '2099-05-01',
        ),
      );
      final item = await member.shopping.addItem(
        list.id,
        CreateShoppingItem(foodId: food, unitId: unit, quantityPlanned: '1'),
      );
      Future<bool> patch(Actor actor, UpdateShoppingItem changes) async {
        try {
          await actor.shopping.updateItem(list.id, item.id, changes);
          return true;
        } on ApiException catch (e) {
          expect(e.statusCode, 409);
          return false;
        }
      }

      final results = await Future.wait([
        patch(
          member,
          const UpdateShoppingItem(note: ShoppingChange.set('Concurrent note')),
        ),
        patch(leader, const UpdateShoppingItem(quantityPlanned: '2.125')),
      ]);
      expect(results, contains(true));
      final saved = (await member.shopping.getList(list.id)).items.single;
      if (results[0]) expect(saved.note, 'Concurrent note');
      if (results[1]) expect(qty(saved.quantityPlanned), qty('2.125'));
      // Sequential writes following trigger-generated microsecond timestamps work.
      for (var i = 0; i < 3; i++) {
        final changed = await member.shopping.updateItem(
          list.id,
          item.id,
          UpdateShoppingItem(note: ShoppingChange.set('Sequential $i')),
        );
        expect(changed.note, 'Sequential $i');
      }
    },
  );

  test(
    'Fridge concurrency: two consumers cannot spend the same stock twice',
    () async {
      final lot = await stock('0.100');
      Future<int> consume(Actor actor) async {
        try {
          await actor.fridge.consume(lot.id, '0.075');
          return 200;
        } on ApiException catch (e) {
          return e.statusCode ?? 0;
        }
      }

      final results = await Future.wait([consume(member), consume(leader)]);
      expect(results.where((s) => s == 200), hasLength(1));
      expect(results.where((s) => s == 409), hasLength(1));
      expect(
        qty((await member.fridge.getDetail(lot.id)).item.quantity),
        qty('0.025'),
      );
      final history = await member.fridge.getHistory(
        InventoryQuery(
          fridgeItemId: lot.id,
          eventType: InventoryEventType.CONSUMED,
        ),
      );
      expect(history.total, 1);
    },
  );

  test('Auth interoperability: real expiry and concurrent requests share one refresh', () async {
    // Issued normally by the real backend, TTL=5s in this isolated environment.
    await member.catalog.getUnits(const CatalogQuery());
    final rotations = member.tokens.rotations;
    await Future<void>.delayed(const Duration(seconds: 6));
    await Future.wait([
      member.catalog.getUnits(const CatalogQuery()),
      member.catalog.getCategories(CatalogQuery(groupId: groupId)),
      member.notifications.getNotifications(const NotificationQuery()),
    ]);
    expect(member.tokens.rotations, rotations + 1);
  });
}
