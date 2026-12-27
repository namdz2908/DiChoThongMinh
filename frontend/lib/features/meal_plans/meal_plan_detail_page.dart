import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
    builder: (context, state) =>
        BlocBuilder<MealPlanActionsCubit, MealActionState>(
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
                    if (!action.isSubmitting && !_dialogOpen) {
                      await _detail.load();
                    }
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (loading || action.isSubmitting) ...[
                              const LinearProgressIndicator(),
                              const SizedBox(height: 12),
                            ],
                            if (state.failure != null) ...[
                              MealErrorPanel(
                                failure: state.failure!,
                                onRetry: () => _detail.load(),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (action.failure != null) ...[
                              MealErrorPanel(failure: action.failure!),
                              const SizedBox(height: 12),
                            ],
                            if (plan != null) ...[
                              _PlanHeader(plan: plan),
                              if (plan.note != null) ...[
                                const SizedBox(height: 16),
                                _NoteBlock(note: plan.note!),
                              ],
                              const SizedBox(height: 24),
                              _SectionTitle(count: plan.items.length),
                              const SizedBox(height: 12),
                              if (plan.items.isEmpty)
                                const _EmptyItems()
                              else
                                for (final item in plan.items)
                                  _DishCard(
                                    draft: item.draft,
                                    onOpenRecipe:
                                        item.draft.recipe == null || blocked
                                        ? null
                                        : () => _recipe(item.draft.recipe!),
                                  ),
                              const SizedBox(height: 12),
                              if (editable)
                                _ActionBar(
                                  onEdit: blocked ? null : () => _edit(plan),
                                  onComplete: blocked
                                      ? null
                                      : () => _transition(
                                          plan,
                                          MealPlanStatus.COMPLETED,
                                        ),
                                  onCancel: blocked
                                      ? null
                                      : () => _transition(
                                          plan,
                                          MealPlanStatus.CANCELLED,
                                        ),
                                )
                              else if (plan.status != MealPlanStatus.PLANNED)
                                const _AccentNote(
                                  icon: Icons.lock_outline_rounded,
                                  color: AppColors.muted,
                                  text: 'Bữa ăn đã kết thúc; không thể sửa hoặc chuyển trạng thái.',
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
  );
}

IconData _periodIcon(MealPeriod period) => switch (period) {
  MealPeriod.BREAKFAST => Icons.wb_twilight_rounded,
  MealPeriod.LUNCH => Icons.wb_sunny_outlined,
  MealPeriod.DINNER => Icons.nightlight_outlined,
};

class _PlanHeader extends StatelessWidget {
  const _PlanHeader({required this.plan});
  final MealPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (statusBg, statusFg, statusIcon) = switch (plan.status) {
      MealPlanStatus.PLANNED => (
        AppColors.leaf,
        AppColors.forest,
        Icons.event_available_outlined,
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.leaf,
          foregroundColor: AppColors.forest,
          child: Icon(_periodIcon(plan.mealPeriod), size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mealPeriodLabel(plan.mealPeriod),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    plan.plannedDate,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: ShapeDecoration(
                  color: statusBg,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 14, color: statusFg),
                    const SizedBox(width: 5),
                    Text(
                      mealPlanStatusLabel(plan.status),
                      style: TextStyle(
                        color: statusFg,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoteBlock extends StatelessWidget {
  const _NoteBlock({required this.note});
  final String note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.sticky_note_2_outlined,
          size: 18,
          color: AppColors.amberInk,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ghi chú',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                style: const TextStyle(color: AppColors.ink, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        Icons.restaurant_menu_rounded,
        size: 20,
        color: AppColors.forest,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Các món',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: const ShapeDecoration(
          color: AppColors.leaf,
          shape: StadiumBorder(),
        ),
        child: Text(
          '$count món',
          style: const TextStyle(
            color: AppColors.forest,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _EmptyItems extends StatelessWidget {
  const _EmptyItems();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 20),
    child: Column(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: AppColors.leaf,
          foregroundColor: AppColors.forest,
          child: Icon(Icons.restaurant_outlined, size: 22),
        ),
        SizedBox(height: 10),
        Text(
          'Chưa có món trong kế hoạch.',
          style: TextStyle(color: AppColors.muted),
        ),
      ],
    ),
  );
}

class _DishCard extends StatelessWidget {
  const _DishCard({required this.draft, this.onOpenRecipe});
  final MealPlanItemDraft draft;
  final VoidCallback? onOpenRecipe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRecipe = draft.recipe != null;
    final missingBaseServings =
        isRecipe && draft.servings != null && draft.recipe!.servings == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.leaf,
                  foregroundColor: AppColors.forest,
                  child: Icon(
                    isRecipe ? Icons.menu_book_outlined : Icons.eco_outlined,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Kind label: tiny uppercase overline.
                      Text(
                        isRecipe ? 'MÓN TỪ CÔNG THỨC' : 'MÓN TỪ THỰC PHẨM',
                        style: const TextStyle(
                          color: AppColors.forest,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 3),
                      // Dish name: the primary, boldest text.
                      Text(
                        draft.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Amount: a distinct chip with its own icon.
                      _AmountChip(
                        icon: isRecipe
                            ? Icons.people_alt_outlined
                            : Icons.scale_outlined,
                        text: mealItemAmount(draft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (draft.note != null) ...[
              const SizedBox(height: 12),
              _IconLine(
                icon: Icons.notes_rounded,
                text: draft.note!,
                color: AppColors.ink.withValues(alpha: 0.8),
              ),
            ],
            if (draft.food?.isActive == false) ...[
              const SizedBox(height: 8),
              _IconLine(
                icon: Icons.warning_amber_rounded,
                text: 'Thực phẩm đã ngừng sử dụng',
                color: theme.colorScheme.error,
                bold: true,
              ),
            ],
            if (isRecipe) ...[
              const SizedBox(height: 12),
              const _IconLine(
                icon: Icons.info_outline_rounded,
                text: 'Nguyên liệu được lấy theo công thức hiện tại khi hoàn tất.',
                color: AppColors.muted,
                small: true,
              ),
              if (missingBaseServings) ...[
                const SizedBox(height: 8),
                _IconLine(
                  icon: Icons.warning_amber_rounded,
                  text: 'Công thức chưa có khẩu phần gốc. Cần cập nhật trước khi hoàn tất với khẩu phần tùy chỉnh.',
                  color: theme.colorScheme.error,
                  small: true,
                  bold: true,
                ),
              ],
              const SizedBox(height: 8),
              const Divider(height: 1),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: onOpenRecipe,
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('Xem công thức'),
                ),
              ),
            ] else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.amber,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.amberInk),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.amberInk,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _IconLine extends StatelessWidget {
  const _IconLine({
    required this.icon,
    required this.text,
    required this.color,
    this.small = false,
    this.bold = false,
  });
  final IconData icon;
  final String text;
  final Color color;
  final bool small;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(icon, size: small ? 15 : 17, color: color),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: small ? 12.5 : 14,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            fontStyle: small && !bold ? FontStyle.italic : FontStyle.normal,
            height: 1.4,
          ),
        ),
      ),
    ],
  );
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.onEdit,
    required this.onComplete,
    required this.onCancel,
  });
  final VoidCallback? onEdit;
  final VoidCallback? onComplete;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: shape,
                  padding: padding,
                ),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text(
                  'Sửa kế hoạch',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(shape: shape, padding: padding),
                onPressed: onComplete,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text(
                  'Hoàn tất bữa ăn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: error,
            backgroundColor: error.withValues(alpha: 0.05),
            side: BorderSide(color: error.withValues(alpha: 0.35)),
            shape: shape,
            padding: padding,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          onPressed: onCancel,
          icon: const Icon(Icons.event_busy_outlined, size: 18),
          label: const Text('Hủy kế hoạch'),
        ),
      ],
    );
  }
}

class _AccentNote extends StatelessWidget {
  const _AccentNote({
    required this.icon,
    required this.color,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: color, width: 3)),
    ),
    child: _IconLine(icon: icon, text: text, color: color),
  );
}
