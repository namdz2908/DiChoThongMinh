import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog/catalog_models.dart';
import 'notification_cubit.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

@immutable
class NotificationInboxState {
  const NotificationInboxState({
    this.unreadCount = 0,
    this.newNotification,
    this.failure,
  });

  final int unreadCount;
  final NotificationRecord? newNotification;
  final NotificationFailure? failure;

  NotificationInboxState copyWith({
    int? unreadCount,
    NotificationRecord? newNotification,
    bool clearNewNotification = false,
    NotificationFailure? failure,
    bool clearFailure = false,
  }) => NotificationInboxState(
    unreadCount: unreadCount ?? this.unreadCount,
    newNotification: clearNewNotification
        ? null
        : newNotification ?? this.newNotification,
    failure: clearFailure ? null : failure ?? this.failure,
  );
}

class NotificationsInboxCubit extends Cubit<NotificationInboxState> {
  NotificationsInboxCubit(this._repository)
    : super(const NotificationInboxState());

  static const _pollInterval = Duration(seconds: 30);
  final NotificationsRepository _repository;
  Timer? _timer;
  String? _latestId;
  bool _hasInitialSnapshot = false;
  bool _isRefreshing = false;

  void start() {
    if (isClosed || _timer != null) return;
    unawaited(refresh());
    _timer = Timer.periodic(_pollInterval, (_) => unawaited(refresh()));
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  void resume() => start();

  void clearNewNotification() {
    if (!isClosed && state.newNotification != null) {
      emit(state.copyWith(clearNewNotification: true));
    }
  }

  Future<void> refresh() async {
    if (isClosed || _isRefreshing) return;
    _isRefreshing = true;
    try {
      final values = await Future.wait<Object>([
        _repository.getUnreadCount(),
        _repository.getNotifications(
          const NotificationQuery(
            pageSize: 1,
            status: NotificationDeliveryStatus.SENT,
          ),
        ),
      ]);
      if (isClosed) return;
      final unreadCount = values[0] as int;
      final latestPage = values[1] as PageResult<NotificationRecord>;
      final latest = latestPage.items.firstOrNull;
      final isNew =
          _hasInitialSnapshot && latest != null && latest.id != _latestId;
      _latestId = latest?.id;
      _hasInitialSnapshot = true;
      emit(
        state.copyWith(
          unreadCount: unreadCount,
          newNotification: isNew ? latest : null,
          clearNewNotification: !isNew,
          clearFailure: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      if (kDebugMode) {
        debugPrint('Notification inbox refresh failed (${error.runtimeType})');
      }
      emit(state.copyWith(failure: NotificationFailure.fromError(error)));
    } finally {
      _isRefreshing = false;
    }
  }

  @override
  Future<void> close() {
    pause();
    return super.close();
  }
}
