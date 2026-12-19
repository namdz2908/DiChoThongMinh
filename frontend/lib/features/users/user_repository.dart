import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import 'user_models.dart';

class UserRepository {
  const UserRepository(this.api);

  final ApiClient api;

  Future<UserProfile> getProfile() async {
    try {
      final response = await api.dio.get<dynamic>('user');
      return UserProfile.fromJson(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<UserProfile> updateUsername(String username) async {
    try {
      final response = await api.dio.put<dynamic>(
        'user',
        data: {'username': username.trim()},
      );
      return UserProfile.fromJson(response.data);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      await api.dio.post<void>(
        'user/change-password',
        data: {'oldPassword': oldPassword, 'newPassword': newPassword},
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> deactivate() async {
    try {
      await api.dio.delete<void>('user');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
