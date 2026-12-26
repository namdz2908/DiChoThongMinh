import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog/catalog.dart';
import 'fridge_cubit.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_widgets.dart';

@immutable
class FridgeDraft {
  const FridgeDraft({
    required this.food,
    required this.unit,
    required this.item,
  });
  final CatalogFood food;
  final UnitMeasure unit;
  final CreateFridgeItem item;
}

/// Returns true after saving, or a FridgeDraft when draftOnly is enabled.
class FridgeItemFormPage extends StatelessWidget {
  const FridgeItemFormPage({
    super.key,
    required this.membership,
    this.item,
    this.draftOnly = false,
  });
  final FridgeMembership membership;
  final FridgeItem? item;
  final bool draftOnly;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => FridgeActionsCubit(context.read<FridgeRepository>()),
    child: _ItemForm(membership: membership, item: item, draftOnly: draftOnly),
  );
}

class _ItemForm extends StatefulWidget {
  const _ItemForm({
    required this.membership,
    required this.item,
    required this.draftOnly,
  });
  final FridgeMembership membership;
  final FridgeItem? item;
  final bool draftOnly;
  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _quantity;
  late final TextEditingController _expiry;
  late final TextEditingController _location;
  late final TextEditingController _note;
  CatalogFood? _food;
  UnitMeasure? _unit;
  String? _selectionError;
  @override
  void initState() {
    super.initState();
    _quantity = TextEditingController(text: widget.item?.quantity ?? '');
    _expiry = TextEditingController(text: widget.item?.expiryDate ?? '');
    _location = TextEditingController(text: widget.item?.storageLocation ?? '');
    _note = TextEditingController(text: widget.item?.note ?? '');
    _unit = widget.item?.unit;
  }

  @override
  void dispose() {
    for (final controller in [_quantity, _expiry, _location, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickFood() async {
    final food = await showCatalogFoodPicker(
      context,
      groupId: widget.membership.groupId,
    );
    if (!mounted || food == null) return;
    setState(() {
      _food = food;
      _unit = food.defaultUnit;
      _selectionError = null;
    });
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: isDateOnly(_expiry.text)
          ? DateTime.parse(_expiry.text)
          : DateTime.now(),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      helpText: 'Chọn hạn dùng',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (date != null && mounted) {
      _expiry.text =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_unit == null || (widget.item == null && _food == null)) {
      setState(() => _selectionError = 'Chọn thực phẩm và nhập đơn vị đo.');
      return;
    }
    final expiry = _expiry.text.trim().isEmpty ? null : _expiry.text.trim();
    final location = _location.text.trim().isEmpty
        ? null
        : _location.text.trim();
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final quantity = _quantity.text.trim();
    final actions = context.read<FridgeActionsCubit>();
    bool success;
    if (widget.item case final FridgeItem original) {
      if (quantityThousandths(quantity) ==
              quantityThousandths(original.quantity) &&
          _sameUnit(_unit!, original.unit) &&
          expiry == original.expiryDate &&
          location == original.storageLocation &&
          note == original.note) {
        setState(() => _selectionError = 'Chưa có thay đổi để lưu.');
        return;
      }
      success = await actions.update(
        original.id,
        UpdateFridgeItem(
          quantity:
              quantityThousandths(quantity) ==
                  quantityThousandths(original.quantity)
              ? null
              : quantity,
          unit: _sameUnit(_unit!, original.unit) ? null : _unit,
          expiryDate: expiry == original.expiryDate
              ? const FridgeChange.unchanged()
              : FridgeChange.set(expiry),
          storageLocation: location == original.storageLocation
              ? const FridgeChange.unchanged()
              : FridgeChange.set(location),
          note: note == original.note
              ? const FridgeChange.unchanged()
              : FridgeChange.set(note),
        ),
      );
    } else {
      final item = CreateFridgeItem(
        foodId: _food!.id,
        unitId: _unit!.id,
        customUnit: _unit!.customUnit,
        quantity: quantity,
        expiryDate: expiry,
        storageLocation: location,
        note: note,
      );
      if (widget.draftOnly) {
        Navigator.pop(
          context,
          FridgeDraft(food: _food!, unit: _unit!, item: item),
        );
        return;
      }
      success = await actions.create(item);
    }
    if (mounted && success) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FridgeActionsCubit, FridgeActionState>(
        builder: (context, state) {
          final editing = widget.item != null;
          return PopScope(
            canPop: !state.isSubmitting,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  editing
                      ? 'Sửa thực phẩm trong tủ'
                      : widget.draftOnly
                      ? 'Thêm lô vào phiếu nhập'
                      : 'Thêm vào tủ lạnh',
                ),
              ),
              body: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (editing)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(widget.item!.food.name),
                      )
                    else ...[
                      OutlinedButton.icon(
                        onPressed: state.isSubmitting ? null : _pickFood,
                        icon: const Icon(Icons.restaurant),
                        label: Text(_food?.name ?? 'Chọn thực phẩm'),
                      ),
                    ],
                    UnitInputField(
                      value: _unit,
                      enabled: !state.isSubmitting,
                      onChanged: (unit) => setState(() {
                        _unit = unit;
                        _selectionError = null;
                      }),
                    ),
                    const Text('Đổi đơn vị không tự quy đổi số lượng.'),
                    if (_selectionError != null)
                      Text(
                        _selectionError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    TextFormField(
                      controller: _quantity,
                      enabled: !state.isSubmitting,
                      decoration: const InputDecoration(
                        labelText: 'Số lượng',
                        helperText: 'Ví dụ 1.25; dùng dấu chấm.',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) =>
                          validateFridgeQuantity(value, allowZero: editing),
                    ),
                    TextFormField(
                      controller: _expiry,
                      enabled: !state.isSubmitting,
                      decoration: InputDecoration(
                        labelText: 'Hạn dùng (YYYY-MM-DD)',
                        helperText: 'Để trống nếu không có hạn dùng.',
                        suffixIcon: IconButton(
                          tooltip: 'Chọn ngày',
                          onPressed: state.isSubmitting ? null : _pickDate,
                          icon: const Icon(Icons.calendar_month),
                        ),
                      ),
                      validator: (value) =>
                          value == null ||
                              value.trim().isEmpty ||
                              isDateOnly(value.trim())
                          ? null
                          : 'Ngày phải hợp lệ và có dạng YYYY-MM-DD.',
                    ),
                    TextFormField(
                      controller: _location,
                      enabled: !state.isSubmitting,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Vị trí bảo quản',
                      ),
                    ),
                    TextFormField(
                      controller: _note,
                      enabled: !state.isSubmitting,
                      maxLength: 1000,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Ghi chú'),
                    ),
                    if (state.failure != null)
                      FridgeErrorPanel(failure: state.failure!),
                    if (state.failure?.kind == FridgeFailureKind.conflict)
                      const Text(
                        'Quay lại chi tiết và tải lại trước khi sửa tiếp.',
                      ),
                    FilledButton(
                      onPressed:
                          state.isSubmitting ||
                              state.failure?.kind == FridgeFailureKind.conflict
                          ? null
                          : _submit,
                      child: Text(
                        state.isSubmitting
                            ? 'Đang lưu...'
                            : widget.draftOnly
                            ? 'Thêm vào phiếu'
                            : 'Lưu',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

bool _sameUnit(UnitMeasure a, UnitMeasure b) =>
    a.id == b.id && a.customUnit == b.customUnit;

class FridgeBulkPage extends StatelessWidget {
  const FridgeBulkPage({super.key, required this.membership});
  final FridgeMembership membership;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => FridgeActionsCubit(context.read<FridgeRepository>()),
    child: _BulkForm(membership: membership),
  );
}

class _BulkForm extends StatefulWidget {
  const _BulkForm({required this.membership});
  final FridgeMembership membership;
  @override
  State<_BulkForm> createState() => _BulkFormState();
}

class _BulkFormState extends State<_BulkForm> {
  final _drafts = <FridgeDraft>[];
  Future<void> _add() async {
    final draft = await Navigator.push<FridgeDraft>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            FridgeItemFormPage(membership: widget.membership, draftOnly: true),
      ),
    );
    if (mounted && draft != null) setState(() => _drafts.add(draft));
  }

  Future<void> _submit() async {
    final success = await context.read<FridgeActionsCubit>().createMany(
      _drafts.map((draft) => draft.item).toList(),
    );
    if (mounted && success) Navigator.pop(context, true);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FridgeActionsCubit, FridgeActionState>(
    builder: (context, state) => PopScope(
      canPop: !state.isSubmitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Nhập nhiều thực phẩm')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Nhập từ 1 đến 100 lô trong một lần gửi. Nếu một lô không hợp lệ, toàn bộ phiếu sẽ không được nhập.',
            ),
            for (final (index, draft) in _drafts.indexed)
              ListTile(
                title: Text(draft.food.name),
                subtitle: Text(
                  '${draft.item.quantity} ${draft.unit.abbreviation} · ${draft.item.expiryDate ?? 'Không hạn dùng'}',
                ),
                trailing: IconButton(
                  tooltip: 'Bỏ khỏi phiếu',
                  onPressed: state.isSubmitting
                      ? null
                      : () => setState(() => _drafts.removeAt(index)),
                  icon: const Icon(Icons.close),
                ),
              ),
            OutlinedButton.icon(
              onPressed: state.isSubmitting || _drafts.length >= 100
                  ? null
                  : _add,
              icon: const Icon(Icons.add),
              label: const Text('Thêm lô'),
            ),
            if (state.failure != null)
              FridgeErrorPanel(failure: state.failure!),
            FilledButton(
              onPressed: state.isSubmitting || _drafts.isEmpty ? null : _submit,
              child: Text(
                state.isSubmitting
                    ? 'Đang nhập...'
                    : 'Nhập ${_drafts.length} lô',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
