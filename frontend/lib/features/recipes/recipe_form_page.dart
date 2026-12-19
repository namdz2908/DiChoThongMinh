import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (busy) const LinearProgressIndicator(),
                          if (state.failure != null)
                            RecipeErrorPanel(failure: state.failure!),
                          if (_error != null)
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          if (widget.initial == null &&
                              widget.access.isSystemAdmin)
                            DropdownButton<RecipeScope>(
                              value: _scope,
                              isExpanded: true,
                              items: RecipeScope.values
                                  .map(
                                    (scope) => DropdownMenuItem(
                                      value: scope,
                                      child: Text(recipeScopeLabel(scope)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: busy ? null : _changeScope,
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Phạm vi: ${recipeScopeLabel(_scope)}',
                              ),
                            ),
                          TextFormField(
                            controller: _name,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Tên công thức',
                            ),
                            maxLength: 160,
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Nhập tên công thức.'
                                : value.trim().length > 160
                                ? 'Tối đa 160 ký tự.'
                                : null,
                          ),
                          TextFormField(
                            controller: _description,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Mô tả',
                            ),
                            maxLength: 4000,
                            minLines: 2,
                            maxLines: 4,
                            validator: (value) => (value?.length ?? 0) > 4000
                                ? 'Tối đa 4000 ký tự.'
                                : null,
                          ),
                          TextFormField(
                            controller: _servings,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Số khẩu phần (tùy chọn)',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) =>
                                validateRecipeDecimal(value, servings: true),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Nguyên liệu',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (_ingredients.isEmpty)
                            const Text('Chưa có nguyên liệu.'),
                          for (var i = 0; i < _ingredients.length; i++)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      '${_ingredients[i].food.name} · ${_ingredients[i].quantity} ${_ingredients[i].unit.abbreviation}',
                                    ),
                                    if (!_ingredients[i].food.isActive)
                                      const Text('Thực phẩm đã ngừng sử dụng'),
                                    if (_ingredients[i].note != null)
                                      Text(_ingredients[i].note!),
                                    Wrap(
                                      children: [
                                        TextButton(
                                          onPressed: busy
                                              ? null
                                              : () => _ingredient(i),
                                          child: const Text('Sửa nguyên liệu'),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa lên',
                                          onPressed: busy || i == 0
                                              ? null
                                              : () => _move(i, i - 1),
                                          icon: const Icon(Icons.arrow_upward),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa xuống',
                                          onPressed:
                                              busy ||
                                                  i == _ingredients.length - 1
                                              ? null
                                              : () => _move(i, i + 1),
                                          icon: const Icon(
                                            Icons.arrow_downward,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Bỏ nguyên liệu',
                                          onPressed: busy
                                              ? null
                                              : () => setState(
                                                  () =>
                                                      _ingredients.removeAt(i),
                                                ),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => _ingredient(),
                            icon: const Icon(Icons.add),
                            label: const Text('Thêm nguyên liệu'),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _instructions,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Hướng dẫn nấu',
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
                          const Text(
                            'Hướng dẫn được hiển thị dạng văn bản. Khi sửa hướng dẫn, định dạng cũ được thay bằng văn bản với xuống dòng.',
                          ),
                          if (widget.initial?.instructionsHtml != null)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      _instructions.clear();
                                      _clearInstructions = true;
                                    }),
                              child: const Text('Xóa hướng dẫn'),
                            ),
                          const SizedBox(height: 16),
                          FilledButton(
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
