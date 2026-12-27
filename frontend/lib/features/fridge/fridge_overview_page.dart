import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'fridge_cubit.dart';
import 'fridge_detail_page.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_amount_dialog.dart';
import 'widgets/fridge_widgets.dart';

class FridgeOverviewPage extends StatelessWidget {
  const FridgeOverviewPage({super.key, required this.membership});
  final FridgeMembership membership;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        FridgeOverviewCubit(context.read<FridgeRepository>())..load(),
    child: _OverviewScreen(membership: membership),
  );
}

class _OverviewScreen extends StatelessWidget {
  const _OverviewScreen({required this.membership});
  final FridgeMembership membership;

  InputDecoration _filterDecoration() {
    const underline = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.border, width: 1.2),
    );
    return const InputDecoration(
      labelText: 'Cảnh báo hạn dùng',
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      prefixIcon: Icon(
        Icons.notifications_active_outlined,
        size: 20,
        color: AppColors.forest,
      ),
      prefixIconConstraints: BoxConstraints(minWidth: 36, minHeight: 36),
      labelStyle: TextStyle(
        color: AppColors.muted,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: TextStyle(
        color: AppColors.forest,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      contentPadding: EdgeInsets.fromLTRB(0, 10, 0, 12),
      border: underline,
      enabledBorder: underline,
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.forest, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tổng quan tủ lạnh')),
    body: BlocBuilder<FridgeOverviewCubit, FridgeOverviewState>(
      builder: (context, state) {
        final cubit = context.read<FridgeOverviewCubit>();
        final enabled = state.status == FridgeStatus.success;
        final summaries = state.data?.summary ?? const <FridgeSummary>[];
        final expiring = state.data?.expiring ?? const <FridgeItem>[];
        return FridgeReadView(
          loading: state.status == FridgeStatus.loading,
          failure: state.failure,
          empty: state.status == FridgeStatus.empty,
          onRefresh: () => cubit.load(),
          children: [
            DropdownButtonFormField<int>(
              initialValue: state.query,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.muted,
              ),
              decoration: _filterDecoration(),
              items: const [
                DropdownMenuItem(
                  value: 0,
                  child: Text('Hết hạn hoặc đến hạn hôm nay'),
                ),
                DropdownMenuItem(value: 3, child: Text('Trong 3 ngày')),
                DropdownMenuItem(value: 7, child: Text('Trong 7 ngày')),
                DropdownMenuItem(value: 14, child: Text('Trong 14 ngày')),
              ],
              onChanged: (value) {
                if (value != null) cubit.load(query: value);
              },
            ),
            const SizedBox(height: 24),
            _OverviewSectionHeader(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.forest,
              title: 'Tồn kho theo thực phẩm',
              badgeText: '${summaries.length} món',
              badgeBg: AppColors.leaf,
              badgeFg: AppColors.forest,
              caption:
                  'Các đơn vị khác nhau được giữ riêng, không tự quy đổi ngầm.',
            ),
            const SizedBox(height: 12),
            for (final summary in summaries)
              _SummaryFoodCard(
                summary: summary,
                onConsume: !enabled
                    ? null
                    : () async {
                        await showFridgeAmountDialog(
                          context,
                          action: FridgeAmountAction.consumeByFood,
                          summary: summary,
                        );
                        if (context.mounted) await cubit.load();
                      },
              ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 20),
            _OverviewSectionHeader(
              icon: Icons.hourglass_bottom_rounded,
              iconColor: AppColors.amberInk,
              title: 'Lô hết hạn và sắp hết hạn',
              badgeText: '${expiring.length} lô',
              badgeBg: expiring.isEmpty ? AppColors.leaf : AppColors.amber,
              badgeFg: expiring.isEmpty ? AppColors.forest : AppColors.amberInk,
              caption: 'Bao gồm cả các lô đã quá hạn cần xử lý sớm.',
            ),
            const SizedBox(height: 12),
            if (state.data != null && expiring.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                      color: AppColors.forest,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Không có lô cần cảnh báo trong khoảng đã chọn.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
            for (final item in expiring)
              FridgeItemTile(
                item: item,
                onTap: !enabled
                    ? null
                    : () async {
                        await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FridgeDetailPage(
                              id: item.id,
                              membership: membership,
                            ),
                          ),
                        );
                        if (context.mounted) await cubit.load();
                      },
              ),
          ],
        );
      },
    ),
  );
}

class _OverviewSectionHeader extends StatelessWidget {
  const _OverviewSectionHeader({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.badgeText,
    required this.badgeBg,
    required this.badgeFg,
    required this.caption,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String badgeText;
  final Color badgeBg;
  final Color badgeFg;
  final String caption;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: ShapeDecoration(
              color: badgeBg,
              shape: const StadiumBorder(),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                color: badgeFg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              caption,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _SummaryFoodCard extends StatelessWidget {
  const _SummaryFoodCard({required this.summary, required this.onConsume});

  final FridgeSummary summary;
  final VoidCallback? onConsume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (statusBg, statusFg, statusIcon) = switch (summary.status) {
      FridgeExpiryStatus.EXPIRED => (
        theme.colorScheme.errorContainer,
        theme.colorScheme.error,
        Icons.warning_amber_rounded,
      ),
      FridgeExpiryStatus.EXPIRING => (
        AppColors.amber,
        AppColors.amberInk,
        Icons.schedule_rounded,
      ),
      FridgeExpiryStatus.FRESH => (
        AppColors.leaf,
        AppColors.forest,
        Icons.check_circle_outline_rounded,
      ),
      FridgeExpiryStatus.NO_EXPIRY => (
        AppColors.border.withValues(alpha: 0.7),
        AppColors.muted,
        Icons.event_note_outlined,
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: statusBg,
                  foregroundColor: statusFg,
                  child: const Icon(Icons.eco_outlined, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TỒN KHO HIỆN CÓ',
                        style: TextStyle(
                          color: AppColors.forest,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        summary.food.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.amber,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.scale_outlined,
                                  size: 15,
                                  color: AppColors.amberInk,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${summary.totalQuantity} ${summary.unit.abbreviation}',
                                  style: const TextStyle(
                                    color: AppColors.amberInk,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: const ShapeDecoration(
                              color: AppColors.leaf,
                              shape: StadiumBorder(),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.layers_outlined,
                                  size: 14,
                                  color: AppColors.forest,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${summary.lotCount} lô',
                                  style: const TextStyle(
                                    color: AppColors.forest,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 15, color: statusFg),
                    const SizedBox(width: 6),
                    Text(
                      'Hạn gần nhất: ${summary.nearestExpiryDate ?? 'Không có'}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: ShapeDecoration(
                    color: statusBg,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    expiryLabel(summary.status),
                    style: TextStyle(
                      color: statusFg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.forest,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: onConsume,
                icon: const Icon(Icons.restaurant_outlined, size: 17),
                label: const Text('Tiêu thụ theo món'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
