import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../catalog/catalog.dart';
import 'shopping_cubit.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';
import 'widgets/shopping_widgets.dart';

class ShoppingItemFormPage extends StatelessWidget {
  const ShoppingItemFormPage({
    super.key,
    required this.membership,
    required this.list,
    this.item,
  });
  final ShoppingMembership membership;
  final ShoppingList list;
  final ShoppingItem? item;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => ShoppingActionsCubit(
      context.read<ShoppingRepository>(),
      isLeader: membership.isLeader,
    ),
    child: _ItemForm(membership: membership, list: list, item: item),
  );
}

class _ItemForm extends StatefulWidget {
  const _ItemForm({required this.membership, required this.list, this.item});
  final ShoppingMembership membership;
  final ShoppingList list;
  final ShoppingItem? item;
  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _planned;
  late final TextEditingController _estimatedPrice;
  late final TextEditingController _purchased;
  late final TextEditingController _actualPrice;
  late final TextEditingController _note;
  ShoppingFood? _food;
  CatalogUnit? _unit;
  late ShoppingItemStatus _status;
  String? _message;
  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _food = item?.food;
    _unit = item?.unit;
    _status = item?.status ?? ShoppingItemStatus.PENDING;
    _planned = TextEditingController(text: item?.quantityPlanned ?? '');
    _estimatedPrice = TextEditingController(
      text: item?.estimatedUnitPrice ?? '',
    );
    _purchased = TextEditingController(text: item?.quantityPurchased ?? '');
    _actualPrice = TextEditingController(text: item?.actualUnitPrice ?? '');
    _note = TextEditingController(text: item?.note ?? '');
  }

  @override
  void dispose() {
    for (final controller in [
      _planned,
      _estimatedPrice,
      _purchased,
      _actualPrice,
      _note,
    ]) {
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
      _food = ShoppingFood(
        id: food.id,
        name: food.name,
        isActive: food.isActive,
      );
      _unit = food.defaultUnit;
      _message = null;
    });
  }

  Future<void> _pickUnit() async {
    final unit = await showCatalogUnitPicker(context);
    if (mounted && unit != null) setState(() => _unit = unit);
  }

  ShoppingChange<String> _decimalDiff(
    String? before,
    String? after,
    int places,
  ) =>
      before == null && after == null ||
          before != null &&
              after != null &&
              shoppingScaledDecimal(before, places) ==
                  shoppingScaledDecimal(after, places)
      ? const ShoppingChange.unchanged()
      : ShoppingChange.set(after);
  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_food == null || _unit == null || !_food!.isActive) {
      setState(
        () => _message = 'Chọn thực phẩm đang hoạt động và đơn vị từ Catalog.',
      );
      return;
    }
    if (!widget.list.isOpen) {
      setState(() => _message = 'Chỉ sửa được danh sách đang mở.');
      return;
    }
    final actions = context.read<ShoppingActionsCubit>();
    final planned = _planned.text.trim();
    final estimated = shoppingEmptyToNull(_estimatedPrice.text);
    final note = shoppingEmptyToNull(_note.text);
    final purchased = shoppingEmptyToNull(_purchased.text);
    final actual = shoppingEmptyToNull(_actualPrice.text);
    bool saved;
    if (widget.item case final ShoppingItem item) {
      final patch = UpdateShoppingItem(
        foodId: _food!.id == item.food.id ? null : _food!.id,
        unitId: _unit!.id == item.unit.id ? null : _unit!.id,
        productId: _food!.id != item.food.id && item.productId != null
            ? const ShoppingChange.set(null)
            : const ShoppingChange.unchanged(),
        quantityPlanned:
            shoppingScaledDecimal(planned, 3) ==
                shoppingScaledDecimal(item.quantityPlanned, 3)
            ? null
            : planned,
        estimatedUnitPrice: _decimalDiff(item.estimatedUnitPrice, estimated, 2),
        note: shoppingDiff(item.note, note),
        status: _status == item.status ? null : _status,
        quantityPurchased: _status == ShoppingItemStatus.PURCHASED
            ? _decimalDiff(item.quantityPurchased, purchased, 3)
            : const ShoppingChange.unchanged(),
        actualUnitPrice: _status == ShoppingItemStatus.PURCHASED
            ? _decimalDiff(item.actualUnitPrice, actual, 2)
            : const ShoppingChange.unchanged(),
      );
      if (patch.foodId == null &&
          patch.unitId == null &&
          patch.quantityPlanned == null &&
          !patch.estimatedUnitPrice.changed &&
          !patch.note.changed &&
          patch.status == null &&
          !patch.quantityPurchased.changed &&
          !patch.actualUnitPrice.changed) {
        setState(() => _message = 'Chưa có thay đổi để lưu.');
        return;
      }
      if (item.status == ShoppingItemStatus.PURCHASED &&
          _status != ShoppingItemStatus.PURCHASED) {
        final confirmed = await confirmShoppingAction(
          context,
          title: 'Đổi trạng thái mặt hàng?',
          message: 'Số lượng và giá mua thực tế sẽ được xóa khi chuyển về chờ mua hoặc đã hủy.',
          confirmLabel: 'Xác nhận đổi',
        );
        if (!mounted || !confirmed) return;
      }
      saved = await actions.updateItem(widget.list.id, item.id, patch);
    } else {
      saved = await actions.addItem(
        widget.list.id,
        CreateShoppingItem(
          foodId: _food!.id,
          unitId: _unit!.id,
          quantityPlanned: planned,
          estimatedUnitPrice: estimated,
          note: note,
        ),
      );
    }
    if (mounted && saved) Navigator.pop(context, true);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ShoppingActionsCubit, ShoppingActionState>(
    builder: (context, state) {
      final enabled = !state.isSubmitting && widget.list.isOpen;
      return PopScope(
        canPop: !state.isSubmitting,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.item == null ? 'Thêm mặt hàng' : 'Sửa mặt hàng'),
          ),
          body: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.list.isOpen)
                    const Text('Danh sách đã đóng, không thể sửa mặt hàng.'),
                  OutlinedButton.icon(
                    onPressed: enabled ? _pickFood : null,
                    icon: const Icon(Icons.restaurant),
                    label: Text(_food?.name ?? 'Chọn thực phẩm'),
                  ),
                  OutlinedButton.icon(
                    onPressed: enabled && _food != null ? _pickUnit : null,
                    icon: const Icon(Icons.straighten),
                    label: Text(
                      _unit == null
                          ? 'Chọn đơn vị'
                          : '${_unit!.name} (${_unit!.abbreviation})',
                    ),
                  ),
                  const Text('Đổi đơn vị không tự quy đổi số lượng.'),
                  if (_food?.isActive == false)
                    const Text(
                      'Thực phẩm đã ngừng hoạt động. Hãy chọn thực phẩm khác để sửa.',
                    ),
                  if (widget.item?.productId != null)
                    Text(
                      _food?.id != widget.item!.food.id
                          ? 'Đổi thực phẩm sẽ bỏ liên kết sản phẩm đóng gói hiện tại.'
                          : 'Giữ liên kết sản phẩm đóng gói${widget.item!.productBrand == null ? '.' : ': ${widget.item!.productBrand}'}',
                    ),
                  TextFormField(
                    controller: _planned,
                    enabled: enabled,
                    decoration: InputDecoration(
                      labelText: 'Số lượng dự kiến',
                      helperText: _unit?.abbreviation,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) => validateShoppingDecimal(
                      value,
                      money: false,
                      required: true,
                      positive: true,
                    ),
                  ),
                  TextFormField(
                    controller: _estimatedPrice,
                    enabled: enabled,
                    decoration: InputDecoration(
                      labelText: 'Đơn giá dự kiến',
                      helperText: '${widget.list.currency} / đơn vị; tùy chọn.',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) =>
                        validateShoppingDecimal(value, money: true),
                  ),
                  if (widget.item != null) ...[
                    DropdownButtonFormField<ShoppingItemStatus>(
                      initialValue: _status,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Trạng thái mặt hàng',
                      ),
                      items: [
                        for (final status in ShoppingItemStatus.values)
                          DropdownMenuItem(
                            value: status,
                            child: Text(shoppingItemStatusLabel(status)),
                          ),
                      ],
                      onChanged: enabled
                          ? (value) => setState(() => _status = value!)
                          : null,
                    ),
                    if (_status == ShoppingItemStatus.PURCHASED) ...[
                      TextFormField(
                        controller: _purchased,
                        enabled: enabled,
                        decoration: const InputDecoration(
                          labelText: 'Số lượng đã mua',
                          helperText: 'Có thể khác số lượng dự kiến.',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) => validateShoppingDecimal(
                          value,
                          money: false,
                          required: true,
                          positive: true,
                        ),
                      ),
                      TextFormField(
                        controller: _actualPrice,
                        enabled: enabled,
                        decoration: InputDecoration(
                          labelText: 'Đơn giá thực tế',
                          helperText:
                              '${widget.list.currency} / đơn vị; tùy chọn.',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) =>
                            validateShoppingDecimal(value, money: true),
                      ),
                    ],
                  ],
                  TextFormField(
                    controller: _note,
                    enabled: enabled,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú mặt hàng',
                    ),
                  ),
                  if (_message != null)
                    Text(
                      _message!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (state.failure != null)
                    ShoppingErrorPanel(failure: state.failure!),
                  if (state.failure?.kind == ShoppingFailureKind.conflict)
                    const Text(
                      'Quay lại và tải lại danh sách để kiểm tra mặt hàng trùng hoặc trạng thái đã đổi.',
                    ),
                  FilledButton(
                    onPressed:
                        enabled &&
                            state.failure?.kind != ShoppingFailureKind.conflict
                        ? _submit
                        : null,
                    child: Text(
                      state.isSubmitting ? 'Đang lưu...' : 'Lưu mặt hàng',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
