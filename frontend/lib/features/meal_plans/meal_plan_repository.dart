import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'meal_plan_models.dart';

abstract interface class MealPlansRepository {
  Future<PageResult<MealPlan>> getPlans(MealPlanQuery query);
  Future<MealPlan> getPlan(String id);
  Future<MealPlan> create(CreateMealPlan draft);
  Future<MealPlan> update(String id, UpdateMealPlan patch);
  Future<MealPlan> transition(String id, MealPlanStatus status);
}

class ApiMealPlansRepository implements MealPlansRepository {
  const ApiMealPlansRepository(this._api);
  final ApiClient _api;
  String _path(String id) => 'meal-plans/${Uri.encodeComponent(id)}';
  @override
  Future<PageResult<MealPlan>> getPlans(MealPlanQuery query) async =>
      mealPlanPage(await _request('GET', 'meal-plans', query: query.toQuery()));
  @override
  Future<MealPlan> getPlan(String id) async =>
      MealPlan.fromJson(catalogJsonObject(await _request('GET', _path(id))));
  @override
  Future<MealPlan> create(CreateMealPlan draft) async => MealPlan.fromJson(
    catalogJsonObject(
      await _request('POST', 'meal-plans', data: draft.toJson()),
    ),
  );
  @override
  Future<MealPlan> update(String id, UpdateMealPlan patch) async =>
      MealPlan.fromJson(
        catalogJsonObject(
          await _request('PATCH', _path(id), data: patch.toJson()),
        ),
      );
  @override
  Future<MealPlan> transition(String id, MealPlanStatus status) async {
    if (status == MealPlanStatus.PLANNED) {
      throw const FormatException('Invalid meal transition');
    }
    final plan = MealPlan.fromJson(
      catalogJsonObject(
        await _request(
          'PATCH',
          '${_path(id)}/status',
          data: {'status': status.name},
        ),
      ),
    );
    if (plan.id != id || plan.status != status) {
      throw const FormatException('Invalid meal transition acknowledgement');
    }
    return plan;
  }

  Future<Object?> _request(
    String method,
    String path, {
    Map<String, Object?>? data,
    Map<String, Object>? query,
  }) async {
    try {
      return (await _api.dio.request<Object?>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method),
      )).data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
