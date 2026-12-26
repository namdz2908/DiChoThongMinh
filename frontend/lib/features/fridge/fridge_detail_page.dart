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
                          PopupMenuButton<String>(
                            tooltip: 'Tùy chọn lô thực phẩm',
                            enabled: enabled,
                            onSelected: (action) {
                              if (action == 'delete') _remove(context, item);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Xóa lô thực phẩm'),
                              ),
                            ],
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
                  Text(
                    'Thông tin bảo quản',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            '${item.quantity} ${item.unit.name} (${item.unit.abbreviation})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Số lượng'),
                          trailing: const Icon(Icons.straighten_outlined),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(
                            item.storageLocation ?? 'Chưa đặt vị trí',
                          ),
                          subtitle: const Text('Vị trí bảo quản'),
                          trailing: const Icon(Icons.expand_more),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(item.expiryDate ?? 'Không có hạn dùng'),
                          subtitle: Text(
                            'Hạn dùng · ${expiryLabel(item.expiryStatus)}',
                          ),
                          trailing: const Icon(Icons.expand_more),
                        ),
                      ],
                    ),
                  ),
                  if (item.note != null) Text('Ghi chú: ${item.note}'),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Được thêm vào tủ lạnh lúc ${fridgeDisplayTime(item.addedAt)}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                  ),
                  if (action.failure != null)
                    FridgeErrorPanel(failure: action.failure!),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: enabled ? () => _edit(context, item) : null,
                        icon: const Icon(Icons.edit),
                        label: const Text('Sửa'),
                      ),
                      FilledButton(
                        onPressed: enabled && item.hasStock
                            ? () => _amount(
                                context,
                                item,
                                FridgeAmountAction.consume,
                              )
                            : null,
                        child: const Text('Tiêu thụ'),
                      ),
                      OutlinedButton(
                        onPressed: enabled && item.hasStock
                            ? () => _amount(
                                context,
                                item,
                                FridgeAmountAction.discard,
                              )
                            : null,
                        child: const Text('Bỏ thực phẩm'),
                      ),
                      if (membership.canDelete(item))
                        TextButton.icon(
                          onPressed: enabled
                              ? () => _remove(context, item)
                              : null,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(
                            action.isSubmitting ? 'Đang xóa...' : 'Xóa lô',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Lịch sử gần nhất',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (state.data!.recentEvents.isEmpty)
                    const Text('Chưa có lịch sử cho lô này.'),
                  for (final event in state.data!.recentEvents)
                    InventoryEventTile(event: event),
                  TextButton(
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FridgeHistoryPage(
                          membership: membership,
                          itemId: item.id,
                        ),
                      ),
                    ),
                    child: const Text('Xem toàn bộ lịch sử lô'),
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
