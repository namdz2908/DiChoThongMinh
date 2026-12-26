import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'catalog_cubit.dart';
import 'catalog_models.dart';
import 'catalog_repository.dart';
import 'widgets/catalog_list_view.dart';
import 'widgets/catalog_picker.dart';

/// Requires `RepositoryProvider<CatalogRepository>` above the page.
/// groupId comes from the shared membership state; null lists global data only.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key, this.groupId});

  final String? groupId;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<CatalogRepository>();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Danh mục thực phẩm'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Thực phẩm'),
              Tab(text: 'Danh mục'),
              Tab(text: 'Đơn vị'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            BlocProvider(
              key: ValueKey('foods:$groupId'),
              create: (_) => CatalogCubit<CatalogFood>(
                repository.getFoods,
                query: CatalogQuery(groupId: groupId),
              )..load(),
              child: CatalogListView<CatalogFood>(
                label: 'thực phẩm',
                titleOf: (food) => food.name,
                subtitleOf: (food) =>
                    '${food.category.name} · ${food.defaultUnit.name} (${food.defaultUnit.abbreviation})',
                leadingOf: (food) => CatalogFoodThumbnail(food: food),
                enabled: (food) => food.isActive,
                filter: _CategoryFilter(groupId: groupId),
              ),
            ),
            BlocProvider(
              key: ValueKey('categories:$groupId'),
              create: (_) => CatalogCubit<CatalogCategory>(
                repository.getCategories,
                query: CatalogQuery(groupId: groupId),
              )..load(),
              child: CatalogListView<CatalogCategory>(
                label: 'danh mục',
                titleOf: (category) => category.name,
                subtitleOf: (category) =>
                    category.description ??
                    (category.groupId == null ? 'Dùng chung' : 'Của gia đình'),
              ),
            ),
            BlocProvider(
              create: (_) =>
                  CatalogCubit<CatalogUnit>(repository.getUnits)..load(),
              child: CatalogListView<CatalogUnit>(
                label: 'đơn vị',
                titleOf: (unit) => unit.name,
                subtitleOf: (unit) => unit.abbreviation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryFilter extends StatefulWidget {
  const _CategoryFilter({this.groupId});
  final String? groupId;

  @override
  State<_CategoryFilter> createState() => _CategoryFilterState();
}

class _CategoryFilterState extends State<_CategoryFilter> {
  CatalogCategory? _category;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: _category == null
          ? TextButton.icon(
              icon: const Icon(Icons.filter_list),
              label: const Text('Lọc theo danh mục'),
              onPressed: () async {
                final category = await showCatalogCategoryPicker(
                  context,
                  groupId: widget.groupId,
                );
                if (!mounted || category == null) return;
                setState(() => _category = category);
                if (context.mounted) {
                  context.read<CatalogCubit<CatalogFood>>().filterCategory(
                    category.id,
                  );
                }
              },
            )
          : InputChip(
              label: Text(_category!.name),
              onDeleted: () {
                setState(() => _category = null);
                context.read<CatalogCubit<CatalogFood>>().filterCategory(null);
              },
            ),
    ),
  );
}
