import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/token_storage.dart';

class AuthenticatedAdmin {
  const AuthenticatedAdmin({required this.id, required this.email});

  final String id;
  final String email;
}

class AuthRepository {
  const AuthRepository(this.api, this.storage);

  final ApiClient api;
  final TokenStorage storage;

  Future<AuthenticatedAdmin> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await api.dio.post<dynamic>(
        'user/login',
        data: {'email': email.trim(), 'password': password},
        options: Options(extra: {'skipAuth': true}),
      );
      final payload = response.data;
      if (payload is! Map ||
          payload['accessToken'] is! String ||
          payload['refreshToken'] is! String ||
          payload['user'] is! Map) {
        throw const FormatException('Invalid login response');
      }
      final user = payload['user'] as Map;
      if (user['id'] is! String || user['email'] is! String) {
        throw const FormatException('Invalid user in login response');
      }
      await storage.saveTokens(
        accessToken: payload['accessToken'] as String,
        refreshToken: payload['refreshToken'] as String,
      );
      return AuthenticatedAdmin(
        id: user['id'] as String,
        email: user['email'] as String,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<AuthenticatedAdmin> getCurrentUser() async {
    try {
      final response = await api.dio.get<dynamic>('user');
      final user = response.data;
      if (user is! Map || user['id'] is! String || user['email'] is! String) {
        throw const FormatException('Invalid profile response');
      }
      return AuthenticatedAdmin(
        id: user['id'] as String,
        email: user['email'] as String,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> logout() async {
    final refreshToken = await storage.readRefreshToken();
    try {
      if (refreshToken != null) {
        await api.dio.post<void>(
          'user/logout',
          data: {'refreshToken': refreshToken},
          options: Options(extra: {'skipAuth': true}),
        );
      }
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    } finally {
      await storage.clear();
    }
  }

  Future<void> clearSession() => storage.clear();
}
