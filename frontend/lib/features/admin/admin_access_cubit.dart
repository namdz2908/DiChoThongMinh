import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'admin_repository.dart';

enum AdminAccessStatus { checking, allowed, denied, failure }

class AdminAccessState {
  const AdminAccessState({required this.status, this.message});

  const AdminAccessState.checking()
    : status = AdminAccessStatus.checking,
      message = null;

  final AdminAccessStatus status;
  final String? message;
}

class AdminAccessCubit extends Cubit<AdminAccessState> {
  AdminAccessCubit(this._repository) : super(const AdminAccessState.checking());

  final AdminRepository _repository;

  Future<void> verify() async {
    emit(const AdminAccessState.checking());
    try {
      await _repository.verifyAdminAccess();
      emit(const AdminAccessState(status: AdminAccessStatus.allowed));
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.forbidden) {
        emit(
          const AdminAccessState(
            status: AdminAccessStatus.denied,
            message: 'Tài khoản không có quyền quản trị hệ thống.',
          ),
        );
        return;
      }
      emit(
        AdminAccessState(
          status: AdminAccessStatus.failure,
          message: error.message,
        ),
      );
    } on FormatException {
      emit(
        const AdminAccessState(
          status: AdminAccessStatus.failure,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }
}
