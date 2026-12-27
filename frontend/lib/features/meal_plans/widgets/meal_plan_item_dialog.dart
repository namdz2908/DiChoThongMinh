import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/catalog.dart';
import '../../recipes/recipes.dart';
import '../meal_plan_models.dart';
import 'meal_plan_widgets.dart';

Future<MealPlanItemDraft?> showMealPlanItemDialog(
  BuildContext context, {
  required MealPlanAccess access,
  required bool recipe,
  MealPlanItemDraft? initial,
}) => showDialog<MealPlanItemDraft>(
  context: context,
  builder: (_) =>
      _MealItemDialog(access: access, isRecipe: recipe, initial: initial),
);

class _MealItemDialog extends StatefulWidget {
  const _MealItemDialog({
    required this.access,
    required this.isRecipe,
    this.initial,
  });
  final MealPlanAccess access;
  final bool isRecipe;
  final MealPlanItemDraft? initial;
  @override
  State<_MealItemDialog> createState() => _MealItemDialogState();
}

class _MealItemDialogState extends State<_MealItemDialog> {
  final _form = GlobalKey<FormState>();
  late final _quantity = TextEditingController(text: widget.initial?.quantity);
  late final _servings = TextEditingController(text: widget.initial?.servings);
  late final _note = TextEditingController(text: widget.initial?.note);
  late RecipeFood? _food = widget.initial?.food;
  late UnitMeasure? _unit = widget.initial?.unit;
  late Recipe? _recipe = widget.initial?.recipe;
  String? _error;
  @override
  void dispose() {
    _quantity.dispose();
    _servings.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickFood() async {
    final food = await showCatalogFoodPicker(
      context,
      groupId: widget.access.groupId,
    );
    if (!mounted || food == null) return;
    if (!food.isActive ||
        (food.groupId != null && food.groupId != widget.access.groupId)) {
      setState(() => _error = 'Thực phẩm không còn khả dụng cho nhóm.');
      return;
    }
    setState(() {
      _food = RecipeFood.fromCatalog(food);
      _unit = food.defaultUnit;
      _error = null;
    });
  }

  Future<void> _pickRecipe() async {
    final recipe = await showRecipePicker(context);
    if (!mounted || recipe == null) return;
    if (recipe.groupId != null && recipe.groupId != widget.access.groupId) {
      setState(() => _error = 'Công thức không còn khả dụng cho nhóm.');
      return;
    }
    setState(() {
      _recipe = recipe;
      _error = null;
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final note = mealEmptyToNull(_note.text);
    if (widget.isRecipe) {
      if (_recipe == null) {
        setState(() => _error = 'Chọn một công thức.');
        return;
      }
      Navigator.pop(
        context,
        MealPlanItemDraft.recipe(
          recipe: _recipe!,
          servings: mealEmptyToNull(_servings.text),
          note: note,
        ),
      );
    } else {
      if (_food == null || _unit == null) {
        setState(() => _error = 'Chọn thực phẩm và đơn vị.');
        return;
      }
      final item = MealPlanItemDraft.food(
        food: _food!,
        unit: _unit!,
        quantity: _quantity.text.trim(),
        note: note,
      );
      if (!mealFoodAvailable(item, widget.access.groupId)) {
        setState(
          () => _error =
              'Thay thực phẩm đã ngừng sử dụng hoặc không còn thuộc nhóm.',
        );
        return;
      }
      Navigator.pop(context, item);
    }
  }

  Widget _pickerButton({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      backgroundColor: selected ? AppColors.leaf : Colors.white,
      foregroundColor: selected ? AppColors.ink : AppColors.forest,
      side: BorderSide(
        color: selected
            ? AppColors.forest.withValues(alpha: 0.4)
            : AppColors.forest.withValues(alpha: 0.35),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    onPressed: onPressed,
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.forest),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? AppColors.ink : AppColors.forest,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
      ],
    ),
  );

  Widget _captionText(String text) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 4),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.muted,
        fontSize: 12.5,
        height: 1.4,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.isRecipe ? 'Món từ công thức' : 'Món từ thực phẩm',
            style: theme.textTheme.titleLarge?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.isRecipe
                ? 'Chọn công thức nấu ăn cho bữa này'
                : 'Chọn nguyên liệu và lượng cần dùng',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.muted,
              fontSize: 13,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isRecipe) ...[
                _pickerButton(
                  icon: Icons.menu_book_outlined,
                  label: _recipe?.name ?? 'Chọn công thức',
                  selected: _recipe != null,
                  onPressed: _pickRecipe,
                ),
                if (_recipe != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Text(
                      _recipe!.servings == null
                          ? 'Chưa có khẩu phần gốc — để trống để dùng lượng nguyên liệu gốc.'
                          : 'Khẩu phần gốc: ${_recipe!.servings}',
                      style: const TextStyle(
                        color: AppColors.forest,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _servings,
                  decoration: const InputDecoration(
                    labelText: 'Khẩu phần món (tùy chọn)',
                    hintText: 'VD: 2 hoặc 4',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final error = validateRecipeDecimal(value, servings: true);
                    if (error != null) return error;
                    if ((value?.trim().isNotEmpty ?? false) &&
                        _recipe != null &&
                        _recipe!.servings == null) {
                      return 'Công thức cần có khẩu phần gốc. Để trống hoặc chọn công thức khác.';
                    }
                    return null;
                  },
                ),
                _captionText(
                  'Để trống để dùng lượng gốc; nhập số khẩu phần để tự tính lại khi hoàn tất.',
                ),
              ] else ...[
                _pickerButton(
                  icon: Icons.eco_outlined,
                  label: _food?.name ?? 'Chọn thực phẩm',
                  selected: _food != null,
                  onPressed: _pickFood,
                ),
                const SizedBox(height: 16),
                UnitInputField(
                  value: _unit,
                  onChanged: (unit) => setState(() => _unit = unit),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _quantity,
                  decoration: const InputDecoration(
                    labelText: 'Số lượng món',
                    hintText: 'VD: 0.5 hoặc 2',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) =>
                      validateRecipeDecimal(value, required: true),
                ),
                _captionText('Tính đúng theo đơn vị đã chọn, không tự quy đổi.'),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú món',
                  hintText: 'VD: Luộc mềm, ít muối...',
                ),
                maxLength: 1000,
                minLines: 1,
                maxLines: 3,
                validator: (value) => (value?.trim().length ?? 0) > 1000
                    ? 'Tối đa 1000 ký tự.'
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(onPressed: _save, child: const Text('Xong')),
      ],
    );
  }
}
