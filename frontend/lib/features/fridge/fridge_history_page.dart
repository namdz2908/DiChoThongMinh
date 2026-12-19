import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog/catalog.dart';
import 'fridge_cubit.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_widgets.dart';

class FridgeHistoryPage extends StatelessWidget {
  const FridgeHistoryPage({super.key, required this.membership, this.itemId});
  final FridgeMembership membership;
  final String? itemId;
  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => FridgeHistoryCubit(
          context.read<FridgeRepository>(),
          query: InventoryQuery(fridgeItemId: itemId),
        )..load(),
      ),
      BlocProvider(
        create: (_) =>
            FridgeStatisticsCubit(context.read<FridgeRepository>())..load(),
      ),
    ],
    child: _HistoryScreen(membership: membership),
  );
}

class _HistoryScreen extends StatefulWidget {
  const _HistoryScreen({required this.membership});
  final FridgeMembership membership;
  @override
  State<_HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<_HistoryScreen> {
  InventoryEventType? _type;
  DateTimeRange? _range;
  CatalogFood? _food;
  void _load() {
    final cubit = context.read<FridgeHistoryCubit>();
    // Inclusive local date range expressed as timestamps; no date-only timezone conversion.
    final end = _range == null
        ? null
        : DateTime(
            _range!.end.year,
            _range!.end.month,
            _range!.end.day + 1,
          ).subtract(const Duration(microseconds: 1));
    cubit.load(
      query: InventoryQuery(
        fridgeItemId: cubit.state.query.fridgeItemId,
        foodId: _food?.id,
        eventType: _type,
        from: _range?.start,
        to: end,
      ),
    );
    context.read<FridgeStatisticsCubit>().load(
      query: InventoryQuery(from: _range?.start, to: end),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lịch sử tồn kho')),
    body: BlocBuilder<FridgeHistoryCubit, FridgeHistoryState>(
      builder: (context, state) {
        final loading = state.status == FridgeStatus.loading;
        final data = state.data;
        return FridgeReadView(
          loading: loading,
          failure: state.failure,
          empty: data?.items.isEmpty ?? true,
          onRefresh: () async {
            await Future.wait([
              context.read<FridgeHistoryCubit>().load(),
              context.read<FridgeStatisticsCubit>().load(),
            ]);
          },
          children: [
            BlocBuilder<FridgeStatisticsCubit, FridgeStatisticsState>(
              builder: (context, stats) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Số sự kiện toàn nhóm trong khoảng ngày'),
                  const Text(
                    'Thống kê này không áp dụng bộ lọc loại sự kiện/thực phẩm/lô.',
                  ),
                  if (stats.status == FridgeStatus.loading)
                    const LinearProgressIndicator(),
                  if (stats.failure != null)
                    FridgeErrorPanel(
                      failure: stats.failure!,
                      onRetry: () =>
                          context.read<FridgeStatisticsCubit>().load(),
                    ),
                  if (stats.data case final InventoryStatistics counts)
                    Wrap(
                      spacing: 12,
                      children: [
                        Text('Tiêu thụ: ${counts.consumed}'),
                        Text('Bỏ: ${counts.discarded}'),
                        Text('Hết hạn: ${counts.expired}'),
                        Text('Điều chỉnh: ${counts.adjusted}'),
                      ],
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            DropdownButtonFormField<InventoryEventType>(
              initialValue: _type,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Loại sự kiện'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tất cả sự kiện'),
                ),
                for (final type in InventoryEventType.values)
                  DropdownMenuItem(value: type, child: Text(eventLabel(type))),
              ],
              onChanged: (value) {
                setState(() => _type = value);
                _load();
              },
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2200),
                      initialDateRange: _range,
                    );
                    if (range != null && mounted) {
                      setState(() => _range = range);
                      _load();
                    }
                  },
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _range == null
                        ? 'Khoảng ngày'
                        : '${_range!.start.day}/${_range!.start.month} – ${_range!.end.day}/${_range!.end.month}',
                  ),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final food = await showCatalogFoodPicker(
                      context,
                      groupId: widget.membership.groupId,
                    );
                    if (food != null && mounted) {
                      setState(() => _food = food);
                      _load();
                    }
                  },
                  child: Text(_food?.name ?? 'Lọc thực phẩm'),
                ),
                if (_range != null || _food != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _range = null;
                        _food = null;
                      });
                      _load();
                    },
                    child: const Text('Bỏ lọc ngày/thực phẩm'),
                  ),
              ],
            ),
            for (final event in data?.items ?? <InventoryEvent>[])
              InventoryEventTile(event: event),
            FridgePagination(
              page: state.query.page,
              total: data?.total,
              hasNext: data?.hasNextPage ?? false,
              loading: loading,
              onPage: context.read<FridgeHistoryCubit>().goToPage,
            ),
          ],
        );
      },
    ),
  );
}
