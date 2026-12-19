import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';

import '../catalog/catalog_test_support.dart';
import '../recipes/recipe_test_support.dart';

const mealMember = MealPlanAccess(groupId: 'group-1', userId: 'user-1');
Map<String, dynamic> mealFoodJson({bool active = true}) => {
  'id': 'meal-food-1',
  'mealPlanId': 'plan-1',
  'foodId': 'food-1',
  'recipeId': null,
  'food': {
    'id': 'food-1',
    'name': 'Cà rốt',
    'isActive': active,
    'groupId': null,
  },
  'recipe': null,
  'unit': unitJson(),
  'unitId': 'unit-1',
  'quantity': '1.250',
  'servings': null,
  'note': 'Luộc',
  'sortOrder': 4,
};
Map<String, dynamic> mealRecipeJson({String? baseServings = '2'}) => {
  'id': 'meal-recipe-1',
  'mealPlanId': 'plan-1',
  'foodId': null,
  'recipeId': 'recipe-1',
  'food': null,
  'recipe': recipeJson()..['servings'] = baseServings,
  'unit': null,
  'unitId': null,
  'quantity': null,
  'servings': '4',
  'note': null,
  'sortOrder': 8,
};
Map<String, dynamic> mealPlanJson({
  List<Object?>? items,
  String groupId = 'group-1',
  String status = 'PLANNED',
}) => {
  'id': 'plan-1',
  'groupId': groupId,
  'createdByUserId': 'user-2',
  'plannedDate': '2026-12-20T00:00:00.000Z',
  'mealPeriod': 'DINNER',
  'status': status,
  'note': 'Cả nhà ăn tối',
  'items': items ?? [mealFoodJson(), mealRecipeJson()],
  'completedAt': status == 'COMPLETED' ? '2026-12-20T13:30:00.000Z' : null,
  'createdAt': '2026-12-19T12:00:00.000Z',
  'updatedAt': '2026-12-19T13:00:00.000Z',
};
Map<String, dynamic> mealPageJson(
  List<Object?> values, {
  int page = 1,
  int? total,
}) => {
  'data': values,
  'meta': {'page': page, 'pageSize': 20, 'total': total ?? values.length},
};
MealPlan planWithStatus(MealPlan plan, MealPlanStatus status) => MealPlan(
  id: plan.id,
  groupId: plan.groupId,
  createdByUserId: plan.createdByUserId,
  plannedDate: plan.plannedDate,
  mealPeriod: plan.mealPeriod,
  status: status,
  items: plan.items,
  note: plan.note,
  completedAt: status == MealPlanStatus.COMPLETED
      ? DateTime.utc(2026, 12, 20, 13, 30)
      : null,
  createdAt: plan.createdAt,
  updatedAt: plan.updatedAt,
);

class TestMealPlansRepository implements MealPlansRepository {
  MealPlan value = MealPlan.fromJson(mealPlanJson());
  Object? readFailure;
  Object? writeFailure;
  final queries = <MealPlanQuery>[];
  final creates = <CreateMealPlan>[];
  final patches = <UpdateMealPlan>[];
  final transitions = <MealPlanStatus>[];
  int detailReads = 0;
  Future<PageResult<MealPlan>> Function(MealPlanQuery)? listRead;
  Future<MealPlan> Function()? detailRead;
  Future<MealPlan> Function()? write;
  Future<MealPlan> Function(MealPlanStatus)? statusWrite;
  @override
  Future<PageResult<MealPlan>> getPlans(MealPlanQuery query) async {
    queries.add(query);
    if (listRead != null) return listRead!(query);
    if (readFailure case final Object error) throw error;
    return PageResult(
      items: [value],
      page: query.page,
      pageSize: query.pageSize,
      total: 1,
    );
  }

  @override
  Future<MealPlan> getPlan(String id) async {
    detailReads++;
    if (detailRead != null) return detailRead!();
    if (readFailure case final Object error) throw error;
    return value;
  }

  @override
  Future<MealPlan> create(CreateMealPlan draft) async {
    creates.add(draft);
    draft.toJson();
    if (writeFailure case final Object error) throw error;
    return write == null ? value : write!();
  }

  @override
  Future<MealPlan> update(String id, UpdateMealPlan patch) async {
    patches.add(patch);
    patch.toJson();
    if (writeFailure case final Object error) throw error;
    return write == null ? value : write!();
  }

  @override
  Future<MealPlan> transition(String id, MealPlanStatus status) async {
    transitions.add(status);
    if (statusWrite != null) return statusWrite!(status);
    if (writeFailure case final Object error) throw error;
    value = planWithStatus(value, status);
    return value;
  }
}
