import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

enum NotificationsStatus { initial, loading, success, empty, failure }

enum NotificationFailureKind {
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  server,
  network,
  invalidResponse,
  unknown,
}

@immutable
class NotificationFailure {
  const NotificationFailure(this.kind, this.message);
  final NotificationFailureKind kind;
  final String message;
  factory NotificationFailure.fromError(Object error) {
    if (error is FormatException) {
      return const NotificationFailure(
        NotificationFailureKind.invalidResponse,
        'Dữ liệu thông báo không hợp lệ. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => const NotificationFailure(
          NotificationFailureKind.validation,
          'Bộ lọc thông báo chưa hợp lệ. Kiểm tra loại và trạng thái gửi.',
        ),
        401 => const NotificationFailure(
          NotificationFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const NotificationFailure(
          NotificationFailureKind.forbidden,
          'Bạn không có quyền xem các thông báo này.',
        ),
        404 => const NotificationFailure(
          NotificationFailureKind.notFound,
          'Dữ liệu thông báo không còn khả dụng. Vui lòng tải lại.',
        ),
        409 => const NotificationFailure(
          NotificationFailureKind.conflict,
          'Dữ liệu vừa thay đổi. Vui lòng tải lại thông báo.',
        ),
        final int code when code >= 500 => const NotificationFailure(
          NotificationFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const NotificationFailure(
          NotificationFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const NotificationFailure(
          NotificationFailureKind.unknown,
          'Không tải được thông báo. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) {
      debugPrint('Notification read failed (${error.runtimeType})');
    }
    return const NotificationFailure(
      NotificationFailureKind.unknown,
      'Không tải được thông báo. Vui lòng thử lại.',
    );
  }
}

@immutable
class NotificationsState {
  const NotificationsState({
    this.query = const NotificationQuery(),
    this.status = NotificationsStatus.initial,
    this.data,
    this.failure,
  });
  final NotificationQuery query;
  final NotificationsStatus status;
  final PageResult<NotificationRecord>? data;
  final NotificationFailure? failure;
}

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(
    this._repository, {
    NotificationQuery query = const NotificationQuery(),
  }) : super(NotificationsState(query: query));
  final NotificationsRepository _repository;
  int _requestId = 0;
  Future<void> load({NotificationQuery? query}) async {
    if (isClosed) return;
    final next = query ?? state.query;
    final previous = next == state.query ? state.data : null;
    final request = ++_requestId;
    emit(
      NotificationsState(
        query: next,
        status: NotificationsStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _repository.getNotifications(next);
      if (isClosed || request != _requestId) return;
      emit(
        NotificationsState(
          query: next,
          status: data.items.isEmpty
              ? NotificationsStatus.empty
              : NotificationsStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        NotificationsState(
          query: next,
          status: NotificationsStatus.failure,
          data: previous,
          failure: NotificationFailure.fromError(error),
        ),
      );
    }
  }

  Future<void> goToPage(int page) async {
    if (state.status == NotificationsStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }

  Future<bool> markAsRead(String id) async {
    if (isClosed) return false;
    try {
      await _repository.markAsRead(id);
      await load();
      return state.status != NotificationsStatus.failure;
    } catch (error) {
      if (isClosed) return false;
      emit(
        NotificationsState(
          query: state.query,
          status: NotificationsStatus.failure,
          data: state.data,
          failure: NotificationFailure.fromError(error),
        ),
      );
      return false;
    }
  }
}
