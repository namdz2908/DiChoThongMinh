import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/notifications/notifications.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notification_test_support.dart';

class _Storage extends TokenStorage {
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Object? body;
  int status = 200;
  bool offline = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.method != 'GET' ||
        options.uri.path != '/it4788/notifications') {
      throw StateError('Unexpected notification route');
    }
    if (offline) {
      throw DioException.connectionTimeout(
        requestOptions: options,
        timeout: const Duration(seconds: 12),
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late ApiClient api;
  late _Adapter adapter;
  late NotificationsRepository repository;
  setUp(() {
    api = ApiClient(tokenStorage: _Storage());
    adapter = _Adapter();
    api.dio.httpClientAdapter = adapter;
    repository = ApiNotificationsRepository(api);
  });
  tearDown(() => api.dio.close(force: true));
  test('GET list uses shared JWT, pageSize and exact filters without user/group targeting', () async {
    adapter.body = notificationsPageJson(
      [notificationJson()],
      page: 2,
      total: 41,
    );
    final result = await repository.getNotifications(
      const NotificationQuery(
        page: 2,
        status: NotificationDeliveryStatus.PENDING,
        notificationType: ' customTypeV2 ',
      ),
    );
    final request = adapter.requests.single;
    expect(request.headers['Authorization'], 'Bearer test-token');
    expect(request.queryParameters, {
      'page': 2,
      'pageSize': 20,
      'status': 'PENDING',
      'notificationType': 'customTypeV2',
    });
    expect(request.data, isNull);
    expect(result.items.single.groupId, isNull);
  });
  test('no filters omit optional keys and all requests stay on read-only list route', () async {
    adapter.body = notificationsPageJson([notificationJson()]);
    await repository.getNotifications(const NotificationQuery());
    await repository.getNotifications(
      const NotificationQuery(notificationType: ' '),
    );
    expect(adapter.requests, hasLength(2));
    expect(
      adapter.requests.every(
        (request) => request.method == 'GET' && request.path == 'notifications',
      ),
      isTrue,
    );
    expect(adapter.requests.last.queryParameters, {'page': 1, 'pageSize': 20});
  });
  test('pagination metadata must correspond to the request', () async {
    adapter.body = notificationsPageJson(
      [notificationJson()],
      page: 1,
      total: 41,
    );
    await expectLater(
      repository.getNotifications(const NotificationQuery(page: 2)),
      throwsFormatException,
    );
    adapter.body = notificationsPageJson([notificationJson()], pageSize: 10);
    await expectLater(
      repository.getNotifications(const NotificationQuery()),
      throwsFormatException,
    );
  });
  test('invalid query is rejected before network', () async {
    await expectLater(
      repository.getNotifications(const NotificationQuery(pageSize: 101)),
      throwsFormatException,
    );
    await expectLater(
      repository.getNotifications(
        NotificationQuery(notificationType: 'x' * 61),
      ),
      throwsFormatException,
    );
    expect(adapter.requests, isEmpty);
  });
  test('HTTP errors including 401/403/409 remain typed and are not silently retried', () async {
    for (final status in [400, 401, 403, 404, 409, 500]) {
      adapter.status = status;
      adapter.body = {
        'message': ['error', 'secret detail'],
      };
      await expectLater(
        repository.getNotifications(const NotificationQuery()),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'status',
            status,
          ),
        ),
      );
    }
    expect(adapter.requests, hasLength(6));
  });
  test(
    'offline failure never becomes an empty result or fake notification',
    () async {
      adapter.offline = true;
      await expectLater(
        repository.getNotifications(const NotificationQuery()),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'status',
            isNull,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    },
  );
  test(
    'malformed data fails instead of accepting a detail wrapper/default status',
    () async {
      for (final body in [
        {
          'data': {
            'data': [notificationJson()],
          },
        },
        notificationsPageJson([notificationJson()..['status'] = 'READ']),
        notificationsPageJson([
          notificationJson()..['createdAt'] = '2026-12-20',
        ]),
      ]) {
        adapter.body = body;
        await expectLater(
          repository.getNotifications(const NotificationQuery()),
          throwsFormatException,
        );
      }
    },
  );
}
