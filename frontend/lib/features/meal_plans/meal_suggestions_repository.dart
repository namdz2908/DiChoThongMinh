import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'meal_suggestions_models.dart';

abstract interface class MealSuggestionsRepository {
  Future<MealSuggestionsPreview> preview(MealSuggestionsQuery query);
}

class ApiMealSuggestionsRepository implements MealSuggestionsRepository {
  const ApiMealSuggestionsRepository(this._api);
  final ApiClient _api;
  @override
  Future<MealSuggestionsPreview> preview(MealSuggestionsQuery query) async {
    try {
      final response = await _api.dio.post<Object?>(
        'meal-suggestions/preview',
        data: query.toJson(),
      );
      final result = MealSuggestionsPreview.fromJson(
        catalogJsonObject(response.data),
      );
      if (result.suggestions.length > query.maxResults) {
        throw const FormatException('Invalid preview result count');
      }
      return result;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
