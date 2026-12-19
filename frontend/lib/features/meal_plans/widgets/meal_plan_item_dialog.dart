import 'package:flutter/material.dart';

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
  late CatalogUnit? _unit = widget.initial?.unit;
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

  Future<void> _pickUnit() async {
    final unit = await showCatalogUnitPicker(context);
    if (mounted && unit != null) setState(() => _unit = unit);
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

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.isRecipe ? 'Món từ công thức' : 'Món từ thực phẩm'),
    content: SizedBox(
      width: 460,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isRecipe) ...[
              OutlinedButton(
                onPressed: _pickRecipe,
                child: Text(_recipe?.name ?? 'Chọn công thức'),
              ),
              if (_recipe != null)
                Text(
                  _recipe!.servings == null
                      ? 'Công thức chưa có khẩu phần gốc; để trống khẩu phần để dùng lượng nguyên liệu gốc.'
                      : 'Khẩu phần gốc: ${_recipe!.servings}',
                ),
              TextFormField(
                controller: _servings,
                decoration: const InputDecoration(
                  labelText: 'Khẩu phần món (tùy chọn)',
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
              const Text(
                'Để trống để dùng lượng gốc. Nếu nhập khẩu phần, hệ thống tính nguyên liệu khi hoàn tất bữa ăn.',
              ),
            ] else ...[
              OutlinedButton(
                onPressed: _pickFood,
                child: Text(_food?.name ?? 'Chọn thực phẩm'),
              ),
              OutlinedButton(
                onPressed: _pickUnit,
                child: Text(
                  _unit == null
                      ? 'Chọn đơn vị'
                      : 'Đơn vị: ${_unit!.name} (${_unit!.abbreviation})',
                ),
              ),
              TextFormField(
                controller: _quantity,
                decoration: const InputDecoration(labelText: 'Số lượng món'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) =>
                    validateRecipeDecimal(value, required: true),
              ),
              const Text(
                'Dùng số lượng theo đơn vị đã chọn; không tự quy đổi.',
              ),
            ],
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Ghi chú món'),
              maxLength: 1000,
              minLines: 1,
              maxLines: 3,
              validator: (value) => (value?.trim().length ?? 0) > 1000
                  ? 'Tối đa 1000 ký tự.'
                  : null,
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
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
