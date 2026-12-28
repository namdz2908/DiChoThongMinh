import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/notifications/notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notification_test_support.dart';

void main() {
  test('older request failure cannot replace latest filter result', () async {
    final old = Completer<PageResult<NotificationRecord>>();
    final latest = Completer<PageResult<NotificationRecord>>();
    final repo = TestNotificationsRepository()
      ..read = (q) => q.status == null ? old.future : latest.future;
    final cubit = NotificationsCubit(repo);
    final a = cubit.load();
    final b = cubit.load(
      query: const NotificationQuery(status: NotificationDeliveryStatus.FAILED),
    );
    latest.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await b;
    old.completeError(const ApiException('old'));
    await a;
    expect(cubit.state.status, NotificationsStatus.empty);
    expect(cubit.state.query.status, NotificationDeliveryStatus.FAILED);
    await cubit.close();
  });
  test('older successful page cannot overwrite a newer response', () async {
    final old = Completer<PageResult<NotificationRecord>>();
    final latest = Completer<PageResult<NotificationRecord>>();
    final repo = TestNotificationsRepository()
      ..read = (q) => q.page == 1 ? old.future : latest.future;
    final cubit = NotificationsCubit(repo);
    final a = cubit.load();
    final b = cubit.load(query: const NotificationQuery(page: 2));
    latest.complete(
      PageResult(items: repo.records, page: 2, pageSize: 20, total: 21),
    );
    await b;
    old.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await a;
    expect(cubit.state.query.page, 2);
    expect(cubit.state.data?.items, hasLength(1));
    await cubit.close();
  });
  test('same semantic query retains data during failed refresh and explicit retry recovers', () async {
    final repo = TestNotificationsRepository();
    final cubit = NotificationsCubit(repo);
    await cubit.load();
    repo.failure = const ApiException('offline');
    await cubit.load(query: const NotificationQuery(notificationType: '  '));
    expect(cubit.state.data?.items.single.id, 'notification-1');
    expect(cubit.state.failure?.kind, NotificationFailureKind.network);
    repo.failure = null;
    await cubit.load();
    expect(cubit.state.status, NotificationsStatus.success);
    expect(repo.queries, hasLength(3));
    await cubit.close();
  });
  test(
    'changed filter failure clears old results without becoming empty success',
    () async {
      final repo = TestNotificationsRepository();
      final cubit = NotificationsCubit(repo);
      await cubit.load();
      repo.failure = const ApiException('Forbidden', statusCode: 403);
      await cubit.load(
        query: const NotificationQuery(notificationType: 'NEW_TYPE'),
      );
      expect(cubit.state.data, isNull);
      expect(cubit.state.status, NotificationsStatus.failure);
      expect(cubit.state.failure?.kind, NotificationFailureKind.forbidden);
      await cubit.close();
    },
  );
  test('empty is reserved for successful empty API responses', () async {
    final repo = TestNotificationsRepository()
      ..records = []
      ..total = 0;
    final cubit = NotificationsCubit(repo);
    await cubit.load();
    expect(cubit.state.status, NotificationsStatus.empty);
    expect(cubit.state.failure, isNull);
    await cubit.close();
  });
  test('inbox counts unread and announces only notifications newer than its initial snapshot', () async {
    final repo = TestNotificationsRepository();
    final cubit = NotificationsInboxCubit(repo);
    await cubit.refresh();
    expect(cubit.state.unreadCount, 1);
    expect(cubit.state.newNotification, isNull);

    repo
      ..records = [
        NotificationRecord.fromJson(
          notificationJson(id: 'notification-2', title: 'Danh sách được giao'),
        ),
        ...repo.records,
      ]
      ..unreadCount = 2;
    await cubit.refresh();
    expect(cubit.state.unreadCount, 2);
    expect(cubit.state.newNotification?.id, 'notification-2');

    cubit.clearNewNotification();
    await cubit.refresh();
    expect(cubit.state.newNotification, isNull);
    await cubit.close();
  });
  test(
    'pagination guards exhausted/loading pages and preserves applied filters',
    () async {
      final repo = TestNotificationsRepository();
      final cubit = NotificationsCubit(
        repo,
        query: const NotificationQuery(
          status: NotificationDeliveryStatus.SENT,
          notificationType: 'TYPE',
        ),
      );
      await cubit.load();
      await cubit.goToPage(2);
      await cubit.goToPage(0);
      expect(repo.queries, hasLength(1));
      final pending = Completer<PageResult<NotificationRecord>>();
      repo.read = (_) => pending.future;
      final refresh = cubit.load();
      await cubit.goToPage(2);
      expect(repo.queries, hasLength(2));
      pending.complete(
        PageResult(items: repo.records, page: 1, pageSize: 20, total: 21),
      );
      await refresh;
      repo.read = null;
      repo.total = 21;
      await cubit.goToPage(2);
      expect(repo.queries.last.toQuery(), {
        'page': 2,
        'pageSize': 20,
        'status': 'SENT',
        'notificationType': 'TYPE',
      });
      await cubit.close();
    },
  );
  test('response after dispose is ignored safely', () async {
    final pending = Completer<PageResult<NotificationRecord>>();
    final repo = TestNotificationsRepository()..read = (_) => pending.future;
    final cubit = NotificationsCubit(repo);
    final read = cubit.load();
    await cubit.close();
    pending.completeError(const FormatException());
    await read;
    expect(cubit.state.status, NotificationsStatus.loading);
  });
  test('failure mapping is typed and hides raw server messages', () {
    for (final pair in {
      400: NotificationFailureKind.validation,
      401: NotificationFailureKind.unauthorized,
      403: NotificationFailureKind.forbidden,
      404: NotificationFailureKind.notFound,
      409: NotificationFailureKind.conflict,
      500: NotificationFailureKind.server,
    }.entries) {
      final failure = NotificationFailure.fromError(
        ApiException('secret-id', statusCode: pair.key),
      );
      expect(failure.kind, pair.value);
      expect(failure.message, isNot(contains('secret-id')));
    }
    expect(
      NotificationFailure.fromError(const FormatException()).kind,
      NotificationFailureKind.invalidResponse,
    );
  });
}
