import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/admin/admin_access_cubit.dart';
import '../features/admin/admin_cubit.dart';
import '../features/admin/admin_repository.dart';
import '../features/advanced/advanced_cubit.dart';
import '../features/advanced/advanced_repository.dart';
import '../features/auth/auth_cubit.dart';
import '../features/auth/auth_page.dart';
import 'admin_shell.dart';

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthCubit, AuthState>(
    builder: (context, state) {
      switch (state.status) {
        case AuthStatus.checking:
          return const SessionLoadingPage();
        case AuthStatus.signedOut:
          return const AuthPage(adminContext: true);
        case AuthStatus.signedIn:
          return BlocProvider(
            create: (context) =>
                AdminAccessCubit(context.read<AdminRepository>())..verify(),
            child: const _AdminAccessGate(),
          );
      }
    },
  );
}

class _AdminAccessGate extends StatelessWidget {
  const _AdminAccessGate();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AdminAccessCubit, AdminAccessState>(
        builder: (context, state) {
          switch (state.status) {
            case AdminAccessStatus.checking:
              return const SessionLoadingPage(
                message: 'Đang kiểm tra quyền quản trị...',
              );
            case AdminAccessStatus.allowed:
              return MultiBlocProvider(
                providers: [
                  BlocProvider(
                    create: (context) =>
                        AdminCubit(context.read<AdminRepository>())
                          ..load(AdminSection.overview),
                  ),
                  BlocProvider(
                    create: (context) =>
                        AdvancedCubit(context.read<AdvancedRepository>()),
                  ),
                ],
                child: AdminShell(admin: context.read<AuthCubit>().state.user),
              );
            case AdminAccessStatus.denied:
            case AdminAccessStatus.failure:
              return _AccessMessagePage(state: state);
          }
        },
      );
}

class _AccessMessagePage extends StatelessWidget {
  const _AccessMessagePage({required this.state});

  final AdminAccessState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                state.status == AdminAccessStatus.denied
                    ? Icons.admin_panel_settings_outlined
                    : Icons.cloud_off_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                state.message ?? 'Không thể kiểm tra quyền quản trị.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (state.status == AdminAccessStatus.failure)
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.read<AdminAccessCubit>().verify(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(context)
                            .pushNamedAndRemoveUntil('/', (route) => false),
                    child: const Text('Về ứng dụng'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
