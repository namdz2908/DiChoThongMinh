import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'meal_plan_cubit.dart';
import 'meal_plan_models.dart';
import 'meal_plan_repository.dart';
import 'widgets/meal_plan_item_dialog.dart';
import 'widgets/meal_plan_widgets.dart';

class MealPlanFormPage extends StatefulWidget {
  const MealPlanFormPage({
    super.key,
    required this.access,
    this.initial,
    this.initialDate,
  });
  final MealPlanAccess access;
  final MealPlan? initial;
  final String? initialDate;
  @override
  State<MealPlanFormPage> createState() => _MealPlanFormPageState();
}

class _MealPlanFormPageState extends State<MealPlanFormPage> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final MealPlanActionsCubit _actions;
  late final _date = TextEditingController(
    text:
        widget.initial?.plannedDate ??
        widget.initialDate ??
        mealDateText(DateTime.now()),
  );
  late final _note = TextEditingController(text: widget.initial?.note);
  late MealPeriod _period = widget.initial?.mealPeriod ?? MealPeriod.BREAKFAST;
  late final _originalItems =
      widget.initial?.items.map((item) => item.draft).toList() ??
      <MealPlanItemDraft>[];
  late final _items = List<MealPlanItemDraft>.of(_originalItems);
  String? _localError;
  @override
  void initState() {
    super.initState();
    _actions = MealPlanActionsCubit(
      context.read<MealPlansRepository>(),
      access: widget.access,
    );
  }

  @override
  void dispose() {
    _actions.close();
    _scroll.dispose();
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  void _report(String message) {
    setState(() => _localError = message);
    _scrollToError();
  }

  void _scrollToError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _item(bool recipe, [int? index]) async {
    final result = await showMealPlanItemDialog(
      context,
      access: widget.access,
      recipe: recipe,
      initial: index == null ? null : _items[index],
    );
    if (!mounted || result == null) return;
    setState(() {
      if (index == null) {
        _items.add(result);
      } else {
        _items[index] = result;
      }
      _localError = null;
    });
  }

  void _move(int from, int to) => setState(() {
    final item = _items.removeAt(from);
    _items.insert(to, item);
  });
  Future<void> _save() async {
    if (_actions.state.isSubmitting ||
        _actions.state.failure?.requiresReload == true ||
        !_form.currentState!.validate()) {
      return;
    }
    final initial = widget.initial;
    final changedItems = !sameMealItems(_originalItems, _items);
    if ((initial == null || changedItems) &&
        _items.any(
          (item) =>
              !mealFoodAvailable(item, widget.access.groupId) ||
              (item.recipe?.groupId != null &&
                  item.recipe!.groupId != widget.access.groupId),
        )) {
      _report(
        'Thay hoặc bỏ món có thực phẩm/công thức không còn khả dụng cho nhóm.',
      );
      return;
    }
    final inputs = [
      for (var i = 0; i < _items.length; i++) _items[i].toInput(i),
    ];
    setState(() => _localError = null);
    bool saved;
    if (initial == null) {
      saved = await _actions.create(
        CreateMealPlan(
          plannedDate: _date.text.trim(),
          mealPeriod: _period,
          note: mealEmptyToNull(_note.text),
          items: inputs,
        ),
      );
    } else {
      final patch = UpdateMealPlan(
        plannedDate: _date.text.trim() == initial.plannedDate
            ? null
            : _date.text.trim(),
        mealPeriod: _period == initial.mealPeriod ? null : _period,
        note: _note.text == (initial.note ?? '')
            ? const MealPlanChange.unchanged()
            : MealPlanChange.set(mealEmptyToNull(_note.text)),
        items: changedItems ? inputs : null,
      );
      if (patch.plannedDate == null &&
          patch.mealPeriod == null &&
          !patch.note.changed &&
          patch.items == null) {
        Navigator.pop(context);
        return;
      }
      saved = await _actions.update(initial, patch);
    }
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, _actions.state.savedPlan);
    } else if (_actions.state.failure != null) {
      _scrollToError();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initial != null && !widget.access.canChange(widget.initial!)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kế hoạch bữa ăn')),
        body: const Center(
          child: Text(
            'Chỉ kế hoạch đang lên kế hoạch của nhóm hiện tại mới được sửa.',
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return BlocBuilder<MealPlanActionsCubit, MealActionState>(
      bloc: _actions,
      builder: (context, state) {
        final busy = state.isSubmitting;
        return PopScope(
          canPop: !busy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                widget.initial == null
                    ? 'Tạo kế hoạch bữa ăn'
                    : 'Sửa kế hoạch bữa ăn',
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (busy) ...[
                            const LinearProgressIndicator(),
                            const SizedBox(height: 16),
                          ],
                          if (state.failure != null) ...[
                            MealErrorPanel(failure: state.failure!),
                            const SizedBox(height: 12),
                          ],
                          if (state.failure?.requiresReload == true) ...[
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                shape: const StadiumBorder(),
                              ),
                              onPressed: busy
                                  ? null
                                  : () => Navigator.pop(context),
                              child: const Text('Quay lại để tải dữ liệu mới'),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (_localError != null) ...[
                            Container(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: theme.colorScheme.error,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Text(
                                _localError!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          MealDateField(
                            controller: _date,
                            enabled: !busy,
                            onChanged: () {},
                          ),
                          const SizedBox(height: 18),
                          DropdownButtonFormField<MealPeriod>(
                            initialValue: _period,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Bữa ăn',
                            ),
                            items: MealPeriod.values
                                .map(
                                  (period) => DropdownMenuItem(
                                    value: period,
                                    child: Text(mealPeriodLabel(period)),
                                  ),
                                )
                                .toList(),
                            onChanged: busy
                                ? null
                                : (period) {
                                    if (period != null) {
                                      setState(() => _period = period);
                                    }
                                  },
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _note,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Ghi chú kế hoạch',
                              hintText: 'VD: Cả nhà ăn sớm, ít dầu mỡ...',
                            ),
                            maxLength: 2000,
                            minLines: 2,
                            maxLines: 4,
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 2000
                                ? 'Tối đa 2000 ký tự.'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          const Divider(height: 1),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Các món',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: ShapeDecoration(
                                  color: _items.isEmpty
                                      ? AppColors.border.withValues(alpha: 0.6)
                                      : AppColors.leaf,
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  '${_items.length} món',
                                  style: TextStyle(
                                    color: _items.isEmpty
                                        ? AppColors.muted
                                        : AppColors.forest,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (_items.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: Column(
                                children: [
                                  const CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.leaf,
                                    foregroundColor: AppColors.forest,
                                    child: Icon(
                                      Icons.restaurant_outlined,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Chưa có món trong kế hoạch.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.muted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              children: [
                                for (var i = 0; i < _items.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _PlanDraftItemRow(
                                    item: _items[i],
                                    busy: busy,
                                    canMoveUp: i > 0,
                                    canMoveDown: i < _items.length - 1,
                                    onEdit: () =>
                                        _item(_items[i].recipe != null, i),
                                    onMoveUp: () => _move(i, i - 1),
                                    onMoveDown: () => _move(i, i + 1),
                                    onRemove: () =>
                                        setState(() => _items.removeAt(i)),
                                  ),
                                ],
                              ],
                            ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final addFoodButton = OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.forest,
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: busy ? null : () => _item(false),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text(
                                  'Thêm thực phẩm',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                              final addRecipeButton = FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.leaf,
                                  foregroundColor: AppColors.forestDeep,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: busy ? null : () => _item(true),
                                icon: const Icon(Icons.menu_book, size: 18),
                                label: const Text(
                                  'Thêm công thức',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                              if (constraints.maxWidth < 310) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    addFoodButton,
                                    const SizedBox(height: 10),
                                    addRecipeButton,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: addFoodButton),
                                  const SizedBox(width: 12),
                                  Expanded(child: addRecipeButton),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 16,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Lượng nguyên liệu của món từ công thức được tính theo công thức hiện tại khi hoàn tất bữa ăn.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.muted,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              shape: const StadiumBorder(),
                              minimumSize: const Size(double.infinity, 50),
                              textStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed:
                                busy || state.failure?.requiresReload == true
                                ? null
                                : _save,
                            child: Text(busy ? 'Đang lưu...' : 'Lưu kế hoạch'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlanDraftItemRow extends StatelessWidget {
  const _PlanDraftItemRow({
    required this.item,
    required this.busy,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onEdit,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final MealPlanItemDraft item;
  final bool busy;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRecipe = item.recipe != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.leaf,
                foregroundColor: AppColors.forest,
                child: Icon(
                  isRecipe ? Icons.menu_book_outlined : Icons.eco_outlined,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      mealItemAmount(item),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (item.food?.isActive == false) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: ShapeDecoration(
                          color: theme.colorScheme.errorContainer,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          'Thực phẩm đã ngừng sử dụng',
                          style: TextStyle(
                            color: theme.colorScheme.error,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (item.note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.note!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.ink.withValues(alpha: 0.78),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 44),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.forest,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: busy ? null : onEdit,
                child: const Text('Sửa món'),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Đưa lên',
                visualDensity: VisualDensity.compact,
                onPressed: busy || !canMoveUp ? null : onMoveUp,
                icon: const Icon(Icons.arrow_upward, size: 19),
              ),
              IconButton(
                tooltip: 'Đưa xuống',
                visualDensity: VisualDensity.compact,
                onPressed: busy || !canMoveDown ? null : onMoveDown,
                icon: const Icon(Icons.arrow_downward, size: 19),
              ),
              IconButton(
                tooltip: 'Bỏ món',
                visualDensity: VisualDensity.compact,
                color: theme.colorScheme.error,
                onPressed: busy ? null : onRemove,
                icon: const Icon(Icons.delete_outline, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
