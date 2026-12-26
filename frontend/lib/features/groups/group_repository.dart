import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'group_models.dart';

class GroupRepository {
  const GroupRepository(this.api);

  final ApiClient api;

  Future<List<FamilyGroupSummary>> getGroups() async {
    try {
      final response = await api.dio.get<dynamic>('user/group/groups');
      if (response.data is! List) {
        throw const FormatException('Invalid groups response');
      }
      return (response.data as List)
          .map((item) => FamilyGroupSummary.fromJson(item))
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<FamilyGroup?> getGroup(String groupId) async {
    api.activeGroupId = groupId;
    try {
      final response = await api.dio.get<dynamic>(
        'user/group',
        options: Options(headers: {'x-group-id': groupId}),
      );
      return FamilyGroup.fromJson(response.data);
    } on DioException catch (error) {
      final exception = ApiException.fromDio(error);
      if (exception.type == ApiFailureType.notFound ||
          exception.type == ApiFailureType.forbidden) {
        return null;
      }
      throw exception;
    }
  }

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

  Future<void> addMember(String username, {String? groupId}) {
    final data = <String, Object?>{'username': username.trim()};
    if (groupId != null) data['groupId'] = groupId;
    return _request('POST', 'add', data);
  }

  Future<void> removeMember(String username, {String? groupId}) {
    final data = <String, Object?>{'username': username.trim()};
    if (groupId != null) data['groupId'] = groupId;
    return _request('DELETE', '', data);
  }

  Future<void> leaveGroup(String groupId) =>
      _request('DELETE', 'leave/$groupId', {});

  Future<void> deleteGroup(String groupId) => _request('DELETE', groupId, {});

  Future<void> updateRole(String username, GroupRole role, {String? groupId}) {
    final data = <String, Object?>{
      'username': username.trim(),
      'role': role.apiValue,
    };
    if (groupId != null) data['groupId'] = groupId;
    return _request('PATCH', 'role', data);
  }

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
