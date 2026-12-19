import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../recipe_cubit.dart';
import '../recipe_models.dart';
import '../recipe_repository.dart';
import 'recipe_widgets.dart';

/// Reuses the Recipes read flow; selecting never creates or changes a recipe.
Future<Recipe?> showRecipePicker(BuildContext context) =>
    showModalBottomSheet<Recipe>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .8,
          child: const _RecipePicker(),
        ),
      ),
    );

class _RecipePicker extends StatefulWidget {
  const _RecipePicker();
  @override
  State<_RecipePicker> createState() => _RecipePickerState();
}

class _RecipePickerState extends State<_RecipePicker> {
  late final RecipesCubit _cubit;
  final _search = TextEditingController();
  RecipeScope? _scope;
  @override
  void initState() {
    super.initState();
    _cubit = RecipesCubit(context.read<RecipesRepository>())..load();
  }

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  void _filter() => _cubit.load(
    query: RecipeQuery(search: _search.text, scope: _scope),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        title: const Text('Chọn công thức'),
        trailing: IconButton(
          tooltip: 'Đóng',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
      ),
      Expanded(
        child: BlocBuilder<RecipesCubit, RecipesState>(
          bloc: _cubit,
          builder: (context, state) {
            final loading = state.status == RecipeStatus.loading;
            return RefreshIndicator(
              onRefresh: () => _cubit.load(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    controller: _search,
                    maxLength: 160,
                    decoration: InputDecoration(
                      labelText: 'Tìm công thức',
                      suffixIcon: IconButton(
                        tooltip: 'Tìm kiếm',
                        onPressed: _filter,
                        icon: const Icon(Icons.search),
                      ),
                    ),
                    onSubmitted: (_) => _filter(),
                  ),
                  DropdownButton<RecipeScope>(
                    value: _scope,
                    isExpanded: true,
                    hint: const Text('Tất cả phạm vi'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tất cả phạm vi'),
                      ),
                      ...RecipeScope.values.map(
                        (scope) => DropdownMenuItem(
                          value: scope,
                          child: Text(recipeScopeLabel(scope)),
                        ),
                      ),
                    ],
                    onChanged: (scope) {
                      setState(() => _scope = scope);
                      _filter();
                    },
                  ),
                  if (loading) const LinearProgressIndicator(),
                  if (state.failure != null)
                    RecipeErrorPanel(
                      failure: state.failure!,
                      onRetry: () => _cubit.load(),
                    ),
                  if (state.status == RecipeStatus.empty)
                    const Text('Chưa có công thức phù hợp.'),
                  for (final recipe in state.data?.items ?? <Recipe>[])
                    ListTile(
                      title: Text(recipe.name),
                      subtitle: Text(
                        '${recipeScopeLabel(recipe.scope)} · ${recipe.ingredients.length} nguyên liệu${recipe.servings == null ? '' : ' · ${recipe.servings} khẩu phần gốc'}',
                      ),
                      enabled: !loading && state.failure == null,
                      onTap: () => Navigator.pop(context, recipe),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Trang trước',
                        onPressed: loading || state.query.page <= 1
                            ? null
                            : () => _cubit.goToPage(state.query.page - 1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Flexible(child: Text('Trang ${state.query.page}')),
                      IconButton(
                        tooltip: 'Trang sau',
                        onPressed: loading || state.data?.hasNextPage != true
                            ? null
                            : () => _cubit.goToPage(state.query.page + 1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}
