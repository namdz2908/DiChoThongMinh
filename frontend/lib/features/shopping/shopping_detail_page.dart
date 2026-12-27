import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'shopping_cubit.dart';
import 'shopping_item_form_page.dart';
import 'shopping_list_form_page.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';
import 'widgets/shopping_assignee_dialog.dart';
import 'widgets/shopping_widgets.dart';

class ShoppingDetailPage extends StatelessWidget {
  const ShoppingDetailPage({
    super.key,
    required this.id,
    required this.membership,
  });
  final String id;
  final ShoppingMembership membership;
  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) =>
            ShoppingDetailCubit(context.read<ShoppingRepository>(), id)..load(),
      ),
      BlocProvider(
        create: (_) => ShoppingActionsCubit(
          context.read<ShoppingRepository>(),
          isLeader: membership.isLeader,
        ),
      ),
    ],
    child: _DetailScreen(membership: membership),
  );
}

class _DetailScreen extends StatelessWidget {
  const _DetailScreen({required this.membership});
  final ShoppingMembership membership;
  Future<void> _open(BuildContext context, Widget page) async {
    await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (context.mounted) await context.read<ShoppingDetailCubit>().load();
  }

  Future<void> _assign(BuildContext context, ShoppingList list) async {
    await showShoppingAssigneeDialog(context, list, membership);
    if (context.mounted) await context.read<ShoppingDetailCubit>().load();
  }

  Future<void> _deleteList(BuildContext context, ShoppingList list) async {
    final confirmed = await confirmShoppingAction(
      context,
      title: 'Xóa danh sách mua sắm?',
      message: 'Danh sách ${list.name} và các mặt hàng bên trong sẽ được xóa.',
      confirmLabel: 'Xác nhận xóa',
    );
    if (!context.mounted || !confirmed) return;
    final saved = await context.read<ShoppingActionsCubit>().remove(list.id);
    if (context.mounted && saved) Navigator.pop(context, true);
  }

  Future<void> _deleteItem(
    BuildContext context,
    ShoppingList list,
    ShoppingItem item,
  ) async {
    final confirmed = await confirmShoppingAction(
      context,
      title: 'Xóa mặt hàng?',
      message: 'Xóa ${item.food.name} khỏi danh sách mua sắm.',
      confirmLabel: 'Xóa mặt hàng',
    );
    if (!context.mounted || !confirmed) return;
    final saved = await context.read<ShoppingActionsCubit>().removeItem(
      list.id,
      item.id,
    );
    if (context.mounted && saved) {
      await context.read<ShoppingDetailCubit>().load();
    }
  }

  Future<void> _transition(
    BuildContext context,
    ShoppingList list,
    ShoppingListStatus status,
  ) async {
    final complete = status == ShoppingListStatus.COMPLETED;
    final confirmed = await confirmShoppingAction(
      context,
      title: complete ? 'Hoàn tất mua sắm?' : 'Lưu trữ danh sách?',
      message: complete
          ? 'Sau khi hoàn tất, danh sách không thể sửa hoặc mở lại. Thao tác này không tự nhập thực phẩm vào tủ lạnh.'
          : 'Danh sách được lưu trữ sẽ không thể sửa hoặc mở lại.',
      confirmLabel: complete ? 'Xác nhận hoàn tất' : 'Xác nhận lưu trữ',
    );
    if (!context.mounted || !confirmed) return;
    final saved = await context.read<ShoppingActionsCubit>().transition(
      list.id,
      status,
    );
    if (context.mounted && saved) {
      await context.read<ShoppingDetailCubit>().load();
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ShoppingActionsCubit, ShoppingActionState>(
    builder: (context, action) => PopScope(
      canPop: !action.isSubmitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Chi tiết mua sắm')),
        body: BlocBuilder<ShoppingDetailCubit, ShoppingDetailState>(
          builder: (context, state) {
            final list = state.data;
            final ready =
                state.status == ShoppingStatus.success &&
                !action.isSubmitting &&
                action.failure == null;
            final editable = ready && list?.isOpen == true;
            return ShoppingReadView(
              loading:
                  state.status == ShoppingStatus.loading || action.isSubmitting,
              empty: list == null,
              failure: state.failure,
              onRefresh: () async {
                if (action.isSubmitting) return;
                await context.read<ShoppingDetailCubit>().load();
                if (context.mounted) {
                  context.read<ShoppingActionsCubit>().clearFailure();
                }
              },
              children: [
                if (list != null) ...[
                  _ShoppingHeaderCard(list: list),
                  if (!list.isOpen) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: AppColors.muted, width: 3),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: AppColors.muted,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Danh sách đã đóng. Nội dung chỉ được xem.',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (list.isOpen && list.pendingCount > 0) ...[
                    const SizedBox(height: 10),
                    Container(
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
                            child: Text(
                              'Còn ${list.pendingCount} mặt hàng chờ mua. Xử lý tất cả trước khi hoàn tất.',
                              style: const TextStyle(
                                color: AppColors.amberInk,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (action.failure != null) ...[
                    const SizedBox(height: 12),
                    ShoppingErrorPanel(
                      failure: action.failure!,
                      onRetry: action.isSubmitting
                          ? null
                          : () async {
                              await context.read<ShoppingDetailCubit>().load();
                              if (context.mounted) {
                                context
                                    .read<ShoppingActionsCubit>()
                                    .clearFailure();
                              }
                            },
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: AppColors.forest,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Thông tin danh sách',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            list.plannedDate,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Ngày dự kiến'),
                          trailing: const Icon(
                            Icons.calendar_today_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(
                            'Người mua: ${membership.assigneeLabel(list.assignedToUserId)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text('Phân công mua sắm'),
                          trailing: const Icon(
                            Icons.person_outline_rounded,
                            color: AppColors.muted,
                          ),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          title: Text(
                            list.budgetAmount == null
                                ? 'Chưa đặt ngân sách'
                                : '${list.budgetAmount} ${list.currency}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text('Ngân sách'),
                          trailing: const Icon(
                            Icons.payments_outlined,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (list.note != null) ...[
                    const SizedBox(height: 4),
                    _ShoppingNoteCard(note: list.note!),
                  ],
                  const SizedBox(height: 22),
                  const Divider(height: 1),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(
                        Icons.shopping_basket_outlined,
                        size: 20,
                        color: AppColors.forest,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Mặt hàng (${list.items.length})',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (list.items.isEmpty)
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
                            child: Icon(
                              Icons.shopping_basket_outlined,
                              size: 20,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Chưa có mặt hàng. Thêm thực phẩm từ Catalog.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final item in list.items)
                    _ShoppingItemDetailCard(
                      item: item,
                      currency: list.currency,
                      canModify: list.isOpen,
                      editable: editable,
                      onEdit: () => _open(
                        context,
                        ShoppingItemFormPage(
                          membership: membership,
                          list: list,
                          item: item,
                        ),
                      ),
                      onDelete: () => _deleteItem(context, list, item),
                    ),
                  if (list.isOpen) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.leaf,
                        foregroundColor: AppColors.forestDeep,
                        side: BorderSide(
                          color: AppColors.forest.withValues(alpha: 0.25),
                        ),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(double.infinity, 48),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: editable
                          ? () => _open(
                              context,
                              ShoppingItemFormPage(
                                membership: membership,
                                list: list,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.add, size: 19),
                      label: const Text('Thêm mặt hàng'),
                    ),
                  ],
                  if (list.isOpen || list.canArchive) ...[
                    const SizedBox(height: 24),
                    const Divider(height: 1),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          size: 20,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Thao tác danh sách',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ShoppingActionSection(
                      isOpen: list.isOpen,
                      isLeader: membership.isLeader,
                      canComplete: editable && list.canComplete,
                      canArchive: list.canArchive,
                      editable: editable,
                      ready: ready,
                      onComplete: () => _transition(
                        context,
                        list,
                        ShoppingListStatus.COMPLETED,
                      ),
                      onEdit: () => _open(
                        context,
                        ShoppingListFormPage(
                          membership: membership,
                          list: list,
                        ),
                      ),
                      onAssign: () => _assign(context, list),
                      onArchive: () => _transition(
                        context,
                        list,
                        ShoppingListStatus.ARCHIVED,
                      ),
                      onDelete: () => _deleteList(context, list),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _ShoppingHeaderCard extends StatelessWidget {
  const _ShoppingHeaderCard({required this.list});

  final ShoppingList list;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg, icon) = switch (list.status) {
      ShoppingListStatus.OPEN => (
        Colors.white,
        AppColors.forest,
        Icons.shopping_bag_outlined,
      ),
      ShoppingListStatus.COMPLETED => (
        Colors.white,
        AppColors.forestDeep,
        Icons.check_circle_outline_rounded,
      ),
      ShoppingListStatus.ARCHIVED => (
        Colors.white,
        AppColors.muted,
        Icons.archive_outlined,
      ),
    };
    return Card(
      color: AppColors.leaf,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFD7E9D1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: AppColors.forest, size: 32),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      color: badgeBg,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      shoppingListStatusLabel(list.status),
                      style: TextStyle(
                        color: badgeFg,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    list.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShoppingNoteCard extends StatelessWidget {
  const _ShoppingNoteCard({required this.note});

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

class _ShoppingItemDetailCard extends StatelessWidget {
  const _ShoppingItemDetailCard({
    required this.item,
    required this.currency,
    required this.canModify,
    required this.editable,
    required this.onEdit,
    required this.onDelete,
  });

  final ShoppingItem item;
  final String currency;
  final bool canModify;
  final bool editable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (statusBg, statusFg, statusIcon) = switch (item.status) {
      ShoppingItemStatus.PENDING => (
        AppColors.amber,
        AppColors.amberInk,
        Icons.schedule_rounded,
      ),
      ShoppingItemStatus.PURCHASED => (
        AppColors.leaf,
        AppColors.forest,
        Icons.check_circle_outline_rounded,
      ),
      ShoppingItemStatus.CANCELLED => (
        AppColors.border,
        AppColors.muted,
        Icons.cancel_outlined,
      ),
    };

    return Card(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, canModify ? 8 : 16),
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
                  child: Icon(statusIcon, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                          shoppingItemStatusLabel(item.status),
                          style: TextStyle(
                            color: statusFg,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.food.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ItemDetailRow(
                    icon: Icons.scale_outlined,
                    label: 'Dự kiến',
                    value: '${item.quantityPlanned} ${item.unit.abbreviation}',
                    accent: true,
                  ),
                  if (item.estimatedUnitPrice != null) ...[
                    const SizedBox(height: 6),
                    _ItemDetailRow(
                      icon: Icons.payments_outlined,
                      label: 'Đơn giá dự kiến',
                      value:
                          '${item.estimatedUnitPrice} $currency/${item.unit.abbreviation}',
                    ),
                  ],
                  if (item.quantityPurchased != null) ...[
                    const SizedBox(height: 6),
                    _ItemDetailRow(
                      icon: Icons.shopping_cart_checkout_rounded,
                      label: 'Đã mua',
                      value:
                          '${item.quantityPurchased} ${item.unit.abbreviation}',
                      positive: true,
                    ),
                  ],
                  if (item.actualUnitPrice != null) ...[
                    const SizedBox(height: 6),
                    _ItemDetailRow(
                      icon: Icons.receipt_long_outlined,
                      label: 'Đơn giá thực tế',
                      value:
                          '${item.actualUnitPrice} $currency/${item.unit.abbreviation}',
                    ),
                  ],
                ],
              ),
            ),
            if (item.note != null) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.notes_rounded,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.note!,
                      style: TextStyle(
                        color: AppColors.ink.withValues(alpha: 0.8),
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (canModify) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.forest,
                      textStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: editable ? onEdit : null,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Sửa mặt hàng'),
                  ),
                  IconButton(
                    tooltip: 'Xóa mặt hàng',
                    color: theme.colorScheme.error,
                    onPressed: editable ? onDelete : null,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ItemDetailRow extends StatelessWidget {
  const _ItemDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.accent = false,
    this.positive = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool accent;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final valueColor = positive
        ? AppColors.forest
        : accent
        ? AppColors.amberInk
        : AppColors.ink;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: AppColors.muted),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShoppingActionSection extends StatelessWidget {
  const _ShoppingActionSection({
    required this.isOpen,
    required this.isLeader,
    required this.canComplete,
    required this.canArchive,
    required this.editable,
    required this.ready,
    required this.onComplete,
    required this.onEdit,
    required this.onAssign,
    required this.onArchive,
    required this.onDelete,
  });

  final bool isOpen;
  final bool isLeader;
  final bool canComplete;
  final bool canArchive;
  final bool editable;
  final bool ready;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final VoidCallback onAssign;
  final VoidCallback onArchive;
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
        if (isOpen) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              shape: shape,
              padding: padding,
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: canComplete ? onComplete : null,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
            label: const Text('Hoàn tất mua sắm'),
          ),
          const SizedBox(height: 10),
          if (isLeader)
            LayoutBuilder(
              builder: (context, constraints) {
                final editBtn = OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.forest,
                    side: const BorderSide(color: AppColors.border),
                    shape: shape,
                    padding: padding,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: editable ? onEdit : null,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text(
                    'Sửa danh sách',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
                final assignBtn = OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.forest,
                    side: const BorderSide(color: AppColors.border),
                    shape: shape,
                    padding: padding,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: editable ? onAssign : null,
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text(
                    'Phân công người mua',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      editBtn,
                      const SizedBox(height: 10),
                      assignBtn,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: editBtn),
                    const SizedBox(width: 10),
                    Expanded(child: assignBtn),
                  ],
                );
              },
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.forest,
                side: const BorderSide(color: AppColors.border),
                shape: shape,
                padding: padding,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: editable ? onEdit : null,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Sửa danh sách'),
            ),
        ],
        if (canArchive) ...[
          if (isOpen) const SizedBox(height: 10),
          OutlinedButton.icon(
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
            onPressed: ready ? onArchive : null,
            icon: const Icon(Icons.archive_outlined, size: 18),
            label: const Text('Lưu trữ'),
          ),
        ],
        if (isOpen) ...[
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
            onPressed: editable ? onDelete : null,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Xóa danh sách'),
          ),
        ],
      ],
    );
  }
}
