import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_repository.dart';

Map<String, dynamic> categoryJson() => {
  'id': 'category-1',
  'name': 'Rau củ',
  'description': null,
  'groupId': null,
};
Map<String, dynamic> unitJson() => {
  'id': 'unit-1',
  'name': 'Kilôgam',
  'abbreviation': 'kg',
};
Map<String, dynamic> foodJson() => {
  'id': 'food-1',
  'name': 'Cà rốt',
  'isActive': true,
  'category': categoryJson(),
  'defaultUnit': unitJson(),
  'images': [],
  'description': null,
  'groupId': null,
};
Map<String, dynamic> pageJson(
  List<Object?> items, {
  int page = 1,
  int limit = 20,
  int? total,
}) => {
  'data': items,
  'meta': {
    'page': page,
    'limit': limit,
    'total': total ?? items.length,
    'totalPages': ((total ?? items.length) / limit).ceil(),
  },
};

class TestCatalogRepository implements CatalogRepository {
  final foodQueries = <CatalogQuery>[];
  final foodImageUrls = <String, String>{};
  Object? failure;

  @override
  Future<PageResult<CatalogFood>> getFoods(CatalogQuery query) async {
    foodQueries.add(query);
    if (failure case final Object error) throw error;
    return PageResult(
      items: query.search.isEmpty ? [CatalogFood.fromJson(foodJson())] : [],
      page: query.page,
      pageSize: query.pageSize,
      total: query.search.isEmpty ? 1 : 0,
    );
  }

  @override
  Future<String?> getPrimaryFoodImageUrl(String foodId) async =>
      foodImageUrls[foodId];

  @override
  Future<PageResult<CatalogCategory>> getCategories(CatalogQuery query) async =>
      PageResult(
        items: [CatalogCategory.fromJson(categoryJson())],
        page: query.page,
        pageSize: query.pageSize,
        total: 1,
      );

  @override
  Future<PageResult<CatalogUnit>> getUnits(CatalogQuery query) async =>
      PageResult(
        items: [CatalogUnit.fromJson(unitJson())],
        page: query.page,
        pageSize: query.pageSize,
        total: 1,
      );
}
