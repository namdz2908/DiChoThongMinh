import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'recipe_cubit.dart';
import 'recipe_detail_page.dart';
import 'recipe_form_page.dart';
import 'recipe_models.dart';
import 'recipe_repository.dart';
import 'widgets/recipe_widgets.dart';

class RecipesPage extends StatelessWidget {
  const RecipesPage({super.key, required this.access, this.onOpenGroups});
  final RecipeAccess? access;
  final VoidCallback? onOpenGroups;
  @override
  Widget build(BuildContext context) {
    final member = access;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Công thức')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để sử dụng công thức.',
                ),
                if (onOpenGroups != null)
                  FilledButton(
                    onPressed: onOpenGroups,
                    child: const Text('Mở nhóm gia đình'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return BlocProvider(
      key: ValueKey(
        '${member.groupId}:${member.userId}:${member.isSystemAdmin}',
      ),
      create: (_) => RecipesCubit(context.read<RecipesRepository>())..load(),
      child: _RecipesScreen(access: member),
    );
  }
}

class _RecipesScreen extends StatefulWidget {
  const _RecipesScreen({required this.access});
  final RecipeAccess access;
  @override
  State<_RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<_RecipesScreen> {
  final _search = TextEditingController();
  RecipeScope? _scope;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _filter() => context.read<RecipesCubit>().load(
    query: RecipeQuery(search: _search.text, scope: _scope),
  );
  Future<void> _open(Widget page) async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (!mounted) return;
    if (result is Recipe) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              RecipeDetailPage(id: result.id, access: widget.access),
        ),
      );
    }
    if (mounted) {
      final cubit = context.read<RecipesCubit>();
      await cubit.load(query: cubit.state.query.atPage(1));
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RecipesCubit, RecipesState>(
    builder: (context, state) {
      final loading = state.status == RecipeStatus.loading;
      final page = state.data;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Công thức'),
          actions: [
            IconButton(
              tooltip: 'Tải lại',
              onPressed: loading
                  ? null
                  : () => context.read<RecipesCubit>().load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _open(RecipeFormPage(access: widget.access)),
          icon: const Icon(Icons.add),
          label: const Text('Tạo công thức'),
        ),
        body: RefreshIndicator(
          onRefresh: () => context.read<RecipesCubit>().load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Món ngon bắt đầu từ căn bếp của bạn',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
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
                hint: const Text('Tất cả phạm vi'),
                isExpanded: true,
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
                  onRetry: () => context.read<RecipesCubit>().load(),
                ),
              if (!loading &&
                  state.failure == null &&
                  page?.items.isEmpty == true)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Chưa có công thức phù hợp.'),
                ),
              for (final recipe in page?.items ?? <Recipe>[])
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE7F1E5),
                      foregroundColor: const Color(0xFF176044),
                      child: const Icon(Icons.restaurant_menu_outlined),
                    ),
                    title: Text(recipe.name),
                    subtitle: Text(
                      '${recipeScopeLabel(recipe.scope)} · ${recipe.ingredients.length} nguyên liệu${recipe.servings == null ? '' : ' · ${recipe.servings} khẩu phần'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(
                      RecipeDetailPage(id: recipe.id, access: widget.access),
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Trang trước',
                    onPressed: loading || state.query.page <= 1
                        ? null
                        : () => context.read<RecipesCubit>().goToPage(
                            state.query.page - 1,
                          ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Text(
                      'Trang ${state.query.page}${page == null ? '' : ' · ${page.total} công thức'}',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Trang sau',
                    onPressed: loading || page?.hasNextPage != true
                        ? null
                        : () => context.read<RecipesCubit>().goToPage(
                            state.query.page + 1,
                          ),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 90),
            ],
          ),
        ),
      );
    },
  );
}
