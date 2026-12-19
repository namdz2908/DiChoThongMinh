import 'package:flutter/material.dart';

import '../../catalog/catalog.dart';
import '../fridge_models.dart';

Future<FridgeQuery?> showFridgeFilters(
  BuildContext context,
  FridgeQuery query,
  String groupId,
) => showDialog<FridgeQuery>(
  context: context,
  builder: (_) => _Filters(query: query, groupId: groupId),
);

class _Filters extends StatefulWidget {
  const _Filters({required this.query, required this.groupId});
  final FridgeQuery query;
  final String groupId;
  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _location;
  late final TextEditingController _days;
  late FridgeExpiryStatus? _status;
  late String? _categoryId;
  String? _categoryName;
  late bool _includeEmpty;
  late String _sortBy;
  late String _sortOrder;
  @override
  void initState() {
    super.initState();
    _location = TextEditingController(text: widget.query.storageLocation);
    _days = TextEditingController(
      text: widget.query.expiringWithinDays.toString(),
    );
    _status = widget.query.status;
    _categoryId = widget.query.categoryId;
    _includeEmpty = widget.query.includeEmpty;
    _sortBy = widget.query.sortBy;
    _sortOrder = widget.query.sortOrder;
  }

  @override
  void dispose() {
    _location.dispose();
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Lọc tủ lạnh'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<FridgeExpiryStatus>(
                initialValue: _status,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Trạng thái hạn dùng',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Tất cả')),
                  for (final status in FridgeExpiryStatus.values)
                    DropdownMenuItem(
                      value: status,
                      child: Text(expiryLabel(status)),
                    ),
                ],
                onChanged: (value) => setState(() => _status = value),
              ),
              TextFormField(
                controller: _location,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Vị trí bảo quản'),
              ),
              TextFormField(
                controller: _days,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Ngưỡng sắp hết hạn (0–60 ngày)',
                ),
                validator: (value) {
                  final days = int.tryParse(value ?? '');
                  return days == null || days < 0 || days > 60
                      ? 'Nhập từ 0 đến 60.'
                      : null;
                },
              ),
              OutlinedButton(
                onPressed: () async {
                  final category = await showCatalogCategoryPicker(
                    context,
                    groupId: widget.groupId,
                  );
                  if (mounted && category != null) {
                    setState(() {
                      _categoryId = category.id;
                      _categoryName = category.name;
                    });
                  }
                },
                child: Text(
                  _categoryId == null
                      ? 'Chọn danh mục'
                      : _categoryName ?? 'Đổi danh mục đã chọn',
                ),
              ),
              if (_categoryId != null)
                TextButton(
                  onPressed: () => setState(() {
                    _categoryId = null;
                    _categoryName = null;
                  }),
                  child: const Text('Bỏ lọc danh mục'),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _includeEmpty,
                onChanged: (value) => setState(() => _includeEmpty = value),
                title: const Text('Hiện cả lô đã hết'),
              ),
              DropdownButtonFormField<String>(
                initialValue: _sortBy,
                decoration: const InputDecoration(labelText: 'Sắp xếp theo'),
                items: const [
                  DropdownMenuItem(
                    value: 'expiryDate',
                    child: Text('Hạn sử dụng'),
                  ),
                  DropdownMenuItem(value: 'addedAt', child: Text('Ngày thêm')),
                ],
                onChanged: (value) => _sortBy = value!,
              ),
              DropdownButtonFormField<String>(
                initialValue: _sortOrder,
                decoration: const InputDecoration(labelText: 'Thứ tự'),
                items: const [
                  DropdownMenuItem(value: 'asc', child: Text('Tăng dần')),
                  DropdownMenuItem(value: 'desc', child: Text('Giảm dần')),
                ],
                onChanged: (value) => _sortOrder = value!,
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      TextButton(
        onPressed: () =>
            Navigator.pop(context, FridgeQuery(search: widget.query.search)),
        child: const Text('Đặt lại'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            FridgeQuery(
              pageSize: widget.query.pageSize,
              search: widget.query.search,
              categoryId: _categoryId,
              storageLocation: _location.text.trim(),
              status: _status,
              expiringWithinDays: int.parse(_days.text),
              includeEmpty: _includeEmpty,
              sortBy: _sortBy,
              sortOrder: _sortOrder,
            ),
          );
        },
        child: const Text('Áp dụng'),
      ),
    ],
  );
}
