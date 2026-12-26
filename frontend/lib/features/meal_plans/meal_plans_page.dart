import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../advanced/advanced_cubit.dart';
import '../advanced/advanced_page.dart';
import '../advanced/advanced_repository.dart';
import 'meal_plan_cubit.dart';
import 'meal_plan_detail_page.dart';
import 'meal_plan_form_page.dart';
import 'meal_plan_models.dart';
import 'meal_plan_repository.dart';
import 'meal_suggestions_page.dart';
import 'widgets/meal_plan_widgets.dart';

class MealPlansPage extends StatelessWidget {
  const MealPlansPage({
    super.key,
    required this.access,
    this.onOpenGroups,
    this.onInventoryChanged,
    this.initialQuery,
  });
  final MealPlanAccess? access;
  final VoidCallback? onOpenGroups;
  final VoidCallback? onInventoryChanged;
  final MealPlanQuery? initialQuery;
  @override
  Widget build(BuildContext context) {
    final member = access;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kế hoạch bữa ăn')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng kế hoạch bữa ăn.',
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
      key: ValueKey('${member.groupId}:${member.userId}'),
      create: (_) => MealPlansCubit(
        context.read<MealPlansRepository>(),
        query: initialQuery ?? MealPlanQuery.thisWeek(DateTime.now()),
      )..load(),
      child: _PlansScreen(
        access: member,
        onInventoryChanged: onInventoryChanged,
      ),
    );
  }
}

class _PlansScreen extends StatefulWidget {
  const _PlansScreen({required this.access, this.onInventoryChanged});
  final MealPlanAccess access;
  final VoidCallback? onInventoryChanged;
  @override
  State<_PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<_PlansScreen> {
  Future<void> _range(MealPlanQuery query) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      initialDateRange: DateTimeRange(
        start: DateTime.parse(query.from),
        end: DateTime.parse(query.to),
      ),
      helpText: 'Khoảng ngày bữa ăn',
      cancelText: 'Hủy',
      saveText: 'Chọn',
    );
    if (!mounted || range == null) return;
    await context.read<MealPlansCubit>().load(
      query: MealPlanQuery(
        from: mealDateText(range.start),
        to: mealDateText(range.end),
        status: query.status,
      ),
    );
  }

  Future<void> _open(Widget page) async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (!mounted) return;
    if (result is MealPlan) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => MealPlanDetailPage(
            id: result.id,
            access: widget.access,
            onInventoryChanged: widget.onInventoryChanged,
          ),
        ),
      );
    }
    if (mounted) {
      final cubit = context.read<MealPlansCubit>();
      await cubit.load(query: cubit.state.query.atPage(1));
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<MealPlansCubit, MealPlansState>(
    builder: (context, state) {
      final loading = state.status == MealLoadStatus.loading;
      final query = state.query;
      final page = state.data;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Kế hoạch bữa ăn'),
          actions: [
            IconButton(
              tooltip: 'Gợi ý theo chế độ ăn',
              onPressed: () => _open(
                BlocProvider(
                  create: (routeContext) =>
                      AdvancedCubit(routeContext.read<AdvancedRepository>()),
                  child: const AdvancedPage(initialTabIndex: 1),
                ),
              ),
              icon: const Icon(Icons.eco_outlined),
            ),
            IconButton(
              tooltip: 'Tải lại',
              onPressed: loading
                  ? null
                  : () => context.read<MealPlansCubit>().load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _open(MealPlanFormPage(access: widget.access)),
          icon: const Icon(Icons.add),
          label: const Text('Tạo kế hoạch'),
        ),
        body: RefreshIndicator(
          onRefresh: () => context.read<MealPlansCubit>().load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Lên lịch bữa ăn ngon cho gia đình',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    _open(MealSuggestionsPage(access: widget.access)),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Gợi ý món ăn'),
              ),
              OutlinedButton.icon(
                onPressed: loading ? null : () => _range(query),
                icon: const Icon(Icons.date_range),
                label: Text('${query.from} → ${query.to}'),
              ),
              TextButton(
                onPressed: loading
                    ? null
                    : () => context.read<MealPlansCubit>().load(
                        query: MealPlanQuery.thisWeek(DateTime.now()),
                      ),
                child: const Text('Tuần này'),
              ),
              DropdownButton<MealPlanStatus>(
                value: query.status,
                isExpanded: true,
                hint: const Text('Tất cả trạng thái'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Tất cả trạng thái'),
                  ),
                  ...MealPlanStatus.values.map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(mealPlanStatusLabel(status)),
                    ),
                  ),
                ],
                onChanged: (status) => context.read<MealPlansCubit>().load(
                  query: MealPlanQuery(
                    from: query.from,
                    to: query.to,
                    status: status,
                  ),
                ),
              ),
              if (loading) const LinearProgressIndicator(),
              if (state.failure != null)
                MealErrorPanel(
                  failure: state.failure!,
                  onRetry: () => context.read<MealPlansCubit>().load(),
                ),
              if (state.status == MealLoadStatus.empty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Chưa có kế hoạch trong khoảng ngày này.'),
                ),
              for (final plan in page?.items ?? <MealPlan>[])
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE7F1E5),
                      foregroundColor: const Color(0xFF176044),
                      child: const Icon(Icons.restaurant_menu_outlined),
                    ),
                    title: Text(
                      '${mealPeriodLabel(plan.mealPeriod)} · ${plan.plannedDate}',
                    ),
                    subtitle: Text(
                      '${mealPlanStatusLabel(plan.status)} · ${plan.items.length} món',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(
                      MealPlanDetailPage(
                        id: plan.id,
                        access: widget.access,
                        onInventoryChanged: widget.onInventoryChanged,
                      ),
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Trang trước',
                    onPressed: loading || query.page <= 1
                        ? null
                        : () => context.read<MealPlansCubit>().goToPage(
                            query.page - 1,
                          ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Text(
                      'Trang ${query.page}${page == null ? '' : ' · ${page.total} kế hoạch'}',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Trang sau',
                    onPressed: loading || page?.hasNextPage != true
                        ? null
                        : () => context.read<MealPlansCubit>().goToPage(
                            query.page + 1,
                          ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 90),
            ],
          ),
        ),
      );
    },
  );
}
