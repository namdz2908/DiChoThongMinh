import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/catalog.dart';
import '../recipe_models.dart';
import 'recipe_widgets.dart';

Future<RecipeIngredientDraft?> showRecipeIngredientDialog(
  BuildContext context, {
  required String? groupId,
  required Set<String> usedFoodIds,
  RecipeIngredientDraft? initial,
}) => showDialog<RecipeIngredientDraft>(
  context: context,
  builder: (_) => _IngredientDialog(
    groupId: groupId,
    usedFoodIds: usedFoodIds,
    initial: initial,
  ),
);

class _IngredientDialog extends StatefulWidget {
  const _IngredientDialog({
    required this.groupId,
    required this.usedFoodIds,
    this.initial,
  });
  final String? groupId;
  final Set<String> usedFoodIds;
  final RecipeIngredientDraft? initial;
  @override
  State<_IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends State<_IngredientDialog> {
  final _form = GlobalKey<FormState>();
  late final _quantity = TextEditingController(text: widget.initial?.quantity);
  late final _note = TextEditingController(text: widget.initial?.note);
  late RecipeFood? _food = widget.initial?.food;
  late UnitMeasure? _unit = widget.initial?.unit;
  String? _error;
  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickFood() async {
    final food = await showCatalogFoodPicker(context, groupId: widget.groupId);
    if (!mounted || food == null) return;
    if (widget.usedFoodIds.contains(food.id)) {
      setState(() => _error = 'Thực phẩm này đã có trong công thức.');
      return;
    }
    if (!food.isActive ||
        (food.groupId != null && food.groupId != widget.groupId)) {
      setState(() => _error = 'Thực phẩm không phù hợp với phạm vi công thức.');
      return;
    }
    setState(() {
      _food = RecipeFood.fromCatalog(food);
      _unit = food.defaultUnit;
      _error = null;
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_food == null || _unit == null) {
      setState(() => _error = 'Chọn thực phẩm và đơn vị.');
      return;
    }
    if (!_food!.isActive ||
        (_food!.groupId != null && _food!.groupId != widget.groupId)) {
      setState(
        () => _error =
            'Thay thực phẩm đã ngừng sử dụng hoặc không phù hợp phạm vi.',
      );
      return;
    }
    Navigator.pop(
      context,
      RecipeIngredientDraft(
        food: _food!,
        unit: _unit!,
        quantity: _quantity.text.trim(),
        note: recipeEmptyToNull(_note.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.initial == null ? 'Thêm nguyên liệu' : 'Sửa nguyên liệu',
        style: theme.textTheme.titleLarge?.copyWith(
          color: AppColors.ink,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: _food != null
                      ? AppColors.leaf
                      : Colors.white,
                  foregroundColor: _food != null
                      ? AppColors.ink
                      : AppColors.forest,
                  side: BorderSide(
                    color: AppColors.forest.withValues(alpha: 0.35),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _pickFood,
                child: Text(
                  _food?.name ?? 'Chọn thực phẩm',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 16),
              UnitInputField(
                value: _unit,
                onChanged: (unit) => setState(() => _unit = unit),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _quantity,
                decoration: InputDecoration(
                  labelText: 'Số lượng',
                  hintText: 'VD: 0.5 hoặc 2',
                  suffixText: _unit?.abbreviation,
                  suffixStyle: const TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) =>
                    validateRecipeDecimal(value, required: true),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Tính theo đơn vị đã chọn, không tự quy đổi.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú nguyên liệu',
                  hintText: 'Tùy chọn',
                ),
                maxLength: 200,
                maxLines: 2,
                validator: (value) => (value?.trim().length ?? 0) > 200
                    ? 'Tối đa 200 ký tự.'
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
