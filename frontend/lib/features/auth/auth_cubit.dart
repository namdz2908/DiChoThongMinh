import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../admin/admin_repository.dart';
import 'auth_repository.dart';

enum AuthStatus { checking, signedOut, signedIn }

class AuthState {
  const AuthState({
    this.status = AuthStatus.checking,
    this.admin,
    this.message,
  });

  final AuthStatus status;
  final AuthenticatedAdmin? admin;
  final String? message;

  AuthState copyWith({
    AuthStatus? status,
    AuthenticatedAdmin? admin,
    String? message,
    bool clearMessage = false,
  }) => AuthState(
    status: status ?? this.status,
    admin: admin ?? this.admin,
    message: clearMessage ? null : message ?? this.message,
  );
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._auth, this._admin) : super(const AuthState());

  final AuthRepository _auth;
  final AdminRepository _admin;

  Future<void> restoreSession() async {
    try {
      final token = await _auth.storage.readAccessToken();
      if (token == null) {
        emit(const AuthState(status: AuthStatus.signedOut));
        return;
      }
      await _admin.verifyAdminAccess();
      final admin = await _auth.getCurrentUser();
      emit(
        state.copyWith(
          status: AuthStatus.signedIn,
          admin: admin,
          clearMessage: true,
        ),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _auth.clearSession();
      }
      emit(AuthState(status: AuthStatus.signedOut, message: error.message));
    } on FormatException {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    } on PlatformException {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Không thể truy cập vùng lưu phiên đăng nhập.',
        ),
      );
    }
  }

  Future<void> login(String email, String password) async {
    emit(state.copyWith(status: AuthStatus.checking, clearMessage: true));
    try {
      final admin = await _auth.login(email: email, password: password);
      await _admin.verifyAdminAccess();
      emit(AuthState(status: AuthStatus.signedIn, admin: admin));
    } on ApiException catch (error) {
      await _auth.clearSession();
      emit(AuthState(status: AuthStatus.signedOut, message: error.message));
    } on FormatException {
      await _auth.clearSession();
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    } on PlatformException {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Không thể lưu phiên đăng nhập an toàn trên thiết bị.',
        ),
      );
    }
  }

  Future<void> logout() async {
    String? message;
    try {
      await _auth.logout();
    } on ApiException catch (error) {
      message = error.message;
    } on PlatformException {
      message = 'Không thể xóa phiên đăng nhập đã lưu.';
    }
    emit(AuthState(status: AuthStatus.signedOut, message: message));
  }
}
