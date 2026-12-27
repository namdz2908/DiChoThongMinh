import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'recipe_cubit.dart';
import 'recipe_instructions.dart';
import 'recipe_models.dart';
import 'recipe_repository.dart';
import 'widgets/recipe_ingredient_dialog.dart';
import 'widgets/recipe_widgets.dart';

class RecipeFormPage extends StatefulWidget {
  const RecipeFormPage({super.key, required this.access, this.initial});
  final RecipeAccess access;
  final Recipe? initial;
  @override
  State<RecipeFormPage> createState() => _RecipeFormPageState();
}

class _RecipeFormPageState extends State<RecipeFormPage> {
  final _form = GlobalKey<FormState>();
  late final RecipeActionsCubit _actions;
  @override
  void initState() {
    super.initState();
    _actions = RecipeActionsCubit(
      context.read<RecipesRepository>(),
      access: widget.access,
    );
  }

  late final _name = TextEditingController(text: widget.initial?.name);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _servings = TextEditingController(text: widget.initial?.servings);
  late final _originalInstructions = recipeInstructionsText(
    widget.initial?.instructionsHtml ?? '',
  );
  late final _instructions = TextEditingController(text: _originalInstructions);
  late final _originalIngredients =
      widget.initial?.ingredients
          .map(RecipeIngredientDraft.fromIngredient)
          .toList() ??
      <RecipeIngredientDraft>[];
  late final _ingredients = List<RecipeIngredientDraft>.of(
    _originalIngredients,
  );
  late RecipeScope _scope = widget.initial?.scope ?? RecipeScope.GROUP;
  bool _clearInstructions = false;
  String? _error;
  @override
  void dispose() {
    _actions.close();
    _name.dispose();
    _description.dispose();
    _servings.dispose();
    _instructions.dispose();
    super.dispose();
  }

  void _changeScope(RecipeScope? scope) {
    if (scope == null || scope == _scope) return;
    if (scope == RecipeScope.COMMON &&
        _ingredients.any((item) => item.food.groupId != null)) {
      setState(
        () => _error = 'Bỏ hoặc thay thực phẩm riêng của nhóm trước khi chọn công thức dùng chung.',
      );
      return;
    }
    setState(() {
      _scope = scope;
      _error = null;
    });
  }

  Future<void> _ingredient([int? index]) async {
    final result = await showRecipeIngredientDialog(
      context,
      groupId: _scope == RecipeScope.COMMON ? null : widget.access.groupId,
      usedFoodIds: {
        for (var i = 0; i < _ingredients.length; i++)
          if (i != index) _ingredients[i].food.id,
      },
      initial: index == null ? null : _ingredients[index],
    );
    if (!mounted || result == null) return;
    setState(() {
      if (index == null) {
        _ingredients.add(result);
      } else {
        _ingredients[index] = result;
      }
      _error = null;
    });
  }

  void _move(int from, int to) => setState(() {
    final item = _ingredients.removeAt(from);
    _ingredients.insert(to, item);
  });
  RecipeChange<String> _diff(String? before, String text) =>
      text == (before ?? '')
      ? const RecipeChange.unchanged()
      : RecipeChange.set(recipeEmptyToNull(text));
  Future<void> _save() async {
    if (_actions.state.isSubmitting || !_form.currentState!.validate()) return;
    final initial = widget.initial;
    final ingredientChanged = !sameRecipeIngredients(
      _originalIngredients,
      _ingredients,
    );
    if ((initial == null || ingredientChanged) &&
        _ingredients.any(
          (item) =>
              !item.food.isActive ||
              (item.food.groupId != null &&
                  (_scope == RecipeScope.COMMON ||
                      item.food.groupId != widget.access.groupId)),
        )) {
      setState(
        () => _error = 'Thay hoặc bỏ nguyên liệu đã ngừng sử dụng hay không còn phù hợp phạm vi.',
      );
      return;
    }
    setState(() => _error = null);
    final inputs = [
      for (var i = 0; i < _ingredients.length; i++) _ingredients[i].toInput(i),
    ];
    final instructions =
        _clearInstructions || _instructions.text != _originalInstructions
        ? RecipeChange<String>.set(recipeInstructionsHtml(_instructions.text))
        : const RecipeChange<String>.unchanged();
    bool saved;
    if (initial == null) {
      saved = await _actions.create(
        CreateRecipe(
          name: _name.text.trim(),
          scope: _scope,
          ingredients: inputs,
          description: recipeEmptyToNull(_description.text),
          servings: recipeEmptyToNull(_servings.text),
          instructionsHtml: recipeInstructionsHtml(_instructions.text),
        ),
      );
    } else {
      final patch = UpdateRecipe(
        name: _name.text == initial.name ? null : _name.text.trim(),
        description: _diff(initial.description, _description.text),
        servings: _diff(initial.servings, _servings.text),
        instructionsHtml: instructions,
        ingredients: ingredientChanged ? inputs : null,
      );
      if (patch.name == null &&
          !patch.description.changed &&
          !patch.servings.changed &&
          !patch.instructionsHtml.changed &&
          patch.ingredients == null) {
        Navigator.pop(context);
        return;
      }
      saved = await _actions.update(initial, patch);
    }
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, _actions.state.savedRecipe);
    } else if (_actions.state.failure != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_actions.state.failure!.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initial != null && !widget.access.canEdit(widget.initial!)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Công thức')),
        body: const Center(
          child: Text('Bạn không có quyền sửa công thức này.'),
        ),
      );
    }
    final theme = Theme.of(context);
    return BlocBuilder<RecipeActionsCubit, RecipeActionState>(
      bloc: _actions,
      builder: (context, state) {
        final busy = state.isSubmitting;
        return PopScope(
          canPop: !busy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                widget.initial == null ? 'Tạo công thức' : 'Sửa công thức',
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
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
                            const SizedBox(height: 12),
                          ],
                          if (state.failure != null) ...[
                            RecipeErrorPanel(failure: state.failure!),
                            const SizedBox(height: 12),
                          ],
                          if (_error != null) ...[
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
                                _error!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (widget.initial == null &&
                              widget.access.isSystemAdmin) ...[
                            DropdownButtonFormField<RecipeScope>(
                              initialValue: _scope,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Phạm vi công thức',
                              ),
                              items: RecipeScope.values
                                  .map(
                                    (scope) => DropdownMenuItem(
                                      value: scope,
                                      child: Text(recipeScopeLabel(scope)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: busy ? null : _changeScope,
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: const ShapeDecoration(
                                  color: AppColors.leaf,
                                  shape: StadiumBorder(),
                                ),
                                child: Text(
                                  'Phạm vi: ${recipeScopeLabel(_scope)}',
                                  style: const TextStyle(
                                    color: AppColors.forest,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          TextFormField(
                            controller: _name,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Tên công thức',
                              hintText: 'VD: Cơm trứng cà rốt',
                            ),
                            maxLength: 160,
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Nhập tên công thức.'
                                : value.trim().length > 160
                                ? 'Tối đa 160 ký tự.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _description,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Mô tả',
                              hintText: 'Mô tả ngắn về món ăn...',
                            ),
                            maxLength: 4000,
                            minLines: 2,
                            maxLines: 4,
                            validator: (value) => (value?.length ?? 0) > 4000
                                ? 'Tối đa 4000 ký tự.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _servings,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Số khẩu phần (tùy chọn)',
                              hintText: 'VD: 2 hoặc 4',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) =>
                                validateRecipeDecimal(value, servings: true),
                          ),
                          const SizedBox(height: 24),
                          const Divider(height: 1),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Nguyên liệu',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: ShapeDecoration(
                                  color: _ingredients.isEmpty
                                      ? AppColors.border.withValues(alpha: 0.7)
                                      : AppColors.leaf,
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  '${_ingredients.length} món',
                                  style: TextStyle(
                                    color: _ingredients.isEmpty
                                        ? AppColors.muted
                                        : AppColors.forest,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_ingredients.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'Chưa có nguyên liệu.',
                                style: TextStyle(color: AppColors.muted),
                              ),
                            ),
                          for (var i = 0; i < _ingredients.length; i++)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  10,
                                  6,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _ingredients[i].food.name,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  color: AppColors.ink,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.amber,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            '${_ingredients[i].quantity} ${_ingredients[i].unit.abbreviation}',
                                            style: const TextStyle(
                                              color: AppColors.amberInk,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!_ingredients[i].food.isActive) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Thực phẩm đã ngừng sử dụng',
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    if (_ingredients[i].note != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        _ingredients[i].note!,
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    const Divider(height: 1),
                                    Row(
                                      children: [
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppColors.forest,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            textStyle: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          onPressed: busy
                                              ? null
                                              : () => _ingredient(i),
                                          child: const Text('Sửa nguyên liệu'),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: 'Đưa lên',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: busy || i == 0
                                              ? null
                                              : () => _move(i, i - 1),
                                          icon: const Icon(
                                            Icons.arrow_upward,
                                            size: 19,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa xuống',
                                          visualDensity: VisualDensity.compact,
                                          onPressed:
                                              busy ||
                                                  i == _ingredients.length - 1
                                              ? null
                                              : () => _move(i, i + 1),
                                          icon: const Icon(
                                            Icons.arrow_downward,
                                            size: 19,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Bỏ nguyên liệu',
                                          visualDensity: VisualDensity.compact,
                                          color: theme.colorScheme.error,
                                          onPressed: busy
                                              ? null
                                              : () => setState(
                                                  () =>
                                                      _ingredients.removeAt(i),
                                                ),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 19,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.forest,
                              side: const BorderSide(color: AppColors.border),
                              minimumSize: const Size(double.infinity, 46),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: busy ? null : () => _ingredient(),
                            icon: const Icon(Icons.add, size: 19),
                            label: const Text('Thêm nguyên liệu'),
                          ),
                          const SizedBox(height: 24),
                          const Divider(height: 1),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _instructions,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Hướng dẫn nấu',
                              hintText: 'Nhập từng bước chế biến...',
                            ),
                            minLines: 4,
                            maxLines: 12,
                            onChanged: (_) => _clearInstructions = false,
                            validator: (value) =>
                                (widget.initial == null ||
                                        _clearInstructions ||
                                        value != _originalInstructions) &&
                                    (recipeInstructionsHtml(value ?? '')
                                                ?.length ??
                                            0) >
                                        50000
                                ? 'Hướng dẫn quá dài (tối đa 50000 ký tự sau khi lưu).'
                                : null,
                          ),
                          const Padding(
                            padding: EdgeInsets.only(top: 8, left: 4),
                            child: Text(
                              'Hướng dẫn được hiển thị dạng văn bản. Khi sửa hướng dẫn, định dạng cũ được thay bằng văn bản với xuống dòng.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                          if (widget.initial?.instructionsHtml != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: busy
                                    ? null
                                    : () => setState(() {
                                        _instructions.clear();
                                        _clearInstructions = true;
                                      }),
                                child: const Text('Xóa hướng dẫn'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 50),
                              textStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: busy ? null : _save,
                            child: Text(busy ? 'Đang lưu...' : 'Lưu công thức'),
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
