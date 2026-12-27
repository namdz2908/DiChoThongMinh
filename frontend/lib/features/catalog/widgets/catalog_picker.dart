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
  leadingOf: (food) => CatalogFoodThumbnail(food: food),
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

class CatalogFoodThumbnail extends StatefulWidget {
  const CatalogFoodThumbnail({super.key, required this.food});

  final CatalogFood food;

  @override
  State<CatalogFoodThumbnail> createState() => _CatalogFoodThumbnailState();
}

class _CatalogFoodThumbnailState extends State<CatalogFoodThumbnail> {
  late Future<String?> _imageUrl;

  @override
  void initState() {
    super.initState();
    _imageUrl = _loadImageUrl();
  }

  @override
  void didUpdateWidget(CatalogFoodThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.food.id != widget.food.id ||
        oldWidget.food.hasImages != widget.food.hasImages) {
      _imageUrl = _loadImageUrl();
    }
  }

  Future<String?> _loadImageUrl() => widget.food.hasImages
      ? context.read<CatalogRepository>().getPrimaryFoodImageUrl(widget.food.id)
      : Future.value();

  Widget _placeholder(BuildContext context, {bool failed = false}) =>
      ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: Icon(
            failed ? Icons.broken_image_outlined : Icons.restaurant,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 56,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: FutureBuilder<String?>(
        future: _imageUrl,
        builder: (context, snapshot) {
          final url = snapshot.data;
          if (snapshot.hasError) {
            return _placeholder(context, failed: true);
          }
          if (url == null) return _placeholder(context);
          return Image.network(
            url,
            fit: BoxFit.cover,
            semanticLabel: widget.food.name,
            errorBuilder: (context, error, stackTrace) =>
                _placeholder(context, failed: true),
          );
        },
      ),
    ),
  );
}

class UnitInputField extends StatefulWidget {
  const UnitInputField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.label = 'Đơn vị đo',
  });

  final UnitMeasure? value;
  final ValueChanged<UnitMeasure?> onChanged;
  final bool enabled;
  final String label;

  @override
  State<UnitInputField> createState() => _UnitInputFieldState();
}

class _UnitInputFieldState extends State<UnitInputField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value?.name ?? '');
  }

  @override
  void didUpdateWidget(UnitInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final nextValue = widget.value?.name ?? '';
        if (_controller.text != nextValue) _controller.text = nextValue;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateCustom(String value) {
    final trimmed = value.trim();
    widget.onChanged(
      trimmed.isEmpty || trimmed.length > 40
          ? null
          : UnitMeasure.custom(trimmed),
    );
  }

  Future<void> _pickCatalogUnit() async {
    final unit = await showCatalogUnitPicker(context);
    if (!mounted || unit == null) return;
    _controller.text = unit.name;
    widget.onChanged(UnitMeasure.fromCatalog(unit));
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: _controller,
    enabled: widget.enabled,
    maxLength: 40,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: 'Chọn sẵn hoặc tự nhập',
      helperMaxLines: 2,
      suffixIcon: IconButton(
        tooltip: 'Chọn từ danh sách',
        onPressed: widget.enabled ? _pickCatalogUnit : null,
        icon: const Icon(Icons.list_alt),
      ),
    ),
    onChanged: _updateCustom,
  );
}

Future<T?> _showPicker<T>(
  BuildContext context, {
  required String title,
  required String label,
  required Future<PageResult<T>> Function(CatalogQuery) load,
  required String Function(T) titleOf,
  required String Function(T) subtitleOf,
  Widget Function(T)? leadingOf,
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
                leadingOf: leadingOf,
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
