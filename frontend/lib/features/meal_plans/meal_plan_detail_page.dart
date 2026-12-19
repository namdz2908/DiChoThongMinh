import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../recipes/recipes.dart';
import 'meal_plan_cubit.dart';
import 'meal_plan_form_page.dart';
import 'meal_plan_models.dart';
import 'meal_plan_repository.dart';
import 'widgets/meal_plan_widgets.dart';

class MealPlanDetailPage extends StatefulWidget {
  const MealPlanDetailPage({
    super.key,
    required this.id,
    required this.access,
    this.onInventoryChanged,
  });
  final String id;
  final MealPlanAccess access;

  /// Invalidate fridge/dashboard after a completion attempt, even an ambiguous timeout.
  final VoidCallback? onInventoryChanged;
  @override
  State<MealPlanDetailPage> createState() => _MealPlanDetailPageState();
}

class _MealPlanDetailPageState extends State<MealPlanDetailPage> {
  late final _detail = MealPlanDetailCubit(
    context.read<MealPlansRepository>(),
    widget.id,
  )..load();
  late final _actions = MealPlanActionsCubit(
    context.read<MealPlansRepository>(),
    access: widget.access,
  );
  bool _dialogOpen = false;
  @override
  void dispose() {
    _detail.close();
    _actions.close();
    super.dispose();
  }

  Future<void> _edit(MealPlan plan) async {
    await Navigator.push<MealPlan>(
      context,
      MaterialPageRoute(
        builder: (_) => MealPlanFormPage(access: widget.access, initial: plan),
      ),
    );
    if (mounted) await _detail.load();
  }

  Future<void> _recipe(Recipe recipe) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailPage(
          id: recipe.id,
          access: RecipeAccess(
            groupId: widget.access.groupId,
            userId: widget.access.userId,
          ),
        ),
      ),
    );
    if (mounted) await _detail.load();
  }

  Future<void> _transition(MealPlan plan, MealPlanStatus next) async {
    if (_dialogOpen ||
        _actions.state.isSubmitting ||
        _detail.state.status == MealLoadStatus.loading ||
        _detail.state.failure != null) {
      return;
    }
    setState(() => _dialogOpen = true);
    final complete = next == MealPlanStatus.COMPLETED;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(complete ? 'Hoàn tất bữa ăn?' : 'Hủy kế hoạch?'),
        content: Text(
          complete
              ? 'Hoàn tất sẽ trừ nguyên liệu còn sử dụng được trong tủ lạnh theo đúng thực phẩm và đơn vị. Món từ công thức dùng lượng nguyên liệu hiện tại và khẩu phần đã chọn. Không thể sửa hoặc hủy bữa ăn sau khi hoàn tất.'
              : 'Kế hoạch đã hủy sẽ không thể sửa hoặc mở lại. Thao tác này không trừ nguyên liệu trong tủ lạnh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(complete ? 'Xác nhận hoàn tất' : 'Xác nhận hủy'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _dialogOpen = false);
    if (confirmed == true) {
      await _actions.transition(plan, next);
      if (!mounted) return;
      if (complete) widget.onInventoryChanged?.call();
    }
    // Never resend a status mutation: the first request may already have succeeded.
    await _detail.load();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<MealPlanDetailCubit, MealPlanDetailState>(
    bloc: _detail,
    builder: (context, state) => BlocBuilder<MealPlanActionsCubit, MealActionState>(
      bloc: _actions,
      builder: (context, action) {
        final plan = state.data;
        final loading = state.status == MealLoadStatus.loading;
        final blocked =
            loading ||
            state.failure != null ||
            action.isSubmitting ||
            _dialogOpen;
        final editable = plan != null && widget.access.canChange(plan);
        return PopScope(
          canPop: !action.isSubmitting,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Chi tiết bữa ăn'),
              actions: [
                IconButton(
                  tooltip: 'Tải lại',
                  onPressed: blocked ? null : () => _detail.load(),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            body: RefreshIndicator(
              onRefresh: () async {
                if (!action.isSubmitting && !_dialogOpen) await _detail.load();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (loading || action.isSubmitting)
                    const LinearProgressIndicator(),
                  if (state.failure != null)
                    MealErrorPanel(
                      failure: state.failure!,
                      onRetry: () => _detail.load(),
                    ),
                  if (action.failure != null)
                    MealErrorPanel(failure: action.failure!),
                  if (plan != null) ...[
                    Text(
                      '${mealPeriodLabel(plan.mealPeriod)} · ${plan.plannedDate}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(mealPlanStatusLabel(plan.status)),
                    if (plan.note != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(plan.note!),
                      ),
                    if (plan.items.isEmpty)
                      const Text('Chưa có món trong kế hoạch.'),
                    for (final item in plan.items)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                item.draft.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(mealItemAmount(item.draft)),
                              if (item.draft.note != null)
                                Text(item.draft.note!),
                              if (item.draft.food?.isActive == false)
                                const Text('Thực phẩm đã ngừng sử dụng'),
                              if (item.draft.recipe != null) ...[
                                const Text(
                                  'Nguyên liệu được lấy theo công thức hiện tại khi hoàn tất.',
                                ),
                                if (item.draft.servings != null &&
                                    item.draft.recipe!.servings == null)
                                  const Text(
                                    'Công thức chưa có khẩu phần gốc. Cần cập nhật trước khi hoàn tất với khẩu phần tùy chỉnh.',
                                  ),
                                TextButton(
                                  onPressed: blocked
                                      ? null
                                      : () => _recipe(item.draft.recipe!),
                                  child: const Text('Xem công thức'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (editable)
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: blocked ? null : () => _edit(plan),
                            icon: const Icon(Icons.edit),
                            label: const Text('Sửa kế hoạch'),
                          ),
                          FilledButton.icon(
                            onPressed: blocked
                                ? null
                                : () => _transition(
                                    plan,
                                    MealPlanStatus.COMPLETED,
                                  ),
                            icon: const Icon(Icons.check),
                            label: const Text('Hoàn tất bữa ăn'),
                          ),
                          TextButton(
                            onPressed: blocked
                                ? null
                                : () => _transition(
                                    plan,
                                    MealPlanStatus.CANCELLED,
                                  ),
                            child: const Text('Hủy kế hoạch'),
                          ),
                        ],
                      )
                    else if (plan.status != MealPlanStatus.PLANNED)
                      const Text(
                        'Bữa ăn đã kết thúc; không thể sửa hoặc chuyển trạng thái.',
                      ),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
