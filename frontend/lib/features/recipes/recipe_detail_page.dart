import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
        final instructions = recipe == null
            ? ''
            : recipeInstructionsText(recipe.instructionsHtml ?? '');
        final theme = Theme.of(context);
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                physics: const AlwaysScrollableScrollPhysics(),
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
                          RecipeErrorPanel(
                            failure: state.failure!,
                            onRetry: () => _detail.load(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (action.failure != null) ...[
                          RecipeErrorPanel(failure: action.failure!),
                          const SizedBox(height: 12),
                        ],
                        if (recipe != null) ...[
                          _RecipeHeroHeader(recipe: recipe),
                          if (!editable) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              decoration: const BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: AppColors.muted,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: EdgeInsets.only(top: 1),
                                    child: Icon(
                                      Icons.lock_outline_rounded,
                                      size: 16,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Bạn có thể xem công thức này. Chỉ System Admin được sửa công thức dùng chung.',
                                      style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (recipe.description != null) ...[
                            const SizedBox(height: 14),
                            _RecipeDescriptionCard(
                              description: recipe.description!,
                            ),
                          ],
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              const Icon(
                                Icons.eco_outlined,
                                size: 20,
                                color: AppColors.forest,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Nguyên liệu',
                                  style: theme.textTheme.titleMedium?.copyWith(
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
                                decoration: const ShapeDecoration(
                                  color: AppColors.leaf,
                                  shape: StadiumBorder(),
                                ),
                                child: Text(
                                  '${recipe.ingredients.length} món',
                                  style: const TextStyle(
                                    color: AppColors.forest,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (recipe.ingredients.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Text(
                                'Chưa có nguyên liệu.',
                                style: TextStyle(color: AppColors.muted),
                              ),
                            )
                          else
                            Card(
                              child: Column(
                                children: [
                                  for (
                                    var i = 0;
                                    i < recipe.ingredients.length;
                                    i++
                                  ) ...[
                                    if (i > 0)
                                      const Divider(
                                        height: 1,
                                        indent: 16,
                                        endIndent: 16,
                                      ),
                                    _IngredientDetailRow(
                                      item: recipe.ingredients[i],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              const Icon(
                                Icons.menu_book_outlined,
                                size: 20,
                                color: AppColors.forest,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Hướng dẫn nấu',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: SelectableText(
                                instructions.isEmpty
                                    ? 'Chưa có hướng dẫn.'
                                    : instructions,
                                style: TextStyle(
                                  color: instructions.isEmpty
                                      ? AppColors.muted
                                      : AppColors.ink,
                                  fontStyle: instructions.isEmpty
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ),
                          if (editable) ...[
                            const SizedBox(height: 20),
                            _RecipeActionBar(
                              onEdit: blocked ? null : () => _edit(recipe),
                              onDelete: blocked ? null : () => _delete(recipe),
                            ),
                          ],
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

class _RecipeHeroHeader extends StatelessWidget {
  const _RecipeHeroHeader({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.leaf,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.forest.withValues(alpha: 0.12)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: const Color(0xFFD7E9D1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.restaurant_menu_rounded,
            color: AppColors.forest,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                recipe.name,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: AppColors.forestDeep,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.18,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: const ShapeDecoration(
                      color: Colors.white,
                      shape: StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.eco_outlined,
                          size: 14,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${recipe.ingredients.length} nguyên liệu',
                          style: const TextStyle(
                            color: AppColors.forest,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (recipe.servings != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.amber,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people_alt_outlined,
                            size: 14,
                            color: AppColors.amberInk,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${recipe.servings} khẩu phần',
                            style: const TextStyle(
                              color: AppColors.amberInk,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RecipeDescriptionCard extends StatelessWidget {
  const _RecipeDescriptionCard({required this.description});

  final String description;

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
                'Mô tả',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(color: AppColors.ink, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _IngredientDetailRow extends StatelessWidget {
  const _IngredientDetailRow({required this.item});

  final RecipeIngredient item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.leaf,
                foregroundColor: AppColors.forest,
                child: Icon(Icons.eco_outlined, size: 15),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.food.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.amber,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${item.quantity} ${item.unit.abbreviation}',
                  style: const TextStyle(
                    color: AppColors.amberInk,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (!item.food.isActive) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Text(
                'Thực phẩm đã ngừng sử dụng',
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (item.note != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Text(
                item.note!,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecipeActionBar extends StatelessWidget {
  const _RecipeActionBar({required this.onEdit, required this.onDelete});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 14);
    final editBtn = FilledButton.icon(
      style: FilledButton.styleFrom(
        shape: shape,
        padding: padding,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      onPressed: onEdit,
      icon: const Icon(Icons.edit_outlined, size: 18),
      label: const Text(
        'Sửa công thức',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final deleteBtn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: error,
        backgroundColor: error.withValues(alpha: 0.05),
        side: BorderSide(color: error.withValues(alpha: 0.35)),
        shape: shape,
        padding: padding,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      onPressed: onDelete,
      icon: const Icon(Icons.delete_outline_rounded, size: 18),
      label: const Text(
        'Xóa công thức',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 310) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              editBtn,
              const SizedBox(height: 10),
              deleteBtn,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: editBtn),
            const SizedBox(width: 12),
            Expanded(child: deleteBtn),
          ],
        );
      },
    );
  }
}
