import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/notifications/notifications.dart';

Map<String, dynamic> notificationJson({
  String id = 'notification-1',
  String? groupId,
  String type = 'FRIDGE_EXPIRY_DIGEST',
  String title = 'Thực phẩm sắp hết hạn',
  String body = 'Cà rốt còn 1 ngày.',
  String status = 'SENT',
  String? sentAt = '2026-12-20T02:00:00.000Z',
}) => {
  'id': id,
  'groupId': groupId,
  'notificationType': type,
  'title': title,
  'body': body,
  'status': status,
  'sentAt': sentAt,
  'createdAt': '2026-12-20T01:00:00.000Z',
};
Map<String, dynamic> notificationsPageJson(
  List<Object?> values, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) => {
  'data': values,
  'meta': {'page': page, 'pageSize': pageSize, 'total': total ?? values.length},
};

class TestNotificationsRepository implements NotificationsRepository {
  List<NotificationRecord> records = [
    NotificationRecord.fromJson(notificationJson()),
  ];
  int total = 1;
  final queries = <NotificationQuery>[];
  Object? failure;
  Future<PageResult<NotificationRecord>> Function(NotificationQuery)? read;
  @override
  Future<PageResult<NotificationRecord>> getNotifications(
    NotificationQuery query,
  ) async {
    queries.add(query);
    query.toQuery();
    if (read != null) return read!(query);
    if (failure case final Object error) throw error;
    return PageResult(
      items: records,
      page: query.page,
      pageSize: query.pageSize,
      total: total,
    );
  }
}
