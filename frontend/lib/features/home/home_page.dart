import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../fridge/fridge_cubit.dart';
import '../fridge/fridge_models.dart';
import '../fridge/fridge_repository.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.membership,
    required this.onOpenFridge,
    required this.onOpenShopping,
    required this.onOpenMeals,
    required this.onOpenGroups,
    required this.onOpenNotifications,
  });

  final FridgeMembership? membership;
  final VoidCallback onOpenFridge;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenMeals;
  final VoidCallback onOpenGroups;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    final member = membership;
    if (member == null) {
      return _HomeContent(
        needsGroup: true,
        onOpenFridge: onOpenFridge,
        onOpenShopping: onOpenShopping,
        onOpenMeals: onOpenMeals,
        onOpenGroups: onOpenGroups,
        onOpenNotifications: onOpenNotifications,
      );
    }
    return BlocProvider(
      key: ValueKey('${member.groupId}:${member.userId}'),
      create: (_) =>
          FridgeOverviewCubit(context.read<FridgeRepository>())..load(),
      child: _HomeDashboard(
        onOpenFridge: onOpenFridge,
        onOpenShopping: onOpenShopping,
        onOpenMeals: onOpenMeals,
        onOpenGroups: onOpenGroups,
        onOpenNotifications: onOpenNotifications,
      ),
    );
  }
}

class _HomeDashboard extends StatelessWidget {
  const _HomeDashboard({
    required this.onOpenFridge,
    required this.onOpenShopping,
    required this.onOpenMeals,
    required this.onOpenGroups,
    required this.onOpenNotifications,
  });

  final VoidCallback onOpenFridge;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenMeals;
  final VoidCallback onOpenGroups;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FridgeOverviewCubit, FridgeOverviewState>(
        builder: (context, state) => _HomeContent(
          overview: state.data,
          failure: state.failure,
          loading: state.status == FridgeStatus.loading,
          onRefresh: () => context.read<FridgeOverviewCubit>().load(),
          onOpenFridge: onOpenFridge,
          onOpenShopping: onOpenShopping,
          onOpenMeals: onOpenMeals,
          onOpenGroups: onOpenGroups,
          onOpenNotifications: onOpenNotifications,
        ),
      );
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    this.overview,
    this.failure,
    this.loading = false,
    this.needsGroup = false,
    this.onRefresh,
    required this.onOpenFridge,
    required this.onOpenShopping,
    required this.onOpenMeals,
    required this.onOpenGroups,
    required this.onOpenNotifications,
  });

  final FridgeOverview? overview;
  final FridgeFailure? failure;
  final bool loading;
  final bool needsGroup;
  final Future<void> Function()? onRefresh;
  final VoidCallback onOpenFridge;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenMeals;
  final VoidCallback onOpenGroups;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    final expiring = overview?.expiring ?? const <FridgeItem>[];
    final summary = overview?.summary ?? const <FridgeSummary>[];
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ĐI CHỢ TIỆN LỢI',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.forest,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Bếp gọn, sống xanh.',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Hôm nay bạn muốn nấu gì?',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Thông báo',
                  onPressed: onOpenNotifications,
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _FridgeHero(
              foodGroups: summary.length,
              expiringCount: expiring.length,
              loading: loading,
              onOpenFridge: onOpenFridge,
            ),
            if (failure != null) ...[
              const SizedBox(height: 12),
              _HomeFailure(failure: failure!, onRetry: onRefresh),
            ],
            if (expiring.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ExpiryHighlight(item: expiring.first, onTap: onOpenFridge),
            ],
            if (needsGroup) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bắt đầu cùng gia đình',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Tạo hoặc tham gia nhóm để đồng bộ tủ lạnh, bữa ăn và danh sách mua sắm.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: onOpenGroups,
                        icon: const Icon(Icons.group_add_outlined),
                        label: const Text('Mở nhóm gia đình'),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Dùng sớm, đừng lãng phí',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenFridge,
                    child: const Text('Xem tất cả'),
                  ),
                ],
              ),
              if (expiring.isEmpty &&
                  !loading &&
                  failure == null &&
                  !needsGroup)
                _FreshKitchenCard(onOpenFridge: onOpenFridge),
              for (final item in expiring.take(3))
                _ExpiringFoodCard(item: item, onTap: onOpenFridge),
              const SizedBox(height: 4),
              _QuickActionCard(
                icon: Icons.restaurant_menu_rounded,
                title: 'Một bữa ngon từ tủ lạnh',
                subtitle: 'Xem kế hoạch và gợi ý bữa ăn cho gia đình.',
                onTap: onOpenMeals,
              ),
              const SizedBox(height: 8),
              _QuickActionCard(
                icon: Icons.shopping_bag_outlined,
                title: 'Đi chợ cùng nhau',
                subtitle: 'Mở danh sách mua sắm của gia đình.',
                onTap: onOpenShopping,
              ),
            ],
          ],
        ),
      ),
    );
    if (onRefresh == null) return content;
    return RefreshIndicator(onRefresh: onRefresh!, child: content);
  }
}

class _FridgeHero extends StatelessWidget {
  const _FridgeHero({
    required this.foodGroups,
    required this.expiringCount,
    required this.loading,
    required this.onOpenFridge,
  });

  final int foodGroups;
  final int expiringCount;
  final bool loading;
  final VoidCallback onOpenFridge;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.forestDeep,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TỦ LẠNH CỦA BẠN',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white70,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loading
                        ? 'Đang cập nhật...'
                        : foodGroups > 0
                        ? 'Giữ trọn vị tươi.'
                        : 'Bắt đầu căn bếp xanh.',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    loading ? 'Đang tải tủ lạnh' : '$foodGroups nhóm thực phẩm',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '$expiringCount món nên dùng sớm',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.kitchen_outlined,
              color: Color(0xFFC9E7C4),
              size: 42,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.forestDeep,
            ),
            onPressed: onOpenFridge,
            icon: const Icon(Icons.kitchen_outlined),
            label: const Text('Xem tủ lạnh'),
          ),
        ),
      ],
    ),
  );
}

class _ExpiryHighlight extends StatelessWidget {
  const _ExpiryHighlight({required this.item, required this.onTap});

  final FridgeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.amber,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            const Icon(Icons.schedule_rounded, color: AppColors.amberInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.food.name} · ${expiryLabel(item.expiryStatus)}',
                    style: const TextStyle(
                      color: AppColors.amberInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    item.expiryDate == null
                        ? 'Ưu tiên dùng để giữ thực phẩm luôn tươi.'
                        : 'Hạn dùng: ${item.expiryDate}',
                    style: const TextStyle(color: AppColors.amberInk),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.amberInk),
          ],
        ),
      ),
    ),
  );
}

class _ExpiringFoodCard extends StatelessWidget {
  const _ExpiringFoodCard({required this.item, required this.onTap});

  final FridgeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.leaf,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.eco_outlined, color: AppColors.forest),
      ),
      title: Text(
        item.food.name,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${item.quantity} ${item.unit.abbreviation} · ${item.storageLocation ?? 'Chưa đặt vị trí'}\n${item.expiryDate == null ? expiryLabel(item.expiryStatus) : 'HSD ${item.expiryDate} · ${expiryLabel(item.expiryStatus)}'}',
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class _FreshKitchenCard extends StatelessWidget {
  const _FreshKitchenCard({required this.onOpenFridge});

  final VoidCallback onOpenFridge;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.leaf,
    child: ListTile(
      leading: const Icon(Icons.eco_outlined, color: AppColors.forest),
      title: const Text(
        'Một bữa ngon từ tủ lạnh',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: const Text('Kiểm tra đồ sẵn có trước khi đi chợ.'),
      trailing: const Icon(Icons.chevron_right),
      onTap: onOpenFridge,
    ),
  );
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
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
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.leaf,
        foregroundColor: AppColors.forest,
        child: Icon(icon),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class _HomeFailure extends StatelessWidget {
  const _HomeFailure({required this.failure, this.onRetry});

  final FridgeFailure failure;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: ListTile(
      leading: Icon(
        Icons.cloud_off_outlined,
        color: Theme.of(context).colorScheme.error,
      ),
      title: Text(failure.message),
      trailing: onRetry == null
          ? null
          : IconButton(
              tooltip: 'Tải lại',
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
            ),
    ),
  );
}
