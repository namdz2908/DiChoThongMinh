import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'notification_models.dart';

abstract interface class NotificationsRepository {
  Future<PageResult<NotificationRecord>> getNotifications(
    NotificationQuery query,
  );
  Future<int> getUnreadCount();
  Future<NotificationRecord> markAsRead(String id);
}

class ApiNotificationsRepository implements NotificationsRepository {
  const ApiNotificationsRepository(this._api);
  final ApiClient _api;
  @override
  Future<PageResult<NotificationRecord>> getNotifications(
    NotificationQuery query,
  ) async {
    try {
      final response = await _api.dio.get<Object?>(
        'notifications',
        queryParameters: query.toQuery(),
      );
      final result = notificationPage(response.data);
      if (result.page != query.page || result.pageSize != query.pageSize) {
        throw const FormatException(
          'Notification pagination does not match request',
        );
      }
      return result;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<int> getUnreadCount() async {
    try {
      final response = await _api.dio.get<Object?>(
        'notifications/unread-count',
      );
      final data = response.data;
      if (data is! Map || data['count'] is! int || (data['count'] as int) < 0) {
        throw const FormatException('Invalid notification unread count');
      }
      return data['count'] as int;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<NotificationRecord> markAsRead(String id) async {
    try {
      final response = await _api.dio.patch<Object?>(
        'notifications/${Uri.encodeComponent(id)}/read',
      );
      return NotificationRecord.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
