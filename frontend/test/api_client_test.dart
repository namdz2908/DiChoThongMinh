import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';

void main() {
  test('preserves structured authentication error codes', () {
    final request = RequestOptions(path: 'user/login');
    final exception = ApiException.fromDio(
      DioException(
        requestOptions: request,
        response: Response<dynamic>(
          requestOptions: request,
          statusCode: 403,
          data: {
            'code': 'EMAIL_NOT_VERIFIED',
            'message': 'Vui lòng xác minh email trước khi đăng nhập',
          },
        ),
      ),
    );

    expect(exception.code, 'EMAIL_NOT_VERIFIED');
    expect(exception.statusCode, 403);
    expect(exception.message, 'Vui lòng xác minh email trước khi đăng nhập');
  });

  group('ApiClient refresh handling', () {
    test('refreshes once for concurrent 401 responses', () async {
      final storage = _MemoryTokenStorage(
        accessToken: 'expired-access',
        refreshToken: 'valid-refresh',
      );
      final adapter = _ScriptedAdapter();
      final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = adapter;
      final api = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://api.test/',
        refreshDio: refreshDio,
      )..dio.httpClientAdapter = adapter;

      final responses = await Future.wait([
        api.dio.get<dynamic>('resource'),
        api.dio.get<dynamic>('resource'),
      ]);

      expect(
        responses.map((response) => response.statusCode),
        everyElement(200),
      );
      expect(adapter.refreshCalls, 1);
      expect(storage.accessToken, 'new-access');
      expect(storage.refreshToken, 'new-refresh');
    });

    test('does not refresh a forbidden response', () async {
      final storage = _MemoryTokenStorage(
        accessToken: 'access',
        refreshToken: 'valid-refresh',
      );
      final adapter = _ScriptedAdapter(resourceStatus: 403);
      final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = adapter;
      final api = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://api.test/',
        refreshDio: refreshDio,
      )..dio.httpClientAdapter = adapter;

      await expectLater(
        api.dio.get<dynamic>('resource'),
        throwsA(isA<DioException>()),
      );

      expect(adapter.refreshCalls, 0);
      expect(storage.clearCalls, 0);
    });

    test('clears session when refresh token is rejected', () async {
      final storage = _MemoryTokenStorage(
        accessToken: 'expired-access',
        refreshToken: 'rejected-refresh',
      );
      final adapter = _ScriptedAdapter(rejectRefresh: true);
      final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = adapter;
      final api = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://api.test/',
        refreshDio: refreshDio,
      )..dio.httpClientAdapter = adapter;
      var expiredEvents = 0;
      api.onSessionExpired = () => expiredEvents++;

      await expectLater(
        api.dio.get<dynamic>('resource'),
        throwsA(isA<DioException>()),
      );

      expect(adapter.refreshCalls, 1);
      expect(storage.clearCalls, greaterThanOrEqualTo(1));
      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
      expect(expiredEvents, 1);
    });
  });
}

class _MemoryTokenStorage extends TokenStorage {
  _MemoryTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;
  int clearCalls = 0;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    accessToken = null;
    refreshToken = null;
  }
}

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter({this.resourceStatus = 401, this.rejectRefresh = false});

  final int resourceStatus;
  final bool rejectRefresh;
  int refreshCalls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path.endsWith('/user/refresh-token')) {
      refreshCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (rejectRefresh) {
        return _jsonResponse(401, {'message': 'Refresh token rejected'});
      }
      return _jsonResponse(200, {
        'accessToken': 'new-access',
        'refreshToken': 'new-refresh',
        'tokenType': 'Bearer',
      });
    }

    if (options.uri.path.endsWith('/resource')) {
      if (options.headers['Authorization'] == 'Bearer new-access') {
        return _jsonResponse(200, {'ok': true});
      }
      return _jsonResponse(resourceStatus, {'message': 'Request rejected'});
    }

    return _jsonResponse(404, {'message': 'Not found'});
  }

  ResponseBody _jsonResponse(int statusCode, Object body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
