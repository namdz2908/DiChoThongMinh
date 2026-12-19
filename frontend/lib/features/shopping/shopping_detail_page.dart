import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
                  Text(
                    list.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    '${shoppingListStatusLabel(list.status)} · ${list.plannedDate}',
                  ),
                  Text(
                    list.budgetAmount == null
                        ? 'Chưa đặt ngân sách'
                        : 'Ngân sách: ${list.budgetAmount} ${list.currency}',
                  ),
                  Text(
                    'Người mua: ${membership.assigneeLabel(list.assignedToUserId)}',
                  ),
                  if (list.note != null) Text(list.note!),
                  if (!list.isOpen)
                    const Text('Danh sách đã đóng. Nội dung chỉ được xem.'),
                  if (action.failure != null)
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (list.isOpen) ...[
                        OutlinedButton(
                          onPressed: editable
                              ? () => _open(
                                  context,
                                  ShoppingListFormPage(
                                    membership: membership,
                                    list: list,
                                  ),
                                )
                              : null,
                          child: const Text('Sửa danh sách'),
                        ),
                        if (membership.isLeader)
                          OutlinedButton(
                            onPressed: editable
                                ? () => _assign(context, list)
                                : null,
                            child: const Text('Phân công người mua'),
                          ),
                        TextButton.icon(
                          onPressed: editable
                              ? () => _deleteList(context, list)
                              : null,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Xóa danh sách'),
                        ),
                        FilledButton(
                          onPressed: editable && list.canComplete
                              ? () => _transition(
                                  context,
                                  list,
                                  ShoppingListStatus.COMPLETED,
                                )
                              : null,
                          child: const Text('Hoàn tất mua sắm'),
                        ),
                      ],
                      if (list.canArchive)
                        OutlinedButton(
                          onPressed: ready
                              ? () => _transition(
                                  context,
                                  list,
                                  ShoppingListStatus.ARCHIVED,
                                )
                              : null,
                          child: const Text('Lưu trữ'),
                        ),
                    ],
                  ),
                  if (list.isOpen && list.pendingCount > 0)
                    Text(
                      'Còn ${list.pendingCount} mặt hàng chờ mua. Xử lý tất cả trước khi hoàn tất.',
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Mặt hàng (${list.items.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (list.items.isEmpty)
                    const Text('Chưa có mặt hàng. Thêm thực phẩm từ Catalog.'),
                  for (final item in list.items)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.food.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${shoppingItemStatusLabel(item.status)} · Dự kiến ${item.quantityPlanned} ${item.unit.abbreviation}',
                            ),
                            if (item.estimatedUnitPrice != null)
                              Text(
                                'Đơn giá dự kiến: ${item.estimatedUnitPrice} ${list.currency}/${item.unit.abbreviation}',
                              ),
                            if (item.quantityPurchased != null)
                              Text(
                                'Đã mua: ${item.quantityPurchased} ${item.unit.abbreviation}',
                              ),
                            if (item.actualUnitPrice != null)
                              Text(
                                'Đơn giá thực tế: ${item.actualUnitPrice} ${list.currency}/${item.unit.abbreviation}',
                              ),
                            if (item.note != null) Text(item.note!),
                            if (list.isOpen)
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: editable
                                        ? () => _open(
                                            context,
                                            ShoppingItemFormPage(
                                              membership: membership,
                                              list: list,
                                              item: item,
                                            ),
                                          )
                                        : null,
                                    child: const Text('Sửa mặt hàng'),
                                  ),
                                  IconButton(
                                    tooltip: 'Xóa mặt hàng',
                                    onPressed: editable
                                        ? () => _deleteItem(context, list, item)
                                        : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (list.isOpen)
                    FilledButton.icon(
                      onPressed: editable
                          ? () => _open(
                              context,
                              ShoppingItemFormPage(
                                membership: membership,
                                list: list,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm mặt hàng'),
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
