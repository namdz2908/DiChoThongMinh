import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'advanced_models.dart';

class AdvancedRepository {
  const AdvancedRepository(this.api);

  final ApiClient api;

  Future<List<AdvancedOption>> getDietaryTags() async {
    try {
      final response = await api.dio.get<dynamic>('dietary-tags');
      return (response.data as List)
          .map(
            (item) =>
                AdvancedOption.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<List<AdvancedOption>> getAllergens() async {
    try {
      final response = await api.dio.get<dynamic>('allergens');
      return (response.data as List)
          .map(
            (item) =>
                AdvancedOption.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<List<AdvancedShoppingListOption>> getSelectableShoppingLists() async {
    try {
      final response = await api.dio.get<dynamic>(
        'shopping-lists',
        queryParameters: {'page': 1, 'pageSize': 100, 'status': 'OPEN'},
      );
      final root = Map<String, dynamic>.from(response.data as Map);
      final data = root['data'];
      if (data is! List) throw const FormatException('Invalid shopping lists');
      final today = DateTime.now();
      final todayKey =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .where((item) => item['plannedDate'] is String)
          .where(
            (item) => (item['plannedDate'] as String).compareTo(todayKey) >= 0,
          )
          .map(
            (item) => AdvancedShoppingListOption(
              id: item['id'] as String,
              name: item['name'] as String,
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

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
