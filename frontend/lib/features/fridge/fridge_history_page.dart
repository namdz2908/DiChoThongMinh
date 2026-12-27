import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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

  InputDecoration _eventTypeDecoration() {
    const underline = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.border, width: 1.2),
    );
    return const InputDecoration(
      labelText: 'Loại sự kiện',
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      prefixIcon: Icon(
        Icons.filter_list_rounded,
        size: 20,
        color: AppColors.forest,
      ),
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
      appBar: AppBar(title: const Text('Lịch sử tồn kho')),
      body: BlocBuilder<FridgeHistoryCubit, FridgeHistoryState>(
        builder: (context, state) {
          final loading = state.status == FridgeStatus.loading;
          final data = state.data;
          final items = data?.items ?? const <InventoryEvent>[];
          final isEmpty = items.isEmpty;
          return FridgeReadView(
            loading: loading,
            failure: state.failure,
            empty: false,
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
                    Row(
                      children: [
                        const Icon(
                          Icons.bar_chart_rounded,
                          size: 20,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Thống kê hoạt động',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _range == null
                          ? 'Tổng số lượt thay đổi của cả nhóm.'
                          : 'Tổng hợp cả nhóm từ ${_range!.start.day}/${_range!.start.month} đến ${_range!.end.day}/${_range!.end.month}.',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    if (stats.status == FridgeStatus.loading) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(),
                    ],
                    if (stats.failure != null) ...[
                      const SizedBox(height: 8),
                      FridgeErrorPanel(
                        failure: stats.failure!,
                        onRetry: () =>
                            context.read<FridgeStatisticsCubit>().load(),
                      ),
                    ],
                    if (stats.data case final InventoryStatistics counts) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _StatMetricTile(
                              label: 'Tiêu thụ',
                              count: counts.consumed,
                              icon: Icons.restaurant_outlined,
                              bgColor: AppColors.leaf,
                              fgColor: AppColors.forest,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatMetricTile(
                              label: 'Đã bỏ',
                              count: counts.discarded,
                              icon: Icons.delete_outline_rounded,
                              bgColor: AppColors.amber,
                              fgColor: AppColors.amberInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StatMetricTile(
                              label: 'Hết hạn',
                              count: counts.expired,
                              icon: Icons.event_busy_outlined,
                              bgColor: theme.colorScheme.errorContainer,
                              fgColor: theme.colorScheme.error,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatMetricTile(
                              label: 'Điều chỉnh',
                              count: counts.adjusted,
                              icon: Icons.tune_rounded,
                              bgColor: Colors.white,
                              fgColor: AppColors.ink,
                              borderColor: AppColors.border,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Divider(height: 1),
              const SizedBox(height: 18),
              Text(
                'Bộ lọc lịch sử',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<InventoryEventType>(
                initialValue: _type,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.muted,
                ),
                decoration: _eventTypeDecoration(),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Tất cả sự kiện'),
                  ),
                  for (final type in InventoryEventType.values)
                    DropdownMenuItem(
                      value: type,
                      child: Text(eventLabel(type)),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _type = value);
                  _load();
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
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2200),
                        initialDateRange: _range,
                      );
                      if (range != null && mounted) {
                        setState(() => _range = range);
                        _load();
                      }
                    },
                    icon: const Icon(Icons.date_range, size: 18),
                    label: Text(
                      _range == null
                          ? 'Khoảng ngày'
                          : '${_range!.start.day}/${_range!.start.month} – ${_range!.end.day}/${_range!.end.month}',
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _food != null
                          ? AppColors.leaf
                          : Colors.white,
                      foregroundColor: AppColors.forestDeep,
                      side: BorderSide(
                        color: _food != null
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
                      final food = await showCatalogFoodPicker(
                        context,
                        groupId: widget.membership.groupId,
                      );
                      if (food != null && mounted) {
                        setState(() => _food = food);
                        _load();
                      }
                    },
                    icon: const Icon(Icons.eco_outlined, size: 18),
                    label: Text(_food?.name ?? 'Lọc thực phẩm'),
                  ),
                  if (_range != null || _food != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.forest,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        setState(() {
                          _range = null;
                          _food = null;
                        });
                        _load();
                      },
                      child: const Text('Xóa lọc'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(height: 1),
              if (!loading && state.failure == null && isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 36,
                  ),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.leaf,
                        foregroundColor: AppColors.forest,
                        child: Icon(Icons.history_rounded, size: 26),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Chưa có dữ liệu phù hợp.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Các lượt tiêu thụ, bỏ hoặc điều chỉnh tồn kho sẽ xuất hiện tại đây.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 56),
                  InventoryEventTile(event: items[i]),
                ],
              ],
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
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
}

class _StatMetricTile extends StatelessWidget {
  const _StatMetricTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    this.borderColor,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      border: borderColor == null ? null : Border.all(color: borderColor!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: fgColor,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            const Spacer(),
            Icon(icon, size: 18, color: fgColor.withValues(alpha: 0.85)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: fgColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
