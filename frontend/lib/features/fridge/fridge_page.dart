import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../advanced/advanced_cubit.dart';
import '../advanced/advanced_page.dart';
import '../advanced/advanced_repository.dart';
import '../groups/group_cubit.dart';
import 'fridge_cubit.dart';
import 'fridge_detail_page.dart';
import 'fridge_history_page.dart';
import 'fridge_item_form_page.dart';
import 'fridge_models.dart';
import 'fridge_overview_page.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_filter_dialog.dart';
import 'widgets/fridge_widgets.dart';

class FridgePage extends StatelessWidget {
  const FridgePage({super.key, required this.membership, this.onOpenGroups});
  final FridgeMembership? membership;
  final VoidCallback? onOpenGroups;
  @override
  Widget build(BuildContext context) {
    final member = membership;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Tủ lạnh',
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
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng tủ lạnh.',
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
      create: (_) => FridgeListCubit(context.read<FridgeRepository>())..load(),
      child: _FridgeScreen(membership: member),
    );
  }
}

class _FridgeScreen extends StatefulWidget {
  const _FridgeScreen({required this.membership});
  final FridgeMembership membership;
  @override
  State<_FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<_FridgeScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _doSearch(String text) {
    _debounce?.cancel();
    final cubit = context.read<FridgeListCubit>();
    cubit.load(query: cubit.state.query.searching(text.trim()));
  }

  Future<void> _open(Widget page) async {
    _debounce?.cancel();
    // Restore the current search and refresh server data when returning.
    final cubit = context.read<FridgeListCubit>();
    await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted) {
      await cubit.load(query: cubit.state.query.searching(_search.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Tủ lạnh',
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: AppColors.forestDeep,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Quét mã thực phẩm',
          onPressed: () => _open(
            BlocProvider(
              create: (routeContext) =>
                  AdvancedCubit(routeContext.read<AdvancedRepository>()),
              child: const AdvancedPage(initialTabIndex: 2),
            ),
          ),
          icon: const Icon(Icons.qr_code_scanner),
        ),
        IconButton(
          tooltip: 'Tổng quan tủ lạnh',
          onPressed: () =>
              _open(FridgeOverviewPage(membership: widget.membership)),
          icon: const Icon(Icons.pie_chart_outline),
        ),
        IconButton(
          tooltip: 'Lịch sử tồn kho',
          onPressed: () =>
              _open(FridgeHistoryPage(membership: widget.membership)),
          icon: const Icon(Icons.history),
        ),
        IconButton(
          tooltip: 'Nhập nhiều lô',
          onPressed: () => _open(FridgeBulkPage(membership: widget.membership)),
          icon: const Icon(Icons.playlist_add),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _open(FridgeItemFormPage(membership: widget.membership)),
      icon: const Icon(Icons.add),
      label: const Text('Thêm thực phẩm'),
    ),
    body: BlocBuilder<FridgeListCubit, FridgeListState>(
      builder: (context, state) {
        final cubit = context.read<FridgeListCubit>();
        final loading = state.status == FridgeStatus.loading;
        final data = state.data;
        final expiringCount =
            data?.items
                .where(
                  (item) => item.expiryStatus == FridgeExpiryStatus.EXPIRING,
                )
                .length ??
            0;
        return FridgeReadView(
          loading: loading,
          failure: state.failure,
          empty: data?.items.isEmpty ?? true,
          onRefresh: () => cubit.load(),
          children: [
            BlocBuilder<GroupCubit, MembershipState>(
              builder: (context, groupState) {
                final membershipGroups = <String, String>{
                  for (final group in groupState.groups) group.id: group.name,
                };
                if (membershipGroups.length < 2) {
                  return const SizedBox.shrink();
                }
                final selectedGroupId =
                    membershipGroups.containsKey(groupState.groupId)
                    ? groupState.groupId
                    : null;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.groups_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: selectedGroupId,
                              hint: const Text('Chọn tủ lạnh của nhóm'),
                              items: membershipGroups.entries
                                  .map(
                                    (group) => DropdownMenuItem(
                                      value: group.key,
                                      child: Text('Tủ lạnh · ${group.value}'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (groupId) {
                                if (groupId != null &&
                                    groupId != groupState.groupId) {
                                  context.read<GroupCubit>().switchGroup(
                                    groupId,
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            TextField(
              controller: _search,
              maxLength: 120,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Tìm thực phẩm trong tủ',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: () {
                    _search.clear();
                    _doSearch('');
                  },
                  icon: const Icon(Icons.clear),
                ),
              ),
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 300),
                  () => _doSearch(value),
                );
              },
              onSubmitted: _doSearch,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ExpiryFilterChip(
                  label: 'Tất cả',
                  selected: state.query.status == null,
                  onSelected: () =>
                      cubit.load(query: state.query.filteringStatus(null)),
                ),
                _ExpiryFilterChip(
                  label: 'Sắp hết hạn',
                  selected: state.query.status == FridgeExpiryStatus.EXPIRING,
                  onSelected: () => cubit.load(
                    query: state.query.filteringStatus(
                      FridgeExpiryStatus.EXPIRING,
                    ),
                  ),
                ),
                _ExpiryFilterChip(
                  label: 'Còn hạn',
                  selected: state.query.status == FridgeExpiryStatus.FRESH,
                  onSelected: () => cubit.load(
                    query: state.query.filteringStatus(
                      FridgeExpiryStatus.FRESH,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    _debounce?.cancel();
                    final query = await showFridgeFilters(
                      context,
                      cubit.state.query.searching(_search.text.trim()),
                      widget.membership.groupId,
                    );
                    if (mounted && query != null) {
                      await cubit.load(query: query);
                    }
                  },
                  icon: const Icon(Icons.tune),
                  label: const Text('Bộ lọc và sắp xếp'),
                ),
              ],
            ),
            if (state.query.status != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Hạn dùng: ${expiryLabel(state.query.status!)}'),
              ),
            if (state.query.storageLocation.isNotEmpty)
              Text('Vị trí: ${state.query.storageLocation}'),
            if (state.query.categoryId != null)
              const Text('Đang lọc theo danh mục'),
            if (state.query.includeEmpty) const Text('Bao gồm lô đã hết'),
            if (expiringCount > 0 && state.query.status == null)
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2D9),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, color: Color(0xFF9C6412)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$expiringCount thực phẩm cần dùng trong 3 ngày tới',
                        style: const TextStyle(
                          color: Color(0xFF9C6412),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (data?.items.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Thực phẩm của bạn',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    'Hạn dùng gần nhất',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: Colors.grey.shade700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            for (final item in data?.items ?? <FridgeItem>[])
              FridgeItemTile(
                item: item,
                onTap: loading || state.failure != null
                    ? null
                    : () => _open(
                        FridgeDetailPage(
                          id: item.id,
                          membership: widget.membership,
                        ),
                      ),
              ),
            FridgePagination(
              page: state.query.page,
              total: data?.total,
              hasNext: data?.hasNextPage ?? false,
              loading: loading,
              onPage: cubit.goToPage,
            ),
          ],
        );
      },
    ),
  );
}

class _ExpiryFilterChip extends StatelessWidget {
  const _ExpiryFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onSelected(),
  );
}
