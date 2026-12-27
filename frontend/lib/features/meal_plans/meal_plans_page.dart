import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.leaf,
                  foregroundColor: AppColors.forest,
                  child: Icon(Icons.restaurant_menu_rounded, size: 28),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng kế hoạch bữa ăn.',
                  textAlign: TextAlign.center,
                ),
                if (onOpenGroups != null) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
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

  InputDecoration _statusDropdownDecoration() {
    const underline = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.border, width: 1.2),
    );
    return InputDecoration(
      labelText: 'Trạng thái kế hoạch',
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      prefixIcon: const Icon(
        Icons.flag_outlined,
        size: 20,
        color: AppColors.forest,
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      labelStyle: const TextStyle(
        color: AppColors.muted,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: const TextStyle(
        color: AppColors.forest,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
      border: underline,
      enabledBorder: underline,
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.forest, width: 1.8),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<MealPlansCubit, MealPlansState>(
    builder: (context, state) {
      final loading = state.status == MealLoadStatus.loading;
      final query = state.query;
      final page = state.data;
      final plans = page?.items ?? const <MealPlan>[];
      final theme = Theme.of(context);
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
          shape: const StadiumBorder(),
          onPressed: () => _open(MealPlanFormPage(access: widget.access)),
          icon: const Icon(Icons.add),
          label: const Text('Tạo kế hoạch'),
        ),
        body: RefreshIndicator(
          onRefresh: () => context.read<MealPlansCubit>().load(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Lên lịch bữa ăn ngon cho gia đình',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.muted,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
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
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () =>
                            _open(MealSuggestionsPage(access: widget.access)),
                        icon: const Icon(Icons.auto_awesome, size: 19),
                        label: const Text('Gợi ý món ăn'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Khoảng ngày hiển thị',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.forestDeep,
                            side: const BorderSide(color: AppColors.border),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: loading ? null : () => _range(query),
                          icon: const Icon(Icons.date_range, size: 18),
                          label: Text('${query.from} → ${query.to}'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.forest,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: loading
                              ? null
                              : () => context.read<MealPlansCubit>().load(
                                  query: MealPlanQuery.thisWeek(DateTime.now()),
                                ),
                          child: const Text('Tuần này'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<MealPlanStatus>(
                      key: ValueKey(query.status),
                      initialValue: query.status,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.muted,
                      ),
                      decoration: _statusDropdownDecoration(),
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
                      onChanged: (status) =>
                          context.read<MealPlansCubit>().load(
                            query: MealPlanQuery(
                              from: query.from,
                              to: query.to,
                              status: status,
                            ),
                          ),
                    ),
                    const SizedBox(height: 22),
                    const Divider(height: 1),
                    if (loading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (state.failure != null) ...[
                      const SizedBox(height: 12),
                      MealErrorPanel(
                        failure: state.failure!,
                        onRetry: () => context.read<MealPlansCubit>().load(),
                      ),
                    ],
                    if (state.status == MealLoadStatus.empty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 40,
                        ),
                        child: Column(
                          children: [
                            const CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.leaf,
                              foregroundColor: AppColors.forest,
                              child: Icon(
                                Icons.calendar_today_outlined,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Chưa có kế hoạch trong khoảng ngày này.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Nhấn "Tạo kế hoạch" hoặc chọn "Gợi ý món ăn" để lên thực đơn nhanh.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (plans.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (var i = 0; i < plans.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 60),
                        _MealPlanFeedItem(
                          plan: plans[i],
                          onTap: () => _open(
                            MealPlanDetailPage(
                              id: plans[i].id,
                              access: widget.access,
                              onInventoryChanged: widget.onInventoryChanged,
                            ),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Trang trước',
                          style: IconButton.styleFrom(
                            shape: const CircleBorder(),
                          ),
                          onPressed: loading || query.page <= 1
                              ? null
                              : () => context.read<MealPlansCubit>().goToPage(
                                  query.page - 1,
                                ),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: const ShapeDecoration(
                              color: Colors.white,
                              shape: StadiumBorder(
                                side: BorderSide(color: AppColors.border),
                              ),
                            ),
                            child: Text(
                              'Trang ${query.page}${page == null ? '' : ' · ${page.total} kế hoạch'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Trang sau',
                          style: IconButton.styleFrom(
                            shape: const CircleBorder(),
                          ),
                          onPressed: loading || page?.hasNextPage != true
                              ? null
                              : () => context.read<MealPlansCubit>().goToPage(
                                  query.page + 1,
                                ),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MealPlanFeedItem extends StatelessWidget {
  const _MealPlanFeedItem({required this.plan, required this.onTap});

  final MealPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (avatarBg, avatarFg, statusIcon) = switch (plan.status) {
      MealPlanStatus.PLANNED => (
        AppColors.leaf,
        AppColors.forest,
        Icons.restaurant_menu_outlined,
      ),
      MealPlanStatus.COMPLETED => (
        AppColors.forestDeep.withValues(alpha: 0.12),
        AppColors.forestDeep,
        Icons.check_circle_outline_rounded,
      ),
      MealPlanStatus.CANCELLED => (
        AppColors.border,
        AppColors.muted,
        Icons.cancel_outlined,
      ),
    };

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: avatarBg,
        foregroundColor: avatarFg,
        child: Icon(statusIcon, size: 20),
      ),
      title: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          '${mealPeriodLabel(plan.mealPeriod)} · ${plan.plannedDate}',
          style: theme.textTheme.titleSmall?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      subtitle: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: ShapeDecoration(
              color: avatarBg,
              shape: const StadiumBorder(),
            ),
            child: Text(
              mealPlanStatusLabel(plan.status),
              style: TextStyle(
                color: avatarFg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${plan.items.length} món',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
      onTap: onTap,
    );
  }
}
