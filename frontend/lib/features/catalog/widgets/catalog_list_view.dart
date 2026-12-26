import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog_cubit.dart';

/// The parent provides `CatalogCubit<T>`; this widget never accesses HTTP.
class CatalogListView<T> extends StatefulWidget {
  const CatalogListView({
    super.key,
    required this.label,
    required this.titleOf,
    required this.subtitleOf,
    this.leadingOf,
    this.onSelected,
    this.enabled,
    this.filter,
  });

  final String label;
  final String Function(T) titleOf;
  final String Function(T) subtitleOf;
  final Widget Function(T)? leadingOf;
  final ValueChanged<T>? onSelected;
  final bool Function(T)? enabled;
  final Widget? filter;

  @override
  State<CatalogListView<T>> createState() => _CatalogListViewState<T>();
}

class _CatalogListViewState<T> extends State<CatalogListView<T>> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _submitSearch(String value) {
    _debounce?.cancel();
    context.read<CatalogCubit<T>>().search(value);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CatalogCubit<T>, CatalogState<T>>(
    builder: (context, state) {
      final loading = state.status == CatalogStatus.loading;
      final cubit = context.read<CatalogCubit<T>>();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              maxLength: 120,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Tìm ${widget.label}',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: () {
                    _search.clear();
                    _submitSearch('');
                  },
                  icon: const Icon(Icons.clear),
                ),
              ),
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 300),
                  () => _submitSearch(value),
                );
              },
              onSubmitted: _submitSearch,
            ),
          ),
          if (widget.filter != null) widget.filter!,
          if (loading) const LinearProgressIndicator(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => cubit.load(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Keep failures scrollable when the mobile keyboard is open.
                  if (state.failure != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              state.failure!.message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => cubit.load(),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (state.items.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(switch (state.status) {
                          CatalogStatus.loading =>
                            'Đang tải ${widget.label}...',
                          CatalogStatus.empty =>
                            'Không tìm thấy ${widget.label} phù hợp.',
                          CatalogStatus.failure =>
                            'Chưa tải được ${widget.label}.',
                          _ => 'Chưa có dữ liệu.',
                        }, textAlign: TextAlign.center),
                      ),
                    )
                  else
                    SliverList.separated(
                      itemCount: state.items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = state.items[index];
                        final selectable =
                            !loading &&
                            state.failure == null &&
                            (widget.enabled?.call(item) ?? true);
                        return ListTile(
                          leading: widget.leadingOf?.call(item),
                          title: Text(widget.titleOf(item)),
                          subtitle: Text(widget.subtitleOf(item)),
                          enabled: selectable,
                          trailing: widget.onSelected == null
                              ? null
                              : const Icon(Icons.chevron_right),
                          onTap: !selectable || widget.onSelected == null
                              ? null
                              : () => widget.onSelected!(item),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          if (state.result != null || state.query.page > 1)
            SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Trang trước',
                    onPressed: !loading && state.query.page > 1
                        ? cubit.previousPage
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Text(
                      'Trang ${state.query.page}${state.result == null ? '' : ' · ${state.result!.total} kết quả'}',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Trang sau',
                    onPressed: !loading && state.result?.hasNextPage == true
                        ? cubit.nextPage
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                  IconButton(
                    tooltip: 'Tải lại',
                    onPressed: loading ? null : () => cubit.load(),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
