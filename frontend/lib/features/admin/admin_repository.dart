import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/page_result.dart';
import 'admin_models.dart';

class AdminRepository {
  const AdminRepository(this.api);

  final ApiClient api;

  Future<void> verifyAdminAccess() async {
    await getUsers(limit: 1);
  }

  Future<PageResult<AdminUser>> getUsers({
    int page = 1,
    int limit = 100,
    String? search,
    bool? isActive,
  }) async {
    try {
      final queryParameters = <String, Object?>{'page': page, 'limit': limit};
      if (search != null && search.trim().isNotEmpty) {
        queryParameters['search'] = search;
      }
      if (isActive != null) queryParameters['isActive'] = isActive;
      final response = await api.dio.get<dynamic>(
        'admin/users',
        queryParameters: queryParameters,
      );
      return PageResult.fromJson(response.data, AdminUser.fromJson);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<PageResult<FoodCategory>> getCategories({
    int page = 1,
    int limit = 100,
    String? search,
  }) async {
    try {
      final response = await api.dio.get<dynamic>(
        'categories',
        queryParameters: _pageQuery(page: page, limit: limit, search: search),
      );
      return PageResult.fromJson(response.data, FoodCategory.fromJson);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<PageResult<FoodItem>> getFoods({
    int page = 1,
    int limit = 100,
    String? search,
  }) async {
    try {
      final response = await api.dio.get<dynamic>(
        'foods',
        queryParameters: _pageQuery(page: page, limit: limit, search: search),
      );
      return PageResult.fromJson(response.data, FoodItem.fromJson);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<PageResult<FoodUnit>> getUnits({int limit = 100}) async {
    try {
      final response = await api.dio.get<dynamic>(
        'units',
        queryParameters: {'limit': limit},
      );
      return PageResult.fromJson(response.data, FoodUnit.fromJson);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Map<String, Object?> _pageQuery({
    required int page,
    required int limit,
    String? search,
  }) {
    final query = <String, Object?>{'page': page, 'limit': limit};
    if (search != null && search.trim().isNotEmpty) query['search'] = search;
    return query;
  }

  Future<DashboardStats> getDashboardStats() async {
    final results = await Future.wait<Object>([
      getUsers(limit: 1),
      getUsers(limit: 1, isActive: true),
      getCategories(limit: 1),
      getFoods(limit: 1),
      getUnits(limit: 1),
    ]);
    final users = results[0] as PageResult<AdminUser>;
    final activeUsers = results[1] as PageResult<AdminUser>;
    final categories = results[2] as PageResult<FoodCategory>;
    final foods = results[3] as PageResult<FoodItem>;
    final units = results[4] as PageResult<FoodUnit>;
    return DashboardStats(
      users: users.total,
      activeUsers: activeUsers.total,
      categories: categories.total,
      foods: foods.total,
      units: units.total,
    );
  }

  Future<void> updateUserStatus(String id, bool isActive) =>
      _patch('admin/users/$id/status', {'isActive': isActive});

  Future<void> updateSystemRole(String id, bool isSystemAdmin) =>
      _patch('admin/users/$id/system-role', {'isSystemAdmin': isSystemAdmin});

  Future<void> createCategory(String name) =>
      _post('categories', {'name': name.trim()});

  Future<void> updateCategory(String id, String name) =>
      _patch('categories/$id', {'name': name.trim()});

  Future<void> deleteCategory(String id) => _delete('categories/$id');

  Future<void> createFood({
    required String name,
    required String categoryId,
    required String? unitId,
    required String? customUnit,
  }) => _post('foods', {
    'name': name.trim(),
    'categoryId': categoryId,
    'defaultUnitId': ?unitId,
    'defaultCustomUnit': ?customUnit,
  });

  Future<void> updateFood({
    required String id,
    required String name,
    required String categoryId,
    required String? unitId,
    required String? customUnit,
    bool? isActive,
  }) {
    final data = <String, Object?>{
      'name': name.trim(),
      'categoryId': categoryId,
      'defaultUnitId': unitId,
      'defaultCustomUnit': customUnit,
    };
    if (isActive != null) data['isActive'] = isActive;
    return _patch('foods/$id', data);
  }

  Future<void> deleteFood(String id) => _delete('foods/$id');

  Future<void> _post(String path, Map<String, Object?> data) async {
    try {
      await api.dio.post<void>(path, data: data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> _patch(String path, Map<String, Object?> data) async {
    try {
      await api.dio.patch<void>(path, data: data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> _delete(String path) async {
    try {
      await api.dio.delete<void>(path);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
