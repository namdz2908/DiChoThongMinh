import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/token_storage.dart';

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.email,
    required this.fullName,
    this.isSystemAdmin = false,
  });

  final String id;
  final String email;
  final String fullName;
  final bool isSystemAdmin;
}

class AuthRepository {
  const AuthRepository(this.api, this.storage);

  final ApiClient api;
  final TokenStorage storage;

  Future<AuthenticatedUser> login({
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
      final isSystemAdmin = user['isSystemAdmin'] is bool
          ? user['isSystemAdmin'] as bool
          : false;
      return AuthenticatedUser(
        id: user['id'] as String,
        email: user['email'] as String,
        fullName: user['fullName'] is String ? user['fullName'] as String : '',
        isSystemAdmin: isSystemAdmin,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<AuthenticatedUser> getCurrentUser() async {
    try {
      final response = await api.dio.get<dynamic>('user');
      final user = response.data;
      if (user is! Map || user['id'] is! String || user['email'] is! String) {
        throw const FormatException('Invalid profile response');
      }
      return AuthenticatedUser(
        id: user['id'] as String,
        email: user['email'] as String,
        fullName: user['fullName'] is String ? user['fullName'] as String : '',
        isSystemAdmin: user['isSystemAdmin'] is bool
            ? user['isSystemAdmin'] as bool
            : false,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      await api.dio.post<void>(
        'user',
        data: {
          'email': email.trim().toLowerCase(),
          'password': password,
          'name': name.trim(),
        },
        options: Options(extra: {'skipAuth': true}),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    try {
      await api.dio.post<void>(
        'user/verify-email',
        data: {'email': email.trim().toLowerCase(), 'code': code.trim()},
        options: Options(extra: {'skipAuth': true}),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> sendVerificationCode({required String email}) async {
    try {
      await api.dio.post<void>(
        'user/send-verification-code',
        data: {'email': email.trim().toLowerCase()},
        options: Options(extra: {'skipAuth': true}),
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
