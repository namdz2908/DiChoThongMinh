import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../shopping_cubit.dart';
import '../shopping_models.dart';

class ShoppingErrorPanel extends StatelessWidget {
  const ShoppingErrorPanel({super.key, required this.failure, this.onRetry});
  final ShoppingFailure failure;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: Theme.of(context).colorScheme.error, width: 3),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          failure.message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Tải lại'),
          ),
        ],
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
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      physics: const AlwaysScrollableScrollPhysics(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              if (failure != null) ...[
                ShoppingErrorPanel(failure: failure!, onRetry: onRefresh),
                const SizedBox(height: 12),
              ],
              ...children,
              if (empty && !loading && failure == null)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 36),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.leaf,
                        foregroundColor: AppColors.forest,
                        child: Icon(Icons.shopping_bag_outlined, size: 26),
                      ),
                      SizedBox(height: 14),
                      Text(
                        'Chưa có danh sách phù hợp.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              if (empty && loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Đang tải mua sắm...',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
            ],
          ),
        ),
      ),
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
        style: IconButton.styleFrom(shape: const CircleBorder()),
        onPressed: loading || page <= 1 ? null : () => onPage(page - 1),
        icon: const Icon(Icons.chevron_left),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: const ShapeDecoration(
            color: Colors.white,
            shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
          ),
          child: Text(
            'Trang $page${total == null ? '' : ' · $total danh sách'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      IconButton(
        tooltip: 'Trang sau',
        style: IconButton.styleFrom(shape: const CircleBorder()),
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
