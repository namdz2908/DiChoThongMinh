import 'package:di_cho_thong_minh/features/notifications/notifications.dart';
import 'package:di_cho_thong_minh/features/notifications/widgets/notification_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notification_test_support.dart';

void main() {
  test('nullable group/sentAt are valid and absent readAt means unread', () {
    final item = NotificationRecord.fromJson(notificationJson(sentAt: null));
    expect(item.groupId, isNull);
    expect(item.sentAt, isNull);
    expect(item.readAt, isNull);
    expect(item.isRead, isFalse);
    expect(item.status, NotificationDeliveryStatus.SENT);
    expect(notificationStatusLabel(item.status), 'Đã gửi');
    expect(
      NotificationRecord.fromJson(notificationJson(groupId: 'old-group'))
          .groupId,
      'old-group',
    );
  });
  test('timestamps preserve absolute instants including timezone offsets', () {
    expect(
      notificationTimestamp('2027-01-01T06:30:00+07:00'),
      DateTime.utc(2026, 12, 31, 23, 30),
    );
    expect(
      notificationTimestamp('2024-02-29T00:00:00.123456Z').microsecond,
      456,
    );
    final time = DateTime.utc(2026, 12, 31, 23, 30).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(
      formatNotificationTimestamp(time),
      '${two(time.hour)}:${two(time.minute)} · ${two(time.day)}/${two(time.month)}/${time.year}',
    );
  });
  test('invalid timestamps are rejected instead of normalizing calendar/time errors', () {
    for (final value in [
      '2026-02-29T00:00:00Z',
      '2026-02-30T00:00:00Z',
      '2026-12-20T24:00:00Z',
      '2026-12-20T00:00:60Z',
      '2026-12-20',
      '2026-12-20T00:00:00',
      '2026-12-20T00:00:00+24:00',
      '2026-12-20T00:00:00Z\n',
      '0000-01-01T00:00:00Z',
    ]) {
      expect(
        () => notificationTimestamp(value),
        throwsFormatException,
        reason: value,
      );
    }
  });
  test('unknown delivery states and invalid field types cannot become default states', () {
    for (final json in [
      notificationJson()..['status'] = 'READ',
      notificationJson()..['status'] = 'sent',
      notificationJson()..['title'] = null,
      notificationJson()..['body'] = 2,
      notificationJson()..['notificationType'] = ' ',
      notificationJson()..['groupId'] = 4,
    ]) {
      expect(() => NotificationRecord.fromJson(json), throwsFormatException);
    }
  });
  test(
    'unknown notification types remain free-form, case-sensitive values',
    () {
      final record = NotificationRecord.fromJson(
        notificationJson(type: 'customTypeV2'),
      );
      expect(record.notificationType, 'customTypeV2');
      expect(
        notificationTypeLabel(record.notificationType),
        'Loại khác: customTypeV2',
      );
      expect(
        notificationTypeLabel('SHOPPING_LIST_ASSIGNED'),
        'Phân công mua sắm',
      );
      expect(notificationTypeLabel('GROUP_DELETED'), 'Nhóm đã bị xóa');
    },
  );
  test('nullable keys are required but empty title/body are preserved as actual payload', () {
    expect(
      () => NotificationRecord.fromJson(notificationJson()..remove('sentAt')),
      throwsFormatException,
    );
    expect(
      () => NotificationRecord.fromJson(notificationJson()..remove('groupId')),
      throwsFormatException,
    );
    expect(
      () => NotificationRecord.fromJson(notificationJson()..remove('readAt')),
      throwsFormatException,
    );
    final item = NotificationRecord.fromJson(
      notificationJson(title: '', body: ''),
    );
    expect(item.title, isEmpty);
    expect(item.body, isEmpty);
  });
  test(
    'query trims optional type without uppercasing it and omits blank filters',
    () {
      expect(
        const NotificationQuery(
          status: NotificationDeliveryStatus.FAILED,
          notificationType: ' customTypeV2 ',
        ).toQuery(),
        {
          'page': 1,
          'pageSize': 20,
          'status': 'FAILED',
          'notificationType': 'customTypeV2',
        },
      );
      expect(const NotificationQuery(notificationType: '  ').toQuery(), {
        'page': 1,
        'pageSize': 20,
      });
      for (final query in [
        const NotificationQuery(page: 0),
        const NotificationQuery(pageSize: 101),
        NotificationQuery(notificationType: 'x' * 61),
      ]) {
        expect(query.toQuery, throwsFormatException);
      }
    },
  );
  test(
    'logical filter equality and pagination preserve delivery/type parameters',
    () {
      const query = NotificationQuery(
        status: NotificationDeliveryStatus.PENDING,
        notificationType: ' CODE ',
      );
      expect(
        query,
        const NotificationQuery(
          status: NotificationDeliveryStatus.PENDING,
          notificationType: 'CODE',
        ),
      );
      expect(query.atPage(2).toQuery(), {
        'page': 2,
        'pageSize': 20,
        'status': 'PENDING',
        'notificationType': 'CODE',
      });
      expect(
        query,
        isNot(
          const NotificationQuery(
            status: NotificationDeliveryStatus.PENDING,
            notificationType: 'code',
          ),
        ),
      );
    },
  );
  test(
    'domain pagination uses pageSize and rejects malformed envelopes/counts',
    () {
      final page = notificationPage(
        notificationsPageJson([notificationJson()], page: 2, total: 41),
      );
      expect(page.page, 2);
      expect(page.hasNextPage, isTrue);
      expect(() => page.items.clear(), throwsUnsupportedError);
      expect(notificationPage(notificationsPageJson([])).items, isEmpty);
      expect(
        () => notificationPage({
          'data': [],
          'meta': {'page': 1, 'limit': 20, 'total': 0},
        }),
        throwsFormatException,
      );
      expect(
        () => notificationPage(
          notificationsPageJson([notificationJson()], total: 0),
        ),
        throwsFormatException,
      );
    },
  );
}
