import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'catalog_models.dart';

abstract interface class CatalogRepository {
  Future<PageResult<CatalogCategory>> getCategories(CatalogQuery query);
  Future<PageResult<CatalogFood>> getFoods(CatalogQuery query);
  Future<String?> getPrimaryFoodImageUrl(String foodId);
  Future<PageResult<CatalogUnit>> getUnits(CatalogQuery query);
}

/// Read-only catalog. Inject the same ApiClient used by Auth and the app shell.
class ApiCatalogRepository implements CatalogRepository {
  const ApiCatalogRepository(this._api);

  final ApiClient _api;

  @override
  Future<PageResult<CatalogCategory>> getCategories(CatalogQuery query) =>
      _get('categories', _query(query, scoped: true), CatalogCategory.fromJson);

  @override
  Future<PageResult<CatalogFood>> getFoods(CatalogQuery query) =>
      _get('foods', {
        ..._query(query, scoped: true),
        // Inactive foods must not be offered when creating grocery/meal items.
        'isActive': 'true',
        if (query.categoryId != null) 'categoryId': query.categoryId!,
      }, CatalogFood.fromJson);

  @override
  Future<String?> getPrimaryFoodImageUrl(String foodId) async {
    try {
      final response = await _api.dio.get<Object?>(
        'foods/${Uri.encodeComponent(foodId)}/images',
      );
      final data = response.data;
      if (data is! List) {
        throw const FormatException('Expected food images');
      }
      if (data.isEmpty) return null;
      final images = data.map(catalogJsonObject).toList();
      final selected = images.firstWhere(
        (image) => image['isPrimary'] == true,
        orElse: () => images.first,
      );
      final url = selected['url'];
      if (url is! String) {
        throw const FormatException('Invalid food image URL');
      }
      final uri = Uri.tryParse(url);
      if (uri == null ||
          !uri.hasScheme ||
          (uri.scheme != 'http' && uri.scheme != 'https')) {
        throw const FormatException('Invalid food image URL');
      }
      return url;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<PageResult<CatalogUnit>> getUnits(CatalogQuery query) =>
      _get('units', _query(query), CatalogUnit.fromJson);

  Map<String, Object> _query(CatalogQuery query, {bool scoped = false}) {
    if (query.page < 1 ||
        query.pageSize < 1 ||
        query.pageSize > 100 ||
        query.search.trim().length > 120) {
      throw ArgumentError('Invalid catalog query');
    }
    return {
      'page': query.page,
      'limit': query.pageSize,
      'sortBy': 'name',
      'sortOrder': 'asc',
      if (query.search.trim().isNotEmpty) 'search': query.search.trim(),
      // Catalog is an exception to token-derived family scope: its API accepts
      // groupId and returns global + that group's catalog. Backend checks access.
      if (scoped && query.groupId != null) 'groupId': query.groupId!,
    };
  }

  Future<PageResult<T>> _get<T>(
    String path,
    Map<String, Object> query,
    T Function(Map<String, dynamic>) decode,
  ) async {
    try {
      final response = await _api.dio.get<Object?>(
        path,
        queryParameters: query,
      );
      return PageResult.fromJson(response.data, decode);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
