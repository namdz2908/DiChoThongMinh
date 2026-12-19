import 'package:flutter/material.dart';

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
  late CatalogUnit? _unit = widget.initial?.unit;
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

  Future<void> _pickUnit() async {
    final unit = await showCatalogUnitPicker(context);
    if (mounted && unit != null) setState(() => _unit = unit);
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
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(
      widget.initial == null ? 'Thêm nguyên liệu' : 'Sửa nguyên liệu',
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
            const Text('Số lượng dùng theo đơn vị đã chọn; không tự quy đổi.'),
            TextFormField(
              controller: _quantity,
              decoration: const InputDecoration(labelText: 'Số lượng'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) =>
                  validateRecipeDecimal(value, required: true),
            ),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Ghi chú nguyên liệu',
              ),
              maxLength: 200,
              maxLines: 2,
              validator: (value) => (value?.trim().length ?? 0) > 200
                  ? 'Tối đa 200 ký tự.'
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
