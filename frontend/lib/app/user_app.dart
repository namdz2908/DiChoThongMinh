import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/auth/auth_cubit.dart';
import '../features/auth/auth_page.dart';
import '../features/groups/group_cubit.dart';
import '../features/groups/group_page.dart';
import '../features/groups/group_repository.dart';
import '../features/users/user_cubit.dart';
import '../features/users/user_page.dart';
import '../features/users/user_repository.dart';

class UserApp extends StatelessWidget {
  const UserApp({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<AuthCubit, AuthState>(
    builder: (context, state) {
      switch (state.status) {
        case AuthStatus.checking:
          return const SessionLoadingPage();
        case AuthStatus.signedOut:
          return const AuthPage();
        case AuthStatus.signedIn:
          final user = state.user!;
          return MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (context) =>
                    UserCubit(context.read<UserRepository>())..load(),
              ),
              BlocProvider(
                create: (context) => GroupCubit(
                  context.read<GroupRepository>(),
                  currentUserId: user.id,
                )..load(),
              ),
            ],
            child: const UserShell(),
          );
      }
    },
  );
}

class UserShell extends StatefulWidget {
  const UserShell({super.key});

  @override
  State<UserShell> createState() => _UserShellState();
}

class _UserShellState extends State<UserShell> {
  int _index = 0;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.dashboard_outlined),
      selectedIcon: Icon(Icons.dashboard),
      label: 'Tổng quan',
    ),
    NavigationDestination(
      icon: Icon(Icons.kitchen_outlined),
      selectedIcon: Icon(Icons.kitchen),
      label: 'Tủ lạnh',
    ),
    NavigationDestination(
      icon: Icon(Icons.shopping_cart_outlined),
      selectedIcon: Icon(Icons.shopping_cart),
      label: 'Mua sắm',
    ),
    NavigationDestination(
      icon: Icon(Icons.restaurant_menu_outlined),
      selectedIcon: Icon(Icons.restaurant_menu),
      label: 'Bữa ăn',
    ),
    NavigationDestination(
      icon: Icon(Icons.grid_view_outlined),
      selectedIcon: Icon(Icons.grid_view),
      label: 'Thêm',
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final useRail = constraints.maxWidth >= 720;
      final body = _ShellContent(index: _index);
      return Scaffold(
        appBar: AppBar(
          title: const Text('Đi Chợ Thông Minh'),
          actions: [
            IconButton(
              tooltip: 'Đăng xuất',
              onPressed: () => context.read<AuthCubit>().logout(),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: useRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: (value) =>
                        setState(() => _index = value),
                    labelType: NavigationRailLabelType.all,
                    destinations: _destinations
                        .map(
                          (item) => NavigationRailDestination(
                            icon: item.icon,
                            selectedIcon: item.selectedIcon,
                            label: Text(item.label),
                          ),
                        )
                        .toList(),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: body),
                ],
              )
            : body,
        bottomNavigationBar: useRail
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                destinations: _destinations,
              ),
      );
    },
  );
}

class _ShellContent extends StatelessWidget {
  const _ShellContent({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    const titles = ['Tổng quan', 'Tủ lạnh', 'Mua sắm', 'Bữa ăn', 'Thêm'];
    if (index == 4) return const _MorePage();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              titles[index],
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text('Tính năng đang được tích hợp.'),
          ],
        ),
      ),
    );
  }
}

class _MorePage extends StatelessWidget {
  const _MorePage();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const ListTile(
        leading: Icon(Icons.menu_book_outlined),
        title: Text('Công thức'),
      ),
      const ListTile(
        leading: Icon(Icons.notifications_outlined),
        title: Text('Thông báo'),
      ),
      ListTile(
        leading: const Icon(Icons.group_outlined),
        title: const Text('Nhóm'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const GroupPage())),
      ),
      ListTile(
        leading: const Icon(Icons.person_outline),
        title: const Text('Tài khoản'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const UserPage())),
      ),
    ],
  );
}
