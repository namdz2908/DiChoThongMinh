import 'package:dio/dio.dart';

import 'token_storage.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://smartgrocery-be.onrender.com/it4788/',
);

enum ApiFailureType {
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  server,
  network,
  timeout,
  malformedResponse,
  unknown,
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.type = ApiFailureType.unknown,
    this.statusCode,
    this.code,
  });

  final String message;
  final ApiFailureType type;
  final int? statusCode;
  final String? code;

  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    final type = _failureType(error, statusCode);
    final code = data is Map && data['code'] is String
        ? data['code'] as String
        : null;
    if (error.error is FormatException) {
      return const ApiException(
        'Máy chủ trả về dữ liệu không đúng định dạng.',
        type: ApiFailureType.malformedResponse,
      );
    }
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return ApiException(
          message,
          type: type,
          statusCode: statusCode,
          code: code,
        );
      }
      if (message is List) {
        final messages = message.whereType<String>().toList();
        if (messages.isNotEmpty) {
          return ApiException(
            messages.join('\n'),
            type: type,
            statusCode: statusCode,
            code: code,
          );
        }
      }
    }
    if (statusCode == 401) {
      return ApiException(
        'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        type: ApiFailureType.unauthorized,
        statusCode: statusCode,
      );
    }
    if (statusCode == 403) {
      return ApiException(
        'Bạn không có quyền thực hiện thao tác này.',
        type: ApiFailureType.forbidden,
        statusCode: statusCode,
      );
    }
    if (type == ApiFailureType.timeout) {
      return const ApiException(
        'Kết nối đã quá thời gian chờ. Vui lòng thử lại.',
        type: ApiFailureType.timeout,
      );
    }
    if (error.response == null) {
      return const ApiException(
        'Không kết nối được máy chủ. Hãy kiểm tra API và kết nối mạng.',
        type: ApiFailureType.network,
      );
    }
    return ApiException(
      'Máy chủ trả về lỗi${statusCode == null ? '' : ' ($statusCode)'}.',
      type: type,
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}

ApiFailureType _failureType(DioException error, int? statusCode) {
  if (error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout) {
    return ApiFailureType.timeout;
  }
  if (error.response == null) return ApiFailureType.network;
  if (statusCode != null && statusCode >= 500) {
    return ApiFailureType.server;
  }
  return switch (statusCode) {
    400 => ApiFailureType.validation,
    401 => ApiFailureType.unauthorized,
    403 => ApiFailureType.forbidden,
    404 => ApiFailureType.notFound,
    409 => ApiFailureType.conflict,
    _ => ApiFailureType.unknown,
  };
}

class ApiClient {
  ApiClient({
    required this.tokenStorage,
    String baseUrl = apiBaseUrl,
    Dio? refreshDio,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
           connectTimeout: const Duration(seconds: 12),
           receiveTimeout: const Duration(seconds: 20),
           sendTimeout: const Duration(seconds: 20),
           headers: const {'Accept': 'application/json'},
         ),
       ),
       _refreshDio =
           refreshDio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
               connectTimeout: const Duration(seconds: 12),
               receiveTimeout: const Duration(seconds: 20),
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
            if (activeGroupId != null && activeGroupId!.isNotEmpty) {
              options.headers['x-group-id'] = activeGroupId;
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          if (error.response?.statusCode != 401 ||
              request.extra['skipAuth'] == true ||
              request.path.endsWith('user/refresh-token') ||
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
  final Dio dio;
  final Dio _refreshDio;
  void Function()? onSessionExpired;
  String? activeGroupId;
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
    if (refreshToken == null) {
      onSessionExpired?.call();
      return null;
    }

    try {
      final response = await _refreshDio.post<dynamic>(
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
        onSessionExpired?.call();
        return null;
      }
      rethrow;
    }
  }
}
