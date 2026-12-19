import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../auth/auth_cubit.dart';
import 'user_cubit.dart';

class UserPage extends StatelessWidget {
  const UserPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tài khoản')),
    body: BlocConsumer<UserCubit, UserState>(
      listenWhen: (previous, current) =>
          previous.message != current.message ||
          previous.failure != current.failure,
      listener: (context, state) {
        final message = state.failure?.message ?? state.message;
        if (message != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        if (state.status == UserStatus.loading && state.profile == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == UserStatus.failure && state.profile == null) {
          return _Retry(error: state.failure?.message);
        }
        final profile = state.profile;
        if (profile == null) return const SizedBox.shrink();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 34,
                      child: Icon(Icons.person_outline, size: 34),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.fullName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(profile.email),
                    const SizedBox(height: 8),
                    Text(
                      profile.username == null
                          ? 'Chưa có username'
                          : '@${profile.username}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.alternate_email),
              title: const Text('Cập nhật username'),
              subtitle: const Text('Username được dùng để mời vào nhóm'),
              trailing: const Icon(Icons.chevron_right),
              onTap: state.isSubmitting
                  ? null
                  : () => _editUsername(context, profile.username),
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Đổi mật khẩu'),
              trailing: const Icon(Icons.chevron_right),
              onTap: state.isSubmitting ? null : () => _changePassword(context),
            ),
            const Divider(height: 32),
            ListTile(
              textColor: Theme.of(context).colorScheme.error,
              iconColor: Theme.of(context).colorScheme.error,
              leading: const Icon(Icons.person_off_outlined),
              title: const Text('Vô hiệu hóa tài khoản'),
              onTap: state.isSubmitting ? null : () => _deactivate(context),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _editUsername(BuildContext context, String? current) async {
    final controller = TextEditingController(text: current);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cập nhật username'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final username = controller.text.trim();
              if (username.isNotEmpty) Navigator.pop(dialogContext, username);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && context.mounted) {
      await context.read<UserCubit>().updateUsername(value);
    }
  }

  Future<void> _changePassword(BuildContext context) async {
    final oldPassword = TextEditingController();
    final newPassword = TextEditingController();
    final values = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đổi mật khẩu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu hiện tại'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (oldPassword.text.isNotEmpty &&
                  newPassword.text.length >= 8 &&
                  newPassword.text.length <= 72) {
                Navigator.pop(dialogContext, (
                  oldPassword.text,
                  newPassword.text,
                ));
              }
            },
            child: const Text('Đổi mật khẩu'),
          ),
        ],
      ),
    );
    oldPassword.dispose();
    newPassword.dispose();
    if (values != null && context.mounted) {
      await context.read<UserCubit>().changePassword(values.$1, values.$2);
    }
  }

  Future<void> _deactivate(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Vô hiệu hóa tài khoản?'),
        content: const Text(
          'Bạn sẽ bị đăng xuất và không thể tiếp tục sử dụng tài khoản.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final success = await context.read<UserCubit>().deactivate();
      if (success && context.mounted) await context.read<AuthCubit>().logout();
    }
  }
}

class _Retry extends StatelessWidget {
  const _Retry({this.error});
  final String? error;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(error ?? 'Không thể tải hồ sơ.'),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => context.read<UserCubit>().load(),
          child: const Text('Thử lại'),
        ),
      ],
    ),
  );
}
