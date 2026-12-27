import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
  UnitMeasure? _unit;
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

  bool _sameUnit(UnitMeasure a, UnitMeasure b) =>
      a.id == b.id && a.customUnit == b.customUnit;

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
        () => _message = 'Chọn thực phẩm đang hoạt động và nhập đơn vị đo.',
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
        unitId: _sameUnit(_unit!, item.unit) ? null : _unit!.id,
        customUnit: _sameUnit(_unit!, item.unit)
            ? const ShoppingChange.unchanged()
            : ShoppingChange.set(_unit!.customUnit),
        unitChanged: !_sameUnit(_unit!, item.unit),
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
          !patch.unitChanged &&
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
          customUnit: _unit!.customUnit,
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
      final theme = Theme.of(context);
      const helperStyle = TextStyle(color: AppColors.muted, fontSize: 12.5);
      return PopScope(
        canPop: !state.isSubmitting,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.item == null ? 'Thêm mặt hàng' : 'Sửa mặt hàng'),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!widget.list.isOpen) ...[
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            decoration: const BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: AppColors.muted,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Danh sách đã đóng, không thể sửa mặt hàng.',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_basket_outlined,
                              size: 19,
                              color: AppColors.forest,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Thực phẩm & số lượng',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _food != null
                                ? AppColors.leaf
                                : Colors.white,
                            foregroundColor: _food != null
                                ? AppColors.ink
                                : AppColors.forest,
                            side: BorderSide(
                              color: AppColors.forest.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          onPressed: enabled ? _pickFood : null,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.restaurant,
                                size: 20,
                                color: AppColors.forest,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _food?.name ?? 'Chọn thực phẩm',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _food != null
                                        ? AppColors.ink
                                        : AppColors.forest,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: AppColors.muted,
                              ),
                            ],
                          ),
                        ),
                        if (_food?.isActive == false) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: theme.colorScheme.error,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Text(
                              'Thực phẩm đã ngừng hoạt động. Hãy chọn thực phẩm khác để sửa.',
                              style: TextStyle(
                                color: theme.colorScheme.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (widget.item?.productId != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            decoration: const BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: AppColors.amberInk,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Text(
                              _food?.id != widget.item!.food.id
                                  ? 'Đổi thực phẩm sẽ bỏ liên kết sản phẩm đóng gói hiện tại.'
                                  : 'Giữ liên kết sản phẩm đóng gói${widget.item!.productBrand == null ? '.' : ': ${widget.item!.productBrand}'}',
                              style: const TextStyle(
                                color: AppColors.amberInk,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        UnitInputField(
                          value: _unit,
                          enabled: enabled,
                          onChanged: (unit) => setState(() => _unit = unit),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 6, left: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 14,
                                  color: AppColors.muted,
                                ),
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Đổi đơn vị không tự quy đổi số lượng.',
                                  style: helperStyle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _planned,
                          enabled: enabled,
                          decoration: InputDecoration(
                            labelText: 'Số lượng dự kiến',
                            hintText: 'VD: 1.5',
                            suffixText: _unit?.abbreviation,
                            suffixStyle: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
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
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _estimatedPrice,
                          enabled: enabled,
                          decoration: InputDecoration(
                            labelText: 'Đơn giá dự kiến',
                            hintText: 'Tùy chọn',
                            suffixText: widget.list.currency,
                            suffixStyle: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (value) =>
                              validateShoppingDecimal(value, money: true),
                        ),
                        const SizedBox(height: 22),
                        const Divider(height: 1),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Icon(
                              Icons.assignment_turned_in_outlined,
                              size: 19,
                              color: AppColors.forest,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.item != null
                                  ? 'Trạng thái & ghi chú'
                                  : 'Ghi chú',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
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
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _purchased,
                              enabled: enabled,
                              decoration: InputDecoration(
                                labelText: 'Số lượng đã mua',
                                hintText: 'VD: 2',
                                suffixText: _unit?.abbreviation,
                                suffixStyle: const TextStyle(
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                                helperText: 'Có thể khác số lượng dự kiến.',
                                helperStyle: helperStyle,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) => validateShoppingDecimal(
                                value,
                                money: false,
                                required: true,
                                positive: true,
                              ),
                            ),
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _actualPrice,
                              enabled: enabled,
                              decoration: InputDecoration(
                                labelText: 'Đơn giá thực tế',
                                hintText: 'Tùy chọn',
                                suffixText: widget.list.currency,
                                suffixStyle: const TextStyle(
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) =>
                                  validateShoppingDecimal(value, money: true),
                            ),
                          ],
                          const SizedBox(height: 18),
                        ],
                        TextFormField(
                          controller: _note,
                          enabled: enabled,
                          maxLength: 1000,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú mặt hàng',
                            hintText: 'VD: Chọn loại tươi, đóng gói nhỏ...',
                          ),
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: theme.colorScheme.error,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Text(
                              _message!,
                              style: TextStyle(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (state.failure != null) ...[
                          const SizedBox(height: 12),
                          ShoppingErrorPanel(failure: state.failure!),
                        ],
                        if (state.failure?.kind ==
                            ShoppingFailureKind.conflict) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Quay lại và tải lại danh sách để kiểm tra mặt hàng trùng hoặc trạng thái đã đổi.',
                            style: TextStyle(
                              color: theme.colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const StadiumBorder(),
                            minimumSize: const Size(double.infinity, 50),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed:
                              enabled &&
                                  state.failure?.kind !=
                                      ShoppingFailureKind.conflict
                              ? _submit
                              : null,
                          child: Text(
                            state.isSubmitting
                                ? 'Đang lưu...'
                                : 'Lưu mặt hàng',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
