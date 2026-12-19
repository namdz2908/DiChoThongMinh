import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'shopping_suggestions_models.dart';

abstract interface class ShoppingSuggestionsRepository {
  Future<ShoppingSuggestionsPreview> preview(ShoppingSuggestionsQuery query);
}

class ApiShoppingSuggestionsRepository
    implements ShoppingSuggestionsRepository {
  const ApiShoppingSuggestionsRepository(this._api);
  final ApiClient _api;
  @override
  Future<ShoppingSuggestionsPreview> preview(
    ShoppingSuggestionsQuery query,
  ) async {
    try {
      final response = await _api.dio.post<Object?>(
        'shopping-suggestions/preview',
        data: query.toJson(),
      );
      final result = ShoppingSuggestionsPreview.fromJson(
        catalogJsonObject(response.data),
      );
      if (result.period != query) {
        throw const FormatException('Preview period does not match request');
      }
      return result;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
