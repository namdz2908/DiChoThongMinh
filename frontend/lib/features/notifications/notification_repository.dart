import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'notification_models.dart';

abstract interface class NotificationsRepository {
  Future<PageResult<NotificationRecord>> getNotifications(
    NotificationQuery query,
  );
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
}
