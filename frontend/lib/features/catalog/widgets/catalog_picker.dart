import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog_cubit.dart';
import '../catalog_models.dart';
import '../catalog_repository.dart';
import 'catalog_list_view.dart';

Future<CatalogFood?> showCatalogFoodPicker(
  BuildContext context, {
  String? groupId,
  String? categoryId,
}) => _showPicker(
  context,
  title: 'Chọn thực phẩm',
  label: 'thực phẩm',
  load: context.read<CatalogRepository>().getFoods,
  query: CatalogQuery(groupId: groupId, categoryId: categoryId),
  titleOf: (CatalogFood food) => food.name,
  subtitleOf: (food) =>
      '${food.category.name} · ${food.defaultUnit.name} (${food.defaultUnit.abbreviation})',
  enabled: (food) => food.isActive,
);

Future<CatalogCategory?> showCatalogCategoryPicker(
  BuildContext context, {
  String? groupId,
}) => _showPicker(
  context,
  title: 'Chọn danh mục',
  label: 'danh mục',
  load: context.read<CatalogRepository>().getCategories,
  query: CatalogQuery(groupId: groupId),
  titleOf: (CatalogCategory category) => category.name,
  subtitleOf: (category) =>
      category.groupId == null ? 'Dùng chung' : 'Của gia đình',
);

Future<CatalogUnit?> showCatalogUnitPicker(BuildContext context) => _showPicker(
  context,
  title: 'Chọn đơn vị',
  label: 'đơn vị',
  load: context.read<CatalogRepository>().getUnits,
  titleOf: (CatalogUnit unit) => unit.name,
  subtitleOf: (unit) => unit.abbreviation,
);

Future<T?> _showPicker<T>(
  BuildContext context, {
  required String title,
  required String label,
  required Future<PageResult<T>> Function(CatalogQuery) load,
  required String Function(T) titleOf,
  required String Function(T) subtitleOf,
  CatalogQuery query = const CatalogQuery(),
  bool Function(T)? enabled,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
    ),
    child: SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.8,
      child: BlocProvider(
        create: (_) => CatalogCubit<T>(load, query: query)..load(),
        child: Column(
          children: [
            ListTile(
              title: Text(
                title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              trailing: IconButton(
                tooltip: 'Đóng',
                onPressed: () => Navigator.pop(sheetContext),
                icon: const Icon(Icons.close),
              ),
            ),
            Expanded(
              child: CatalogListView<T>(
                label: label,
                titleOf: titleOf,
                subtitleOf: subtitleOf,
                enabled: enabled,
                onSelected: (item) => Navigator.pop(sheetContext, item),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
