import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'fridge_cubit.dart';
import 'fridge_history_page.dart';
import 'fridge_item_form_page.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_amount_dialog.dart';
import 'widgets/fridge_widgets.dart';

class FridgeDetailPage extends StatelessWidget {
  const FridgeDetailPage({
    super.key,
    required this.id,
    required this.membership,
  });
  final String id;
  final FridgeMembership membership;
  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) =>
            FridgeDetailCubit(context.read<FridgeRepository>(), id)..load(),
      ),
      BlocProvider(
        create: (_) => FridgeActionsCubit(context.read<FridgeRepository>()),
      ),
    ],
    child: _DetailScreen(membership: membership),
  );
}

class _DetailScreen extends StatelessWidget {
  const _DetailScreen({required this.membership});
  final FridgeMembership membership;
  Future<void> _edit(BuildContext context, FridgeItem item) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => FridgeItemFormPage(membership: membership, item: item),
      ),
    );
    // A failed/conflicting save can mean another member changed the stock.
    // Refresh on return even when the user closes the form without saving.
    if (context.mounted) {
      await context.read<FridgeDetailCubit>().load();
    }
  }

  Future<void> _amount(
    BuildContext context,
    FridgeItem item,
    FridgeAmountAction action,
  ) async {
    final saved = await showFridgeAmountDialog(
      context,
      item: item,
      action: action,
    );
    if (context.mounted) await context.read<FridgeDetailCubit>().load();
    if (context.mounted && saved) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã cập nhật tồn kho.')));
    }
  }

  Future<void> _remove(BuildContext context, FridgeItem item) async {
    final confirmed = await confirmFridgeAction(
      context,
      title: 'Xóa lô thực phẩm?',
      message:
          'Xóa lô ${item.food.name} được nhập sai. Lịch sử đã ghi vẫn được giữ.',
      confirmLabel: 'Xác nhận xóa',
    );
    if (!context.mounted || !confirmed) return;
    final saved = await context.read<FridgeActionsCubit>().remove(item.id);
    if (context.mounted && saved) Navigator.pop(context, true);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FridgeActionsCubit, FridgeActionState>(
    builder: (context, action) => PopScope(
      canPop: !action.isSubmitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Chi tiết thực phẩm')),
        body: BlocBuilder<FridgeDetailCubit, FridgeDetailState>(
          builder: (context, state) {
            final item = state.data?.item;
            final enabled =
                state.status == FridgeStatus.success && !action.isSubmitting;
            return FridgeReadView(
              loading: state.status == FridgeStatus.loading,
              failure: state.failure,
              empty: item == null,
              onRefresh: () => context.read<FridgeDetailCubit>().load(),
              children: [
                if (item != null) ...[
                  Card(
                    color: AppColors.leaf,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD7E9D1),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.eco_outlined,
                              color: AppColors.forest,
                              size: 34,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      item.food.category.name,
                                      style: const TextStyle(
                                        color: AppColors.forest,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.food.name,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (item.expiryStatus == FridgeExpiryStatus.EXPIRING ||
                      item.expiryStatus == FridgeExpiryStatus.EXPIRED)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.amber,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            color: AppColors.amberInk,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.expiryStatus ==
                                          FridgeExpiryStatus.EXPIRED
                                      ? expiryLabel(item.expiryStatus)
                                      : item.daysUntilExpiry == null
                                      ? expiryLabel(item.expiryStatus)
                                      : item.daysUntilExpiry == 0
                                      ? 'Hạn dùng hôm nay'
                                      : 'Còn ${item.daysUntilExpiry} ngày sử dụng',
                                  style: const TextStyle(
                                    color: AppColors.amberInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  item.expiryDate == null
                                      ? 'Ưu tiên kiểm tra thực phẩm này.'
                                      : 'Hạn dùng: ${item.expiryDate}',
                                  style: const TextStyle(
                                    color: AppColors.amberInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Thông tin bảo quản',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            '${item.quantity} ${item.unit.name} (${item.unit.abbreviation})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Số lượng'),
                          trailing: const Icon(
                            Icons.straighten_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(
                            item.storageLocation ?? 'Chưa đặt vị trí',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text('Vị trí bảo quản'),
                          trailing: const Icon(
                            Icons.place_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(
                            item.expiryDate ?? 'Không có hạn dùng',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text('Hạn dùng'),
                          trailing: const Icon(
                            Icons.calendar_today_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.note != null) ...[
                    const SizedBox(height: 4),
                    _DetailNoteCard(note: item.note!),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 15,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Được thêm vào tủ lạnh lúc ${fridgeDisplayTime(item.addedAt)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                  if (action.failure != null) ...[
                    const SizedBox(height: 10),
                    FridgeErrorPanel(failure: action.failure!),
                  ],
                  const SizedBox(height: 20),
                  _DetailActionSection(
                    canEdit: enabled,
                    canStockAction: enabled && item.hasStock,
                    canDelete: membership.canDelete(item),
                    deleteEnabled: enabled,
                    deleting: action.isSubmitting,
                    onEdit: () => _edit(context, item),
                    onConsume: () =>
                        _amount(context, item, FridgeAmountAction.consume),
                    onDiscard: () =>
                        _amount(context, item, FridgeAmountAction.discard),
                    onDelete: () => _remove(context, item),
                  ),
                  const SizedBox(height: 24),
                  const Divider(height: 1),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        size: 20,
                        color: AppColors.forest,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Lịch sử gần nhất',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: ShapeDecoration(
                          color: state.data!.recentEvents.isEmpty
                              ? AppColors.border.withValues(alpha: 0.7)
                              : AppColors.leaf,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          '${state.data!.recentEvents.length} lượt',
                          style: TextStyle(
                            color: state.data!.recentEvents.isEmpty
                                ? AppColors.muted
                                : AppColors.forest,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (state.data!.recentEvents.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.leaf,
                            foregroundColor: AppColors.forest,
                            child: Icon(Icons.history_rounded, size: 20),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Chưa có lịch sử cho lô này.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: [
                        for (var i = 0; i < state.data!.recentEvents.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 56),
                          InventoryEventTile(
                            event: state.data!.recentEvents[i],
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.forest,
                      side: const BorderSide(color: AppColors.border),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FridgeHistoryPage(
                          membership: membership,
                          itemId: item.id,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Xem toàn bộ lịch sử lô'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _DetailNoteCard extends StatelessWidget {
  const _DetailNoteCard({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.sticky_note_2_outlined,
          size: 18,
          color: AppColors.amberInk,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ghi chú',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                note,
                style: const TextStyle(color: AppColors.ink, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DetailActionSection extends StatelessWidget {
  const _DetailActionSection({
    required this.canEdit,
    required this.canStockAction,
    required this.canDelete,
    required this.deleteEnabled,
    required this.deleting,
    required this.onEdit,
    required this.onConsume,
    required this.onDiscard,
    required this.onDelete,
  });

  final bool canEdit;
  final bool canStockAction;
  final bool canDelete;
  final bool deleteEnabled;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback onConsume;
  final VoidCallback onDiscard;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            shape: shape,
            padding: padding,
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: canStockAction ? onConsume : null,
          icon: const Icon(Icons.restaurant_outlined, size: 19),
          label: const Text('Tiêu thụ'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.forest,
                  side: const BorderSide(color: AppColors.border),
                  shape: shape,
                  padding: padding,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: canEdit ? onEdit : null,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text(
                  'Sửa',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.amber.withValues(alpha: 0.45),
                  foregroundColor: AppColors.amberInk,
                  side: BorderSide(
                    color: AppColors.amberInk.withValues(alpha: 0.3),
                  ),
                  shape: shape,
                  padding: padding,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: canStockAction ? onDiscard : null,
                icon: const Icon(
                  Icons.remove_circle_outline_rounded,
                  size: 18,
                ),
                label: const Text(
                  'Bỏ thực phẩm',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (canDelete) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: error,
              backgroundColor: error.withValues(alpha: 0.05),
              side: BorderSide(color: error.withValues(alpha: 0.35)),
              shape: shape,
              padding: padding,
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onPressed: deleteEnabled ? onDelete : null,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: Text(deleting ? 'Đang xóa...' : 'Xóa lô'),
          ),
        ],
      ],
    );
  }
}
