import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_cubit.dart';

class SessionLoadingPage extends StatelessWidget {
  const SessionLoadingPage({
    super.key,
    this.message = 'Đang kiểm tra phiên đăng nhập...',
  });

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(message),
        ],
      ),
    ),
  );
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.adminContext = false});

  final bool adminContext;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _code = TextEditingController();
  bool _registering = false;
  bool _requestingVerification = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthState state) async {
    if (!_formKey.currentState!.validate()) return;
    if (state.verificationEmail != null) {
      final verified = await context.read<AuthCubit>().verifyEmail(_code.text);
      if (verified && mounted) {
        _code.clear();
        setState(() {
          _registering = false;
          _requestingVerification = false;
        });
      }
      return;
    }
    if (_requestingVerification) {
      await context.read<AuthCubit>().sendVerificationCode(_email.text);
      return;
    }
    if (_registering) {
      await context.read<AuthCubit>().register(
        email: _email.text,
        password: _password.text,
        name: _name.text,
      );
      return;
    }
    await context.read<AuthCubit>().login(_email.text, _password.text);
  }

  Widget _emailField() => TextFormField(
    controller: _email,
    keyboardType: TextInputType.emailAddress,
    textInputAction: TextInputAction.next,
    autofillHints: const [AutofillHints.username],
    decoration: const InputDecoration(
      labelText: 'Email',
      prefixIcon: Icon(Icons.email_outlined),
    ),
    validator: (value) {
      final email = value?.trim() ?? '';
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        return 'Vui lòng nhập email hợp lệ';
      }
      return null;
    },
  );

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthCubit, AuthState>(
    builder: (context, state) {
      final verifying = state.verificationEmail != null;
      final requestingVerification = _requestingVerification && !verifying;
      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.shopping_basket_outlined,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          verifying
                              ? 'Xác minh email'
                              : requestingVerification
                              ? 'Kích hoạt tài khoản'
                              : _registering
                              ? 'Tạo tài khoản'
                              : 'Chào mừng trở lại',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          verifying
                              ? 'Nhập mã trong email gửi tới ${state.verificationEmail}, hoặc chọn gửi lại nếu chưa nhận được.'
                              : requestingVerification
                              ? 'Nhập email đã đăng ký để nhận mã kích hoạt.'
                              : widget.adminContext
                              ? 'Đăng nhập để truy cập trang quản trị'
                              : 'Đi chợ thông minh cùng gia đình',
                          textAlign: TextAlign.center,
                        ),
                        if (state.message != null) ...[
                          const SizedBox(height: 16),
                          _MessageBanner(message: state.message!),
                        ],
                        const SizedBox(height: 22),
                        if (verifying)
                          TextFormField(
                            controller: _code,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: const InputDecoration(
                              labelText: 'Mã xác minh',
                              prefixIcon: Icon(Icons.verified_outlined),
                              counterText: '',
                            ),
                            validator: (value) =>
                                RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                                ? null
                                : 'Mã xác minh phải gồm 6 chữ số',
                          )
                        else if (requestingVerification)
                          _emailField()
                        else ...[
                          if (_registering) ...[
                            TextFormField(
                              controller: _name,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Họ và tên',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) {
                                final name = value?.trim() ?? '';
                                if (name.length < 4 || name.length > 29) {
                                  return 'Họ tên phải từ 4 đến 29 ký tự';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          _emailField(),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(state),
                            decoration: InputDecoration(
                              labelText: 'Mật khẩu',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) {
                              final password = value ?? '';
                              if (password.isEmpty) {
                                return 'Vui lòng nhập mật khẩu';
                              }
                              if (_registering &&
                                  (password.length < 8 ||
                                      password.length > 72)) {
                                return 'Mật khẩu phải từ 8 đến 72 ký tự';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: state.isSubmitting
                              ? null
                              : () => _submit(state),
                          child: state.isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  verifying
                                      ? 'Xác minh'
                                      : requestingVerification
                                      ? 'Gửi mã kích hoạt'
                                      : _registering
                                      ? 'Đăng ký'
                                      : 'Đăng nhập',
                                ),
                        ),
                        if (verifying) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: state.isSubmitting
                                ? null
                                : () async {
                                    final sent = await context
                                        .read<AuthCubit>()
                                        .sendVerificationCode(
                                          state.verificationEmail!,
                                        );
                                    if (sent && mounted) _code.clear();
                                  },
                            child: const Text('Gửi lại mã xác minh'),
                          ),
                        ],
                        if (!widget.adminContext &&
                            !verifying &&
                            !_registering &&
                            !requestingVerification)
                          TextButton(
                            onPressed: () =>
                                setState(() => _requestingVerification = true),
                            child: const Text('Chưa nhận được mã kích hoạt?'),
                          ),
                        if (!widget.adminContext || verifying) ...[
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: state.isSubmitting
                                ? null
                                : () {
                                    if (verifying || requestingVerification) {
                                      context
                                          .read<AuthCubit>()
                                          .cancelVerification();
                                      setState(() {
                                        _registering = false;
                                        _requestingVerification = false;
                                      });
                                    } else {
                                      setState(
                                        () => _registering = !_registering,
                                      );
                                    }
                                  },
                            child: Text(
                              verifying
                                  ? 'Quay lại đăng nhập'
                                  : requestingVerification
                                  ? 'Quay lại đăng nhập'
                                  : _registering
                                  ? 'Đã có tài khoản? Đăng nhập'
                                  : 'Chưa có tài khoản? Đăng ký',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(message),
  );
}
