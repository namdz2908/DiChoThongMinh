import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../advanced/advanced_cubit.dart';
import '../advanced/advanced_page.dart';
import '../advanced/advanced_repository.dart';
import 'shopping_cubit.dart';
import 'shopping_detail_page.dart';
import 'shopping_list_form_page.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';
import 'shopping_suggestions_models.dart';
import 'shopping_suggestions_page.dart';
import 'widgets/shopping_widgets.dart';

class ShoppingPage extends StatelessWidget {
  const ShoppingPage({super.key, required this.membership, this.onOpenGroups});
  final ShoppingMembership? membership;
  final VoidCallback? onOpenGroups;
  @override
  Widget build(BuildContext context) {
    final member = membership;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mua sắm')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng mua sắm.',
                ),
                if (onOpenGroups != null)
                  FilledButton(
                    onPressed: onOpenGroups,
                    child: const Text('Mở nhóm gia đình'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return BlocProvider(
      key: ValueKey('${member.groupId}:${member.userId}:${member.isLeader}'),
      create: (_) =>
          ShoppingListsCubit(context.read<ShoppingRepository>())..load(),
      child: _ListsScreen(membership: member),
    );
  }
}

class _ListsScreen extends StatefulWidget {
  const _ListsScreen({required this.membership});
  final ShoppingMembership membership;
  @override
  State<_ListsScreen> createState() => _ListsScreenState();
}

class _ListsScreenState extends State<_ListsScreen> {
  ShoppingListStatus? _status;
  DateTimeRange? _range;
  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  void _filter() => context.read<ShoppingListsCubit>().load(
    query: ShoppingQuery(
      status: _status,
      from: _range == null ? null : _date(_range!.start),
      to: _range == null ? null : _date(_range!.end),
    ),
  );
  Future<void> _open(Widget page) async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (!mounted) return;
    if (result is ShoppingList) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ShoppingDetailPage(id: result.id, membership: widget.membership),
        ),
      );
    }
    if (mounted) {
      final cubit = context.read<ShoppingListsCubit>();
      await cubit.load(query: cubit.state.query.atPage(1));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mua sắm')),
    floatingActionButton: widget.membership.isLeader
        ? FloatingActionButton.extended(
            onPressed: () =>
                _open(ShoppingListFormPage(membership: widget.membership)),
            icon: const Icon(Icons.add),
            label: const Text('Tạo danh sách'),
          )
        : null,
    body: BlocBuilder<ShoppingListsCubit, ShoppingListsState>(
      builder: (context, state) {
        final loading = state.status == ShoppingStatus.loading;
        final data = state.data;
        return ShoppingReadView(
          loading: loading,
          empty: data?.items.isEmpty ?? true,
          failure: state.failure,
          onRefresh: () => context.read<ShoppingListsCubit>().load(),
          children: [
            if (!widget.membership.isLeader)
              Card(
                color: const Color(0xFFE7F1E5),
                child: ListTile(
                  leading: const Icon(
                    Icons.groups_outlined,
                    color: Color(0xFF176044),
                  ),
                  title: const Text(
                    'Mua sắm cùng gia đình',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Thao tác này chỉ hiển thị cho trưởng nhóm.',
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${data?.total ?? 0} danh sách · Cùng nhau chuẩn bị bữa ăn',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Colors.grey.shade700),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _open(
                ShoppingSuggestionsPage(
                  membership: widget.membership,
                  initialQuery: _range == null
                      ? null
                      : ShoppingSuggestionsQuery(
                          from: _date(_range!.start),
                          to: _date(_range!.end),
                        ),
                ),
              ),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Gợi ý mua sắm'),
            ),
            DropdownButtonFormField<ShoppingListStatus>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Trạng thái danh sách',
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tất cả trạng thái'),
                ),
                for (final status in ShoppingListStatus.values)
                  DropdownMenuItem(
                    value: status,
                    child: Text(shoppingListStatusLabel(status)),
                  ),
              ],
              onChanged: (value) {
                setState(() => _status = value);
                _filter();
              },
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(1),
                      lastDate: DateTime(9999, 12, 31),
                      initialDateRange: _range,
                      helpText: 'Lọc ngày dự kiến',
                      cancelText: 'Hủy',
                      confirmText: 'Chọn',
                      saveText: 'Áp dụng',
                    );
                    if (mounted && range != null) {
                      setState(() => _range = range);
                      _filter();
                    }
                  },
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _range == null
                        ? 'Khoảng ngày dự kiến'
                        : '${_date(_range!.start)} – ${_date(_range!.end)}',
                  ),
                ),
                if (_range != null)
                  TextButton(
                    onPressed: () {
                      setState(() => _range = null);
                      _filter();
                    },
                    child: const Text('Bỏ lọc ngày'),
                  ),
              ],
            ),
            for (final list in data?.items ?? <ShoppingList>[])
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7F1E5),
                        foregroundColor: const Color(0xFF176044),
                        child: const Icon(Icons.shopping_bag_outlined),
                      ),
                      title: Text(list.name),
                      subtitle: Text(
                        '${shoppingListStatusLabel(list.status)} · ${list.plannedDate}\n${widget.membership.assigneeLabel(list.assignedToUserId)}\n${list.budgetAmount == null ? 'Chưa đặt ngân sách' : '${list.budgetAmount} ${list.currency}'}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: loading || state.failure != null
                          ? null
                          : () => _open(
                              ShoppingDetailPage(
                                id: list.id,
                                membership: widget.membership,
                              ),
                            ),
                    ),
                    if (list.status == ShoppingListStatus.OPEN)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: 12,
                            right: 12,
                            bottom: 8,
                          ),
                          child: TextButton.icon(
                            onPressed: loading || state.failure != null
                                ? null
                                : () => _openBudgetOptimizer(list),
                            icon: const Icon(Icons.savings_outlined),
                            label: const Text('Tối ưu theo ngân sách'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ShoppingPagination(
              page: state.query.page,
              total: data?.total,
              loading: loading,
              hasNext: data?.hasNextPage ?? false,
              onPage: context.read<ShoppingListsCubit>().goToPage,
            ),
          ],
        );
      },
    ),
  );

  void _openBudgetOptimizer(ShoppingList list) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => BlocProvider(
          create: (_) => AdvancedCubit(routeContext.read<AdvancedRepository>()),
          child: AdvancedPage(
            initialTabIndex: 0,
            shoppingListId: list.id,
            budgetAmount: list.budgetAmount,
          ),
        ),
      ),
    );
  }
}
