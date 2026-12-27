import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
        appBar: AppBar(
          title: Text(
            'Mua sắm',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: AppColors.forestDeep,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.leaf,
                  foregroundColor: AppColors.forest,
                  child: Icon(Icons.shopping_bag_outlined, size: 28),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng mua sắm.',
                  textAlign: TextAlign.center,
                ),
                if (onOpenGroups != null) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: onOpenGroups,
                    child: const Text('Mở nhóm gia đình'),
                  ),
                ],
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

  InputDecoration _statusFilterDecoration() {
    const underline = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.border, width: 1.2),
    );
    return const InputDecoration(
      labelText: 'Trạng thái danh sách',
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      prefixIcon: Icon(Icons.flag_outlined, size: 20, color: AppColors.forest),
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Mua sắm',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: AppColors.forestDeep,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
      ),
      floatingActionButton: widget.membership.isLeader
          ? FloatingActionButton.extended(
              shape: const StadiumBorder(),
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
          final items = data?.items ?? const <ShoppingList>[];
          final isEmpty = items.isEmpty;
          return ShoppingReadView(
            loading: loading,
            empty: false,
            failure: state.failure,
            onRefresh: () => context.read<ShoppingListsCubit>().load(),
            children: [
              if (!widget.membership.isLeader) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.leaf,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.forest,
                        child: Icon(Icons.groups_outlined, size: 20),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mua sắm cùng gia đình',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tạo danh sách mới chỉ hiển thị cho trưởng nhóm.',
                              style: TextStyle(
                                color: AppColors.forest,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.leaf,
                    foregroundColor: AppColors.forestDeep,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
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
                  icon: const Icon(Icons.auto_awesome, size: 19),
                  label: const Text('Gợi ý mua sắm'),
                ),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<ShoppingListStatus>(
                initialValue: _status,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.muted,
                ),
                decoration: _statusFilterDecoration(),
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
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _range != null
                          ? AppColors.leaf
                          : Colors.white,
                      foregroundColor: AppColors.forestDeep,
                      side: BorderSide(
                        color: _range != null
                            ? AppColors.forest
                            : AppColors.border,
                      ),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      textStyle: const TextStyle(fontWeight: FontWeight.w600),
                    ),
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
                    icon: const Icon(Icons.date_range, size: 18),
                    label: Text(
                      _range == null
                          ? 'Khoảng ngày dự kiến'
                          : '${_date(_range!.start)} – ${_date(_range!.end)}',
                    ),
                  ),
                  if (_range != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.forest,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        setState(() => _range = null);
                        _filter();
                      },
                      child: const Text('Bỏ lọc ngày'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 14),
              if (isEmpty && !loading && state.failure == null)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 32),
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
                      SizedBox(height: 6),
                      Text(
                        'Thử đổi bộ lọc hoặc tạo danh sách mua sắm mới.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final list in items)
                _ShoppingListCard(
                  list: list,
                  assigneeLabel: widget.membership.assigneeLabel(
                    list.assignedToUserId,
                  ),
                  onTap: loading || state.failure != null
                      ? null
                      : () => _open(
                          ShoppingDetailPage(
                            id: list.id,
                            membership: widget.membership,
                          ),
                        ),
                  onOptimizeBudget: loading || state.failure != null
                      ? null
                      : () => _openBudgetOptimizer(list),
                ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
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
  }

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

class _ShoppingListCard extends StatelessWidget {
  const _ShoppingListCard({
    required this.list,
    required this.assigneeLabel,
    required this.onTap,
    required this.onOptimizeBudget,
  });

  final ShoppingList list;
  final String assigneeLabel;
  final VoidCallback? onTap;
  final VoidCallback? onOptimizeBudget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (statusBg, statusFg, statusIcon) = switch (list.status) {
      ShoppingListStatus.OPEN => (
        AppColors.leaf,
        AppColors.forest,
        Icons.shopping_bag_outlined,
      ),
      ShoppingListStatus.COMPLETED => (
        AppColors.forestDeep.withValues(alpha: 0.12),
        AppColors.forestDeep,
        Icons.check_circle_outline_rounded,
      ),
      ShoppingListStatus.ARCHIVED => (
        AppColors.border,
        AppColors.muted,
        Icons.archive_outlined,
      ),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            list.status == ShoppingListStatus.OPEN ? 6 : 16,
          ),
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
                            shoppingListStatusLabel(list.status),
                            style: TextStyle(
                              color: statusFg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          list.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Icon(Icons.chevron_right, color: AppColors.muted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ListMetaTag(
                    icon: Icons.calendar_today_outlined,
                    text: list.plannedDate,
                  ),
                  _ListMetaTag(
                    icon: Icons.person_outline_rounded,
                    text: assigneeLabel,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: list.budgetAmount == null
                          ? AppColors.canvas
                          : AppColors.amber,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.payments_outlined,
                          size: 14,
                          color: list.budgetAmount == null
                              ? AppColors.muted
                              : AppColors.amberInk,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          list.budgetAmount == null
                              ? 'Chưa đặt ngân sách'
                              : '${list.budgetAmount} ${list.currency}',
                          style: TextStyle(
                            color: list.budgetAmount == null
                                ? AppColors.muted
                                : AppColors.amberInk,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (list.status == ShoppingListStatus.OPEN) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.forest,
                      textStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: onOptimizeBudget,
                    icon: const Icon(Icons.savings_outlined, size: 18),
                    label: const Text('Tối ưu theo ngân sách'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ListMetaTag extends StatelessWidget {
  const _ListMetaTag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.muted),
      const SizedBox(width: 5),
      Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}
