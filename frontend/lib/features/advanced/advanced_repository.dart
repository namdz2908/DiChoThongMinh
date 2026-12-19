import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'advanced_models.dart';

class AdvancedRepository {
  const AdvancedRepository(this.api);

  final ApiClient api;

  Future<BudgetPreview> previewBudget({
    required String shoppingListId,
    required String budgetAmount,
  }) async {
    try {
      final response = await api.dio.post<dynamic>(
        'shopping-lists/$shoppingListId/budget-preview',
        data: {'budgetAmount': budgetAmount, 'currency': 'VND'},
      );
      return BudgetPreview.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<MealSuggestionPreview> previewMeals({
    String? servings,
    List<String>? dietaryTagIds,
    List<String>? allergenIds,
  }) async {
    try {
      final data = <String, Object?>{'maxResults': 10};
      if (servings != null && servings.isNotEmpty) data['servings'] = servings;
      if (dietaryTagIds != null) data['dietaryTagIds'] = dietaryTagIds;
      if (allergenIds != null) data['allergenIds'] = allergenIds;
      final response = await api.dio.post<dynamic>(
        'meal-suggestions/preview',
        data: data,
      );
      return MealSuggestionPreview.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<BarcodeProduct> lookupBarcode(String barcode) async {
    try {
      final response = await api.dio.get<dynamic>(
        'foods/barcode/${Uri.encodeComponent(barcode)}',
      );
      return BarcodeProduct.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
