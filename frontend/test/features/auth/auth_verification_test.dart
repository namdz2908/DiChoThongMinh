import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/auth/auth_cubit.dart';
import 'package:di_cho_thong_minh/features/auth/auth_page.dart';
import 'package:di_cho_thong_minh/features/auth/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'opens verification after registration email delivery failure',
    () async {
      final repository = _AuthRepository()
        ..registrationError = const ApiException(
          'Không gửi được email xác minh.',
          statusCode: 503,
          code: 'VERIFICATION_EMAIL_DELIVERY_FAILED',
        );
      final cubit = AuthCubit(repository);

      await cubit.register(
        email: ' Person@Example.com ',
        password: 'correct-password',
        name: 'Test User',
      );

      expect(cubit.state.verificationEmail, 'person@example.com');
      expect(cubit.state.message, 'Không gửi được email xác minh.');
      await cubit.close();
    },
  );

  test('resend requests a code and opens the code-entry state', () async {
    final repository = _AuthRepository();
    final cubit = AuthCubit(repository);

    final sent = await cubit.sendVerificationCode(' Person@Example.com ');

    expect(sent, isTrue);
    expect(repository.requestedEmails, ['person@example.com']);
    expect(cubit.state.verificationEmail, 'person@example.com');
    expect(
      cubit.state.message,
      'Yêu cầu gửi mã đã được tiếp nhận. Hãy kiểm tra email và thư mục Spam.',
    );
    await cubit.close();
  });

  testWidgets('shows an activation entry point from the login screen', (
    tester,
  ) async {
    final cubit = AuthCubit(_AuthRepository());
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const AuthPage()),
      ),
    );

    await tester.tap(find.text('Chưa nhận được mã kích hoạt?'));
    await tester.pumpAndSettle();

    expect(find.text('Kích hoạt tài khoản'), findsOneWidget);
    expect(find.text('Gửi mã kích hoạt'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}

class _AuthRepository extends AuthRepository {
  _AuthRepository()
    : super(
        ApiClient(tokenStorage: const TokenStorage()),
        const TokenStorage(),
      );

  ApiException? registrationError;
  final requestedEmails = <String>[];

  @override
  Future<void> register({
    required String email,
    required String password,
    required String name,
  }) async {
    if (registrationError case final error?) throw error;
  }

  @override
  Future<void> sendVerificationCode({required String email}) async {
    requestedEmails.add(email);
  }
}
