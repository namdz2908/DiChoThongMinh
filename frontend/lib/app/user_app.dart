import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/auth_cubit.dart';
import '../features/auth/auth_page.dart';
import '../features/advanced/advanced_cubit.dart';
import '../features/advanced/advanced_page.dart';
import '../features/advanced/advanced_repository.dart';
import '../features/groups/group_cubit.dart';
import '../features/groups/group_page.dart';
import '../features/groups/group_repository.dart';
import '../features/fridge/fridge.dart';
import '../features/shopping/shopping.dart';
import '../features/meal_plans/meal_plans.dart';
import '../features/recipes/recipes.dart';
import '../features/notifications/notifications.dart';
import '../features/users/user_cubit.dart';
import '../features/users/user_page.dart';
import '../features/users/user_repository.dart';
import '../features/home/home_page.dart';

class UserApp extends StatefulWidget {
  const UserApp({super.key});

  @override
  State<UserApp> createState() => _UserAppState();
}

class _UserAppState extends State<UserApp> {
  bool _adminRouted = false;

  @override
  Widget build(BuildContext context) => BlocListener<AuthCubit, AuthState>(
    listenWhen: (previous, current) =>
        previous.status != current.status ||
        previous.user?.id != current.user?.id,
    listener: (context, state) {
      if (state.status == AuthStatus.signedIn &&
          state.user?.isSystemAdmin == true &&
          !_adminRouted) {
        _adminRouted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.of(
              context,
              rootNavigator: true,
            ).pushReplacementNamed('/admin');
          }
        });
      } else if (state.status == AuthStatus.signedOut) {
        _adminRouted = false;
      }
    },
    child: BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        switch (state.status) {
          case AuthStatus.checking:
            return const SessionLoadingPage();
          case AuthStatus.signedOut:
            return const AuthPage();
          case AuthStatus.signedIn:
            if (state.user?.isSystemAdmin == true) {
              return const SessionLoadingPage(
                message: 'Đang chuyển đến trang quản trị...',
              );
            }
            final user = state.user!;
            return MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (context) =>
                      UserCubit(context.read<UserRepository>())..load(),
                ),
                BlocProvider(
                  create: (context) => NotificationsInboxCubit(
                    context.read<NotificationsRepository>(),
                  )..start(),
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
    ),
  );
}

class UserShell extends StatefulWidget {
  const UserShell({super.key});

  @override
  State<UserShell> createState() => _UserShellState();
}

class _UserShellState extends State<UserShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inbox = context.read<NotificationsInboxCubit>();
    if (state == AppLifecycleState.resumed) {
      inbox.resume();
    } else {
      inbox.pause();
    }
  }

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: 'Trang chủ',
    ),
    NavigationDestination(
      icon: Icon(Icons.kitchen_outlined),
      selectedIcon: Icon(Icons.kitchen),
      label: 'Tủ lạnh',
    ),
    NavigationDestination(
      icon: Icon(Icons.shopping_cart_outlined),
      selectedIcon: Icon(Icons.shopping_cart),
      label: 'Đi chợ',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Cá nhân',
    ),
  ];

  @override
  Widget build(BuildContext context) =>
      BlocListener<NotificationsInboxCubit, NotificationInboxState>(
        listenWhen: (previous, current) =>
            current.newNotification != null &&
            previous.newNotification?.id != current.newNotification?.id,
        listener: (context, state) {
          final notification = state.newNotification;
          if (notification == null) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  notification.title.trim().isEmpty
                      ? notification.body
                      : notification.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                duration: const Duration(seconds: 6),
                action: SnackBarAction(
                  label: 'Xem',
                  onPressed: () => _openNotifications(
                    context,
                    context.read<AuthCubit>().state.user?.id,
                  ),
                ),
              ),
            );
          context.read<NotificationsInboxCubit>().clearNewNotification();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useRail = constraints.maxWidth >= 720;
            final body = _ShellContent(
              index: _index,
              onSelectIndex: (value) => setState(() => _index = value),
            );
            return Scaffold(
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
        ),
      );
}

class _ShellContent extends StatelessWidget {
  const _ShellContent({required this.index, required this.onSelectIndex});

  final int index;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    if (index == 3) return const _MorePage();
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        final userId = authState.user?.id;
        return BlocBuilder<GroupCubit, MembershipState>(
          builder: (context, groupState) {
            if (userId == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (groupState.status == MembershipStatus.initial ||
                groupState.status == MembershipStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (groupState.status == MembershipStatus.failure) {
              return _GroupLoadFailure(
                message: groupState.failure?.message,
                onRetry: () => context.read<GroupCubit>().load(),
              );
            }
            if (groupState.status == MembershipStatus.notMember ||
                groupState.groupId == null) {
              if (index == 0) {
                return HomePage(
                  membership: null,
                  onOpenFridge: () => _openGroupPage(context),
                  onOpenShopping: () => _openGroupPage(context),
                  onOpenMeals: () => _openGroupPage(context),
                  onOpenGroups: () => _openGroupPage(context),
                  onOpenNotifications: () =>
                      _openNotifications(context, userId),
                );
              }
              return _NoGroupFeature(
                onOpenGroups: () => _openGroupPage(context),
              );
            }

            final isLeader = groupState.isLeader;
            final membership = FridgeMembership(
              groupId: groupState.groupId!,
              userId: userId,
              isLeader: isLeader,
            );
            switch (index) {
              case 0:
                return HomePage(
                  membership: membership,
                  onOpenFridge: () => onSelectIndex(1),
                  onOpenShopping: () => onSelectIndex(2),
                  onOpenMeals: () =>
                      _openMealPlans(context, userId, groupState.groupId!),
                  onOpenGroups: () => _openGroupPage(context),
                  onOpenNotifications: () =>
                      _openNotifications(context, userId),
                );
              case 1:
                return FridgePage(membership: membership);
              case 2:
                return ShoppingPage(
                  membership: ShoppingMembership(
                    groupId: groupState.groupId!,
                    userId: userId,
                    isLeader: isLeader,
                    members: groupState.members
                        .map(
                          (member) => ShoppingMember(
                            userId: member.id,
                            displayName: member.fullName,
                          ),
                        )
                        .toList(),
                  ),
                );
              default:
                return const SizedBox.shrink();
            }
          },
        );
      },
    );
  }
}

Future<void> _openNotifications(BuildContext context, String? userId) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => NotificationsPage(userId: userId)),
  );
  if (context.mounted) {
    await context.read<NotificationsInboxCubit>().refresh();
  }
}

void _openMealPlans(BuildContext context, String userId, String groupId) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MealPlansPage(
        access: MealPlanAccess(groupId: groupId, userId: userId),
      ),
    ),
  );
}

class _NoGroupFeature extends StatelessWidget {
  const _NoGroupFeature({required this.onOpenGroups});

  final VoidCallback onOpenGroups;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Bạn cần tham gia hoặc tạo nhóm để sử dụng tính năng.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onOpenGroups, child: const Text('Mở nhóm')),
        ],
      ),
    ),
  );
}

class _GroupLoadFailure extends StatelessWidget {
  const _GroupLoadFailure({required this.message, required this.onRetry});

  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44),
          const SizedBox(height: 12),
          Text(message ?? 'Không tải được thông tin nhóm.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );
}

class _MorePage extends StatelessWidget {
  const _MorePage();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthCubit>().state.user;
    final group = context.watch<GroupCubit>().state;
    final roleLabel = group.status == MembershipStatus.success
        ? (group.isLeader ? 'Trưởng nhóm' : 'Thành viên')
        : 'Chưa tham gia nhóm';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Cá nhân',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: AppColors.forestDeep,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () => context.read<AuthCubit>().logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _ProfileBanner(
            name: user?.fullName.isNotEmpty == true
                ? user!.fullName
                : user?.email ?? 'Tài khoản',
            subtitle:
                group.status == MembershipStatus.success &&
                    group.groupName != null
                ? '${group.groupName} · $roleLabel'
                : roleLabel,
          ),
          const SizedBox(height: 24),
          Text(
            'Tính năng thông minh',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            icon: Icons.savings_outlined,
            title: 'Tối ưu theo ngân sách',
            subtitle: 'Ước tính giỏ hàng phù hợp số tiền bạn có',
            color: AppColors.leaf,
            onTap: () => _openAdvanced(context, tabIndex: 0),
          ),
          _FeatureCard(
            icon: Icons.qr_code_scanner,
            title: 'Quét thực phẩm',
            subtitle: 'Dùng camera quét mã vạch trên bao bì',
            color: AppColors.leaf,
            onTap: () => _openAdvanced(context, tabIndex: 2),
          ),
          _FeatureCard(
            icon: Icons.eco_outlined,
            title: 'Gợi ý bữa ăn theo chế độ',
            subtitle: 'Lọc món theo chế độ ăn và dị ứng',
            color: AppColors.leaf,
            onTap: () => _openAdvanced(context, tabIndex: 1),
          ),
          const SizedBox(height: 24),
          Text('Tiện ích', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _MenuTile(
                  icon: Icons.restaurant_menu_outlined,
                  title: 'Kế hoạch bữa ăn',
                  subtitle: 'Lên lịch và xem gợi ý món ăn',
                  onTap: () {
                    final userId = context.read<AuthCubit>().state.user?.id;
                    final group = context.read<GroupCubit>().state;
                    if (userId != null && group.groupId != null) {
                      _openMealPlans(context, userId, group.groupId!);
                    } else {
                      _openGroupPage(context);
                    }
                  },
                ),
                const Divider(height: 1, indent: 56),
                _MenuTile(
                  icon: Icons.menu_book_outlined,
                  title: 'Công thức',
                  subtitle: 'Khám phá món ăn và công thức gia đình',
                  onTap: () => _openRecipes(context),
                ),
                const Divider(height: 1, indent: 56),
                _MenuTile(
                  icon: Icons.notifications_outlined,
                  title: 'Thông báo',
                  subtitle: 'Cập nhật về nhóm và thực phẩm',
                  onTap: () => _openNotifications(context, user?.id),
                ),
                const Divider(height: 1, indent: 56),
                _MenuTile(
                  icon: Icons.group_outlined,
                  title: 'Nhóm',
                  subtitle: group.groupName ?? 'Quản lý nhóm gia đình',
                  onTap: () => _openGroupPage(context),
                ),
                const Divider(height: 1, indent: 56),
                _MenuTile(
                  icon: Icons.person_outline,
                  title: 'Tài khoản',
                  subtitle: 'Hồ sơ và bảo mật',
                  onTap: () => _openUserPage(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openRecipes(BuildContext context) {
    final user = context.read<AuthCubit>().state.user;
    final group = context.read<GroupCubit>().state;
    final access =
        user != null &&
            group.status == MembershipStatus.success &&
            group.groupId != null
        ? RecipeAccess(groupId: group.groupId!, userId: user.id)
        : null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => RecipesPage(access: access)),
    );
  }
}

class _ProfileBanner extends StatelessWidget {
  const _ProfileBanner({required this.name, required this.subtitle});

  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [AppColors.forest, AppColors.forestDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: colors.onPrimary.withValues(alpha: 0.16),
            child: Icon(Icons.person_outline, color: colors.onPrimary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onPrimary.withValues(alpha: .8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color,
              child: Icon(icon, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.ink,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    ),
  );
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: CircleAvatar(
      backgroundColor: AppColors.leaf,
      foregroundColor: AppColors.forest,
      child: Icon(icon),
    ),
    title: Text(
      title,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 15.5,
        fontWeight: FontWeight.w800,
      ),
    ),
    subtitle: Text(
      subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: AppColors.muted),
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

void _openAdvanced(
  BuildContext context, {
  required int tabIndex,
  String? shoppingListId,
  String? budgetAmount,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => BlocProvider(
        create: (_) => AdvancedCubit(routeContext.read<AdvancedRepository>()),
        child: AdvancedPage(
          initialTabIndex: tabIndex,
          shoppingListId: shoppingListId,
          budgetAmount: budgetAmount,
        ),
      ),
    ),
  );
}

void _openGroupPage(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(
        value: context.read<GroupCubit>(),
        child: const GroupPage(),
      ),
    ),
  );
}

void _openUserPage(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(
        value: context.read<UserCubit>(),
        child: const UserPage(),
      ),
    ),
  );
}
