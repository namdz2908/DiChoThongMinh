import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../fridge/fridge_cubit.dart';
import '../fridge/fridge_models.dart';
import '../fridge/fridge_repository.dart';
import '../notifications/notification_inbox_cubit.dart';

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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.forestDeep, AppColors.forest],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.forestDeep.withValues(alpha: 0.16),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.eco_rounded,
                    color: Color(0xFFD5F2CE),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đi chợ tiện lợi',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: AppColors.forestDeep,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              height: 1.12,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 2,
                            decoration: BoxDecoration(
                              color: AppColors.forest.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Bếp gọn, sống xanh.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: AppColors.forest,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.1,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Thông báo',
                  onPressed: onOpenNotifications,
                  icon:
                      BlocBuilder<
                        NotificationsInboxCubit,
                        NotificationInboxState
                      >(
                        builder: (context, state) => Badge(
                          isLabelVisible: state.unreadCount > 0,
                          smallSize: 9,
                          child: const Icon(Icons.notifications_none_rounded),
                        ),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Material(
              color: Colors.white,
              shape: const StadiumBorder(
                side: BorderSide(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: needsGroup ? onOpenGroups : onOpenMeals,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.leaf,
                        foregroundColor: AppColors.forest,
                        child: Icon(Icons.auto_awesome, size: 15),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hôm nay bạn muốn nấu gì?',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppColors.ink.withValues(alpha: 0.8),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: AppColors.forest,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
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
              _ExpiringSection(
                expiring: expiring,
                showFreshState:
                    expiring.isEmpty &&
                    !loading &&
                    failure == null &&
                    !needsGroup,
                onOpenFridge: onOpenFridge,
              ),
              const SizedBox(height: 24),
              Text(
                'Tiện ích cho bữa ăn',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              _QuickActionCard(
                icon: Icons.restaurant_menu_rounded,
                title: 'Một bữa ngon từ tủ lạnh',
                subtitle: 'Xem kế hoạch và gợi ý bữa ăn cho gia đình.',
                onTap: onOpenMeals,
              ),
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
    final safeContent = SafeArea(top: true, bottom: false, child: content);
    if (onRefresh == null) return safeContent;
    return RefreshIndicator(onRefresh: onRefresh!, child: safeContent);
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
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.forestDeep, AppColors.forest],
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      boxShadow: [
        BoxShadow(
          color: AppColors.forestDeep.withValues(alpha: 0.18),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF9CE694),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'TỦ LẠNH CỦA BẠN',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFD5EBD0),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.kitchen_outlined,
                color: Color(0xFFC9E7C4),
                size: 24,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          loading
              ? 'Đang cập nhật...'
              : foodGroups > 0
              ? 'Giữ trọn vị tươi.'
              : 'Bắt đầu căn bếp xanh.',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        if (loading)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Đang tải tủ lạnh...',
              style: TextStyle(
                color: Color(0xFFD7ECD3),
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: _HeroStatTile(
                  value: '$foodGroups',
                  label: 'nhóm thực phẩm',
                  icon: Icons.inventory_2_outlined,
                  backgroundColor: Colors.white.withValues(alpha: 0.11),
                  borderColor: Colors.white.withValues(alpha: 0.15),
                  valueColor: Colors.white,
                  labelColor: const Color(0xFFD7ECD3),
                  iconColor: const Color(0xFFBFE3B9),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStatTile(
                  value: '$expiringCount',
                  label: 'món nên dùng sớm',
                  icon: expiringCount > 0
                      ? Icons.schedule_rounded
                      : Icons.check_circle_outline_rounded,
                  backgroundColor: expiringCount > 0
                      ? const Color(0xFFFFC857).withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.08),
                  borderColor: expiringCount > 0
                      ? const Color(0xFFFFD68A).withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.12),
                  valueColor: expiringCount > 0
                      ? const Color(0xFFFFE09E)
                      : const Color(0xFFC9E7C4),
                  labelColor: expiringCount > 0
                      ? const Color(0xFFFFF1D0)
                      : Colors.white70,
                  iconColor: expiringCount > 0
                      ? const Color(0xFFFFD68A)
                      : const Color(0xFFA8DCA0),
                ),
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
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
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

class _HeroStatTile extends StatelessWidget {
  const _HeroStatTile({
    required this.value,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.valueColor,
    required this.labelColor,
    required this.iconColor,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color valueColor;
  final Color labelColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            const Spacer(),
            Icon(icon, size: 17, color: iconColor),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _ExpiringSection extends StatelessWidget {
  const _ExpiringSection({
    required this.expiring,
    required this.showFreshState,
    required this.onOpenFridge,
  });

  final List<FridgeItem> expiring;
  final bool showFreshState;
  final VoidCallback onOpenFridge;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.amber,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.hourglass_bottom_rounded,
                size: 16,
                color: AppColors.amberInk,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Dùng sớm, đừng lãng phí',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onOpenFridge,
              child: const Text('Xem tất cả'),
            ),
          ],
        ),
        if (showFreshState) ...[
          const SizedBox(height: 12),
          _FreshKitchenCard(onOpenFridge: onOpenFridge),
        ] else if (expiring.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < expiring.take(3).length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _ExpiringFoodCard(item: expiring[i], onTap: onOpenFridge),
          ],
        ],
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
  Widget build(BuildContext context) => Material(
    color: AppColors.canvas,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.leaf,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.eco_outlined, color: AppColors.forest),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.food.name,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.quantity} ${item.unit.abbreviation} · ${item.storageLocation ?? 'Chưa đặt vị trí'}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amber,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.expiryDate == null
                          ? expiryLabel(item.expiryStatus)
                          : 'HSD ${item.expiryDate} · ${expiryLabel(item.expiryStatus)}',
                      style: const TextStyle(
                        color: AppColors.amberInk,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

class _FreshKitchenCard extends StatelessWidget {
  const _FreshKitchenCard({required this.onOpenFridge});

  final VoidCallback onOpenFridge;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.leaf,
    borderRadius: BorderRadius.circular(14),
    child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: const Icon(Icons.eco_outlined, color: AppColors.forest),
      title: const Text(
        'Tủ lạnh đang rất tươi',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: const Text('Hiện chưa có thực phẩm nào sắp hết hạn.'),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: AppColors.leaf,
        foregroundColor: AppColors.forest,
        child: Icon(icon),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: AppColors.muted)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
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
