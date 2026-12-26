import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'auth_repository.dart';

enum AuthStatus { checking, signedOut, signedIn }

class AuthState {
  const AuthState({
    this.status = AuthStatus.checking,
    this.user,
    this.message,
    this.isSubmitting = false,
    this.verificationEmail,
  });

  final AuthStatus status;
  final AuthenticatedUser? user;
  final String? message;
  final bool isSubmitting;
  final String? verificationEmail;

  AuthState copyWith({
    AuthStatus? status,
    AuthenticatedUser? user,
    String? message,
    bool? isSubmitting,
    String? verificationEmail,
    bool clearMessage = false,
    bool clearVerificationEmail = false,
  }) => AuthState(
    status: status ?? this.status,
    user: user ?? this.user,
    message: clearMessage ? null : message ?? this.message,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    verificationEmail: clearVerificationEmail
        ? null
        : verificationEmail ?? this.verificationEmail,
  );
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._auth) : super(const AuthState());

  final AuthRepository _auth;

  Future<void> restoreSession() async {
    try {
      final accessToken = await _auth.storage.readAccessToken();
      final refreshToken = await _auth.storage.readRefreshToken();
      if (accessToken == null && refreshToken == null) {
        emit(const AuthState(status: AuthStatus.signedOut));
        return;
      }
      final user = await _auth.getCurrentUser();
      emit(
        state.copyWith(
          status: AuthStatus.signedIn,
          user: user,
          clearMessage: true,
        ),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _auth.clearSession();
      }
      emit(AuthState(status: AuthStatus.signedOut, message: error.message));
    } on FormatException {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    } on PlatformException {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: 'Không thể truy cập vùng lưu phiên đăng nhập.',
        ),
      );
    }
  }

  Future<void> login(String email, String password) async {
    emit(state.copyWith(isSubmitting: true, clearMessage: true));
    try {
      final user = await _auth.login(email: email, password: password);
      emit(AuthState(status: AuthStatus.signedIn, user: user));
    } on ApiException catch (error) {
      await _auth.clearSession();
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: error.message,
          verificationEmail: error.code == 'EMAIL_NOT_VERIFIED'
              ? email.trim().toLowerCase()
              : state.verificationEmail,
        ),
      );
    } on FormatException {
      await _auth.clearSession();
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
          verificationEmail: state.verificationEmail,
        ),
      );
    } on PlatformException {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: 'Không thể lưu phiên đăng nhập an toàn trên thiết bị.',
          verificationEmail: state.verificationEmail,
        ),
      );
    }
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
  }) async {
    emit(state.copyWith(isSubmitting: true, clearMessage: true));
    try {
      await _auth.register(email: email, password: password, name: name);
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          verificationEmail: email.trim().toLowerCase(),
          message: 'Tài khoản đã được tạo. Email xác minh đang được gửi; hãy kiểm tra cả thư mục Spam.',
        ),
      );
    } on ApiException catch (error) {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: error.message,
          verificationEmail: error.code == 'VERIFICATION_EMAIL_DELIVERY_FAILED'
              ? email.trim().toLowerCase()
              : null,
        ),
      );
    } on FormatException {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }

  Future<bool> verifyEmail(String code) async {
    final email = state.verificationEmail;
    if (email == null) return false;
    emit(state.copyWith(isSubmitting: true, clearMessage: true));
    try {
      await _auth.verifyEmail(email: email, code: code);
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Xác minh email thành công. Bạn có thể đăng nhập.',
        ),
      );
      return true;
    } on ApiException catch (error) {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: error.message,
          verificationEmail: email,
        ),
      );
      return false;
    }
  }

  Future<bool> sendVerificationCode(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    emit(state.copyWith(isSubmitting: true, clearMessage: true));
    try {
      await _auth.sendVerificationCode(email: normalizedEmail);
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          verificationEmail: normalizedEmail,
          message: 'Yêu cầu gửi mã đã được tiếp nhận. Hãy kiểm tra email và thư mục Spam.',
        ),
      );
      return true;
    } on ApiException catch (error) {
      emit(
        AuthState(
          status: AuthStatus.signedOut,
          message: error.message,
          verificationEmail: state.verificationEmail,
        ),
      );
      return false;
    }
  }

  void cancelVerification() {
    emit(const AuthState(status: AuthStatus.signedOut));
  }

  Future<void> expireSession() async {
    await _auth.clearSession();
    if (!isClosed) {
      emit(
        const AuthState(
          status: AuthStatus.signedOut,
          message: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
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
