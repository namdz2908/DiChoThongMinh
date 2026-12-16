import 'package:dio/dio.dart';

import 'token_storage.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:3000/it4788/',
);

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return ApiException(message, statusCode: statusCode);
      }
      if (message is List) {
        final messages = message.whereType<String>().toList();
        if (messages.isNotEmpty) {
          return ApiException(messages.join('\n'), statusCode: statusCode);
        }
      }
      if (error.error is FormatException) {
        return const ApiException(
          'Máy chủ trả về dữ liệu không đúng định dạng.',
        );
      }
    }
    if (statusCode == 401) {
      return ApiException(
        'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 403) {
      return ApiException(
        'Tài khoản không có quyền quản trị.',
        statusCode: statusCode,
      );
    }
    if (error.response == null) {
      return const ApiException(
        'Không kết nối được máy chủ. Hãy kiểm tra API và kết nối mạng.',
      );
    }
    return ApiException(
      'Máy chủ trả về lỗi${statusCode == null ? '' : ' ($statusCode)'}.',
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({required this.tokenStorage, String baseUrl = apiBaseUrl})
    : _baseUrl = baseUrl,
      dio = Dio(
        BaseOptions(
          baseUrl: baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(seconds: 20),
          headers: const {'Accept': 'application/json'},
        ),
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] != true) {
            final token = await tokenStorage.readAccessToken();
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          if (error.response?.statusCode != 401 ||
              request.extra['skipAuth'] == true ||
              request.extra['retriedAfterRefresh'] == true) {
            handler.next(error);
            return;
          }

          try {
            final token = await _refreshAccessToken();
            if (token == null) {
              handler.next(error);
              return;
            }
            request
              ..extra['retriedAfterRefresh'] = true
              ..headers['Authorization'] = 'Bearer $token';
            handler.resolve(await dio.fetch<dynamic>(request));
          } on DioException catch (refreshError) {
            handler.next(refreshError);
          } on FormatException catch (refreshError) {
            handler.next(
              DioException(
                requestOptions: request,
                error: refreshError,
                type: DioExceptionType.unknown,
              ),
            );
          }
        },
      ),
    );
  }

  final TokenStorage tokenStorage;
  final String _baseUrl;
  final Dio dio;
  Future<String?>? _refreshInProgress;

  Future<String?> _refreshAccessToken() async {
    final current = _refreshInProgress;
    if (current != null) return current;

    final pending = _performRefresh();
    _refreshInProgress = pending;
    try {
      return await pending;
    } finally {
      _refreshInProgress = null;
    }
  }

  Future<String?> _performRefresh() async {
    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null) return null;

    try {
      final response =
          await Dio(
            BaseOptions(
              baseUrl: _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/',
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 20),
            ),
          ).post<dynamic>(
            'user/refresh-token',
            data: {'refreshToken': refreshToken},
          );
      final data = response.data;
      if (data is! Map ||
          data['accessToken'] is! String ||
          data['refreshToken'] is! String) {
        throw const FormatException('Invalid token refresh response');
      }
      final accessToken = data['accessToken'] as String;
      await tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: data['refreshToken'] as String,
      );
      return accessToken;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await tokenStorage.clear();
        return null;
      }
      rethrow;
    }
  }
}
