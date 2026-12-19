import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
        appBar: AppBar(title: const Text('Tủ lạnh')),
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
      title: const Text('Tủ lạnh'),
      actions: [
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
        return FridgeReadView(
          loading: loading,
          failure: state.failure,
          empty: data?.items.isEmpty ?? true,
          onRefresh: () => cubit.load(),
          children: [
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
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () async {
                  _debounce?.cancel();
                  final query = await showFridgeFilters(
                    context,
                    cubit.state.query.searching(_search.text.trim()),
                    widget.membership.groupId,
                  );
                  if (mounted && query != null) await cubit.load(query: query);
                },
                icon: const Icon(Icons.filter_list),
                label: const Text('Bộ lọc và sắp xếp'),
              ),
            ),
            if (state.query.status != null)
              Text('Hạn dùng: ${expiryLabel(state.query.status!)}'),
            if (state.query.storageLocation.isNotEmpty)
              Text('Vị trí: ${state.query.storageLocation}'),
            if (state.query.categoryId != null)
              const Text('Đang lọc theo danh mục'),
            if (state.query.includeEmpty) const Text('Bao gồm lô đã hết'),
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
