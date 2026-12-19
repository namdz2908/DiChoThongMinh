import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'user_models.dart';
import 'user_repository.dart';

enum UserStatus { initial, loading, success, failure }

class UserState {
  const UserState({
    this.status = UserStatus.initial,
    this.profile,
    this.isSubmitting = false,
    this.message,
    this.failure,
  });

  final UserStatus status;
  final UserProfile? profile;
  final bool isSubmitting;
  final String? message;
  final ApiException? failure;

  UserState copyWith({
    UserStatus? status,
    UserProfile? profile,
    bool? isSubmitting,
    String? message,
    ApiException? failure,
    bool clearFeedback = false,
  }) => UserState(
    status: status ?? this.status,
    profile: profile ?? this.profile,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    message: clearFeedback ? null : message ?? this.message,
    failure: clearFeedback ? null : failure ?? this.failure,
  );
}

class UserCubit extends Cubit<UserState> {
  UserCubit(this._repository) : super(const UserState());

  final UserRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: UserStatus.loading, clearFeedback: true));
    try {
      final profile = await _repository.getProfile();
      emit(UserState(status: UserStatus.success, profile: profile));
    } on ApiException catch (error) {
      emit(UserState(status: UserStatus.failure, failure: error));
    } on FormatException {
      emit(
        const UserState(
          status: UserStatus.failure,
          failure: ApiException(
            'Máy chủ trả về hồ sơ không đúng định dạng.',
            type: ApiFailureType.malformedResponse,
          ),
        ),
      );
    }
  }

  Future<bool> updateUsername(String username) async {
    emit(state.copyWith(isSubmitting: true, clearFeedback: true));
    try {
      final profile = await _repository.updateUsername(username);
      emit(
        UserState(
          status: UserStatus.success,
          profile: profile,
          message: 'Cập nhật username thành công.',
        ),
      );
      return true;
    } on ApiException catch (error) {
      emit(state.copyWith(isSubmitting: false, failure: error));
      return false;
    }
  }

  Future<bool> changePassword(String oldPassword, String newPassword) async {
    emit(state.copyWith(isSubmitting: true, clearFeedback: true));
    try {
      await _repository.changePassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
      );
      emit(
        state.copyWith(
          isSubmitting: false,
          message: 'Đổi mật khẩu thành công.',
        ),
      );
      return true;
    } on ApiException catch (error) {
      emit(state.copyWith(isSubmitting: false, failure: error));
      return false;
    }
  }

  Future<bool> deactivate() async {
    emit(state.copyWith(isSubmitting: true, clearFeedback: true));
    try {
      await _repository.deactivate();
      return true;
    } on ApiException catch (error) {
      emit(state.copyWith(isSubmitting: false, failure: error));
      return false;
    }
  }
}
