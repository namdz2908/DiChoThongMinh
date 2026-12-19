import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'recipe_cubit.dart';
import 'recipe_form_page.dart';
import 'recipe_instructions.dart';
import 'recipe_models.dart';
import 'recipe_repository.dart';
import 'widgets/recipe_widgets.dart';

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({super.key, required this.id, required this.access});
  final String id;
  final RecipeAccess access;
  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  late final _detail = RecipeDetailCubit(
    context.read<RecipesRepository>(),
    widget.id,
  )..load();
  late final _actions = RecipeActionsCubit(
    context.read<RecipesRepository>(),
    access: widget.access,
  );
  bool _dialogOpen = false;
  @override
  void dispose() {
    _detail.close();
    _actions.close();
    super.dispose();
  }

  Future<void> _edit(Recipe recipe) async {
    await Navigator.push<Recipe>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeFormPage(access: widget.access, initial: recipe),
      ),
    );
    if (mounted) await _detail.load();
  }

  Future<void> _delete(Recipe recipe) async {
    if (_dialogOpen || _actions.state.isSubmitting) return;
    setState(() => _dialogOpen = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Xóa công thức?'),
        content: Text(
          'Xóa “${recipe.name}”? Công thức đang dùng trong kế hoạch bữa ăn sẽ không thể xóa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _dialogOpen = false);
    if (confirmed == true) {
      final deleted = await _actions.remove(recipe);
      if (!mounted) return;
      if (deleted) {
        Navigator.pop(context, true);
        return;
      }
    }
    await _detail.load();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<RecipeDetailCubit, RecipeDetailState>(
    bloc: _detail,
    builder: (context, state) => BlocBuilder<RecipeActionsCubit, RecipeActionState>(
      bloc: _actions,
      builder: (context, action) {
        final recipe = state.data;
        final loading = state.status == RecipeStatus.loading;
        final blocked =
            loading ||
            state.failure != null ||
            action.isSubmitting ||
            _dialogOpen;
        final editable = recipe != null && widget.access.canEdit(recipe);
        return PopScope(
          canPop: !action.isSubmitting,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Chi tiết công thức'),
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
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (loading || action.isSubmitting)
                    const LinearProgressIndicator(),
                  if (state.failure != null)
                    RecipeErrorPanel(
                      failure: state.failure!,
                      onRetry: () => _detail.load(),
                    ),
                  if (action.failure != null)
                    RecipeErrorPanel(failure: action.failure!),
                  if (recipe != null) ...[
                    Text(
                      recipe.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(recipeScopeLabel(recipe.scope)),
                    if (!editable)
                      const Text(
                        'Bạn có thể xem công thức này. Chỉ System Admin được sửa công thức dùng chung.',
                      ),
                    if (recipe.description != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(recipe.description!),
                      ),
                    if (recipe.servings != null)
                      Text('Số khẩu phần: ${recipe.servings}'),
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
                    if (recipe.ingredients.isEmpty)
                      const Text('Chưa có nguyên liệu.'),
                    for (final item in recipe.ingredients)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${item.food.name} · ${item.quantity} ${item.unit.abbreviation}',
                        ),
                        subtitle: item.note == null && item.food.isActive
                            ? null
                            : Text(
                                [
                                  if (!item.food.isActive)
                                    'Thực phẩm đã ngừng sử dụng',
                                  if (item.note != null) item.note!,
                                ].join('\n'),
                              ),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Hướng dẫn nấu',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SelectableText(
                      recipeInstructionsText(recipe.instructionsHtml ?? '')
                              .isEmpty
                          ? 'Chưa có hướng dẫn.'
                          : recipeInstructionsText(recipe.instructionsHtml!),
                    ),
                    if (editable)
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: blocked ? null : () => _edit(recipe),
                            icon: const Icon(Icons.edit),
                            label: const Text('Sửa công thức'),
                          ),
                          OutlinedButton.icon(
                            onPressed: blocked ? null : () => _delete(recipe),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Xóa công thức'),
                          ),
                        ],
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
