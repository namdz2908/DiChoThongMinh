import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../fridge_cubit.dart';
import '../fridge_models.dart';

class FridgeReadView extends StatelessWidget {
  const FridgeReadView({
    super.key,
    required this.loading,
    required this.failure,
    required this.empty,
    required this.onRefresh,
    required this.children,
  });
  final bool loading;
  final FridgeFailure? failure;
  final bool empty;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: ListView(
      padding: const EdgeInsets.all(16),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (loading) const LinearProgressIndicator(),
        if (failure != null)
          FridgeErrorPanel(failure: failure!, onRetry: onRefresh),
        ...children,
        if (!loading && failure == null && empty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Chưa có dữ liệu phù hợp.',
              textAlign: TextAlign.center,
            ),
          ),
        if (loading && empty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Đang tải tủ lạnh...', textAlign: TextAlign.center),
          ),
        const SizedBox(height: 72),
      ],
    ),
  );
}

class FridgeErrorPanel extends StatelessWidget {
  const FridgeErrorPanel({super.key, required this.failure, this.onRetry});
  final FridgeFailure failure;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(
          failure.message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tải lại'),
          ),
      ],
    ),
  );
}

class FridgePagination extends StatelessWidget {
  const FridgePagination({
    super.key,
    required this.page,
    required this.total,
    required this.hasNext,
    required this.loading,
    required this.onPage,
  });
  final int page;
  final int? total;
  final bool hasNext;
  final bool loading;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Trang trước',
        onPressed: loading || page <= 1 ? null : () => onPage(page - 1),
        icon: const Icon(Icons.chevron_left),
      ),
      Flexible(
        child: Text('Trang $page${total == null ? '' : ' · $total kết quả'}'),
      ),
      IconButton(
        tooltip: 'Trang sau',
        onPressed: loading || !hasNext ? null : () => onPage(page + 1),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class FridgeItemTile extends StatelessWidget {
  const FridgeItemTile({super.key, required this.item, this.onTap});
  final FridgeItem item;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: item.expiryStatus == FridgeExpiryStatus.EXPIRED
              ? const Color(0xFFFFEAD9)
              : AppColors.leaf,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          Icons.eco_outlined,
          color: item.expiryStatus == FridgeExpiryStatus.EXPIRED
              ? AppColors.amberInk
              : AppColors.forest,
        ),
      ),
      title: Text(
        '${item.food.name} · ${item.quantity} ${item.unit.abbreviation}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${item.storageLocation ?? 'Chưa đặt vị trí'} · ${item.food.category.name}\n${item.expiryDate == null ? expiryLabel(item.expiryStatus) : 'HSD ${item.expiryDate} · ${expiryLabel(item.expiryStatus)}'}',
        style: const TextStyle(height: 1.55),
      ),
      isThreeLine: true,
      trailing: Icon(Icons.chevron_right, color: AppColors.muted),
      onTap: onTap,
    ),
  );
}

class InventoryEventTile extends StatelessWidget {
  const InventoryEventTile({super.key, required this.event});
  final InventoryEvent event;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      '${eventLabel(event.type)}${event.food == null ? '' : ' · ${event.food!.name}'}',
    ),
    subtitle: Text(
      '${event.quantityDelta}${event.unit == null ? '' : ' ${event.unit!.abbreviation}'} · ${fridgeDisplayTime(event.occurredAt)}${event.actorName == null ? '' : '\n${event.actorName}'}${event.note == null ? '' : '\n${event.note}'}${event.food != null && event.unit == null ? '\nĐơn vị của lô không còn trong dữ liệu.' : ''}',
    ),
  );
}

String fridgeDisplayTime(DateTime timestamp) {
  final date = timestamp.toLocal();
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(date.day)}/${pad(date.month)}/${date.year} ${pad(date.hour)}:${pad(date.minute)}';
}

Future<bool> confirmFridgeAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;
