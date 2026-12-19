import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'group_models.dart';

class GroupRepository {
  const GroupRepository(this.api);

  final ApiClient api;

  Future<FamilyGroup?> getCurrentGroup() async {
    try {
      final response = await api.dio.get<dynamic>('user/group');
      return FamilyGroup.fromJson(response.data);
    } on DioException catch (error) {
      final exception = ApiException.fromDio(error);
      if (exception.type == ApiFailureType.notFound) return null;
      throw exception;
    }
  }

  Future<void> create(String name) =>
      _request('POST', '', {'name': name.trim()});

  Future<void> addMember(String username) =>
      _request('POST', 'add', {'username': username.trim()});

  Future<void> removeMember(String username) =>
      _request('DELETE', '', {'username': username.trim()});

  Future<void> updateRole(String username, GroupRole role) => _request(
    'PATCH',
    'role',
    {'username': username.trim(), 'role': role.apiValue},
  );

  Future<void> _request(
    String method,
    String suffix,
    Map<String, Object?> data,
  ) async {
    try {
      await api.dio.request<void>(
        suffix.isEmpty ? 'user/group' : 'user/group/$suffix',
        data: data,
        options: Options(method: method),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
