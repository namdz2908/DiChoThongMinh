import 'package:flutter/material.dart';

import '../shopping_cubit.dart';
import '../shopping_models.dart';

class ShoppingErrorPanel extends StatelessWidget {
  const ShoppingErrorPanel({super.key, required this.failure, this.onRetry});
  final ShoppingFailure failure;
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

class ShoppingReadView extends StatelessWidget {
  const ShoppingReadView({
    super.key,
    required this.loading,
    required this.empty,
    required this.failure,
    required this.onRefresh,
    required this.children,
  });
  final bool loading;
  final bool empty;
  final ShoppingFailure? failure;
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
          ShoppingErrorPanel(failure: failure!, onRetry: onRefresh),
        ...children,
        if (empty && !loading && failure == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Chưa có danh sách phù hợp.',
              textAlign: TextAlign.center,
            ),
          ),
        if (empty && loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Đang tải mua sắm...', textAlign: TextAlign.center),
          ),
        const SizedBox(height: 80),
      ],
    ),
  );
}

class ShoppingPagination extends StatelessWidget {
  const ShoppingPagination({
    super.key,
    required this.page,
    required this.total,
    required this.loading,
    required this.hasNext,
    required this.onPage,
  });
  final int page;
  final int? total;
  final bool loading;
  final bool hasNext;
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
        child: Text('Trang $page${total == null ? '' : ' · $total danh sách'}'),
      ),
      IconButton(
        tooltip: 'Trang sau',
        onPressed: loading || !hasNext ? null : () => onPage(page + 1),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

/// All options come from the app owner's shared group state, never a Groups API call.
class ShoppingAssigneeField extends StatelessWidget {
  const ShoppingAssigneeField({
    super.key,
    required this.membership,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });
  final ShoppingMembership membership;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey(value),
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Người mua'),
    items: [
      const DropdownMenuItem(value: null, child: Text('Chưa phân công')),
      if (value != null &&
          !membership.members.any((member) => member.userId == value))
        DropdownMenuItem(
          value: value,
          enabled: false,
          child: const Text(
            'Cần cập nhật thông tin nhóm',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      for (final member in membership.members)
        DropdownMenuItem(
          value: member.userId,
          child: Text(member.displayName, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: enabled ? onChanged : null,
  );
}

Future<bool> confirmShoppingAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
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

String? shoppingEmptyToNull(String value) =>
    value.trim().isEmpty ? null : value.trim();
ShoppingChange<String> shoppingDiff(String? before, String? after) =>
    before == after
    ? const ShoppingChange.unchanged()
    : ShoppingChange.set(after);

Future<String?> pickShoppingDate(
  BuildContext context, {
  String? current,
}) async {
  final date = await showDatePicker(
    context: context,
    initialDate: current != null && shoppingValidDate(current)
        ? DateTime.parse(current)
        : DateTime.now(),
    firstDate: DateTime(1),
    lastDate: DateTime(9999, 12, 31),
    helpText: 'Chọn ngày dự kiến',
    cancelText: 'Hủy',
    confirmText: 'Chọn',
  );
  return date == null
      ? null
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
