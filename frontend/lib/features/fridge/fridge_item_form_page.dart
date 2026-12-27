import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
          final theme = Theme.of(context);
          const helperStyle = TextStyle(color: AppColors.muted, fontSize: 12.5);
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
                            Row(
                              children: [
                                const Icon(
                                  Icons.eco_outlined,
                                  size: 19,
                                  color: AppColors.forest,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Thông tin thực phẩm',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (editing)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.leaf,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const CircleAvatar(
                                      radius: 18,
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppColors.forest,
                                      child: Icon(Icons.restaurant, size: 18),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.item!.food.name,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  color: AppColors.ink,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Thực phẩm đang chỉnh sửa',
                                            style: TextStyle(
                                              color: AppColors.forest,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: _food != null
                                      ? AppColors.leaf
                                      : Colors.white,
                                  foregroundColor: _food != null
                                      ? AppColors.ink
                                      : AppColors.forest,
                                  side: BorderSide(
                                    color: _food != null
                                        ? AppColors.forest.withValues(
                                            alpha: 0.45,
                                          )
                                        : AppColors.forest.withValues(
                                            alpha: 0.35,
                                          ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                ),
                                onPressed: state.isSubmitting
                                    ? null
                                    : _pickFood,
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
                            const SizedBox(height: 18),
                            UnitInputField(
                              value: _unit,
                              enabled: !state.isSubmitting,
                              onChanged: (unit) => setState(() {
                                _unit = unit;
                                _selectionError = null;
                              }),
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
                                      style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_selectionError != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  8,
                                  12,
                                  8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: theme.colorScheme.error,
                                      width: 3,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _selectionError!,
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _quantity,
                              enabled: !state.isSubmitting,
                              decoration: const InputDecoration(
                                labelText: 'Số lượng',
                                hintText: 'VD: 1.25',
                                helperText: 'Ví dụ: 1.25 (dùng dấu chấm).',
                                helperStyle: helperStyle,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) => validateFridgeQuantity(
                                value,
                                allowZero: editing,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const Divider(height: 1),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                const Icon(
                                  Icons.kitchen_outlined,
                                  size: 19,
                                  color: AppColors.forest,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Bảo quản & ghi chú',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _expiry,
                              enabled: !state.isSubmitting,
                              decoration: InputDecoration(
                                labelText: 'Hạn dùng (YYYY-MM-DD)',
                                hintText: 'VD: 2026-12-31',
                                helperText: 'Để trống nếu không có hạn dùng.',
                                helperStyle: helperStyle,
                                suffixIcon: IconButton(
                                  tooltip: 'Chọn ngày',
                                  onPressed: state.isSubmitting
                                      ? null
                                      : _pickDate,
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
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _location,
                              enabled: !state.isSubmitting,
                              maxLength: 80,
                              decoration: const InputDecoration(
                                labelText: 'Vị trí bảo quản',
                                hintText: 'VD: Ngăn mát, Ngăn rau, Ngăn đá...',
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _note,
                              enabled: !state.isSubmitting,
                              maxLength: 1000,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                labelText: 'Ghi chú',
                                hintText: 'VD: Đã sơ chế, ưu tiên dùng sớm...',
                              ),
                            ),
                            if (state.failure != null) ...[
                              const SizedBox(height: 12),
                              FridgeErrorPanel(failure: state.failure!),
                            ],
                            if (state.failure?.kind ==
                                FridgeFailureKind.conflict) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Quay lại chi tiết và tải lại trước khi sửa tiếp.',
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
                                  state.isSubmitting ||
                                      state.failure?.kind ==
                                          FridgeFailureKind.conflict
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
                  ),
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
    builder: (context, state) {
      final theme = Theme.of(context);
      return PopScope(
        canPop: !state.isSubmitting,
        child: Scaffold(
          appBar: AppBar(title: const Text('Nhập nhiều thực phẩm')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.playlist_add_check_rounded,
                          size: 20,
                          color: AppColors.forest,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Phiếu nhập hàng loạt',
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
                          decoration: ShapeDecoration(
                            color: _drafts.isEmpty
                                ? AppColors.border.withValues(alpha: 0.7)
                                : AppColors.leaf,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            '${_drafts.length}/100 lô',
                            style: TextStyle(
                              color: _drafts.isEmpty
                                  ? AppColors.muted
                                  : AppColors.forest,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 15,
                            color: AppColors.muted,
                          ),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Nhập từ 1 đến 100 lô trong một lần gửi. Nếu có lô không hợp lệ, toàn bộ phiếu sẽ không được lưu.',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    if (_drafts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 28,
                        ),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: AppColors.leaf,
                              foregroundColor: AppColors.forest,
                              child: Icon(Icons.inventory_2_outlined, size: 24),
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Chưa có lô nào trong phiếu.',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      const SizedBox(height: 8),
                      for (final (index, draft) in _drafts.indexed) ...[
                        if (index > 0) const Divider(height: 1, indent: 56),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          leading: const CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.leaf,
                            foregroundColor: AppColors.forest,
                            child: Icon(Icons.eco_outlined, size: 19),
                          ),
                          title: Text(
                            draft.food.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${draft.item.quantity} ${draft.unit.abbreviation} · ${draft.item.expiryDate ?? 'Không hạn dùng'}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Bỏ khỏi phiếu',
                            color: theme.colorScheme.error,
                            onPressed: state.isSubmitting
                                ? null
                                : () => setState(() => _drafts.removeAt(index)),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.forest,
                        side: const BorderSide(color: AppColors.border),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(double.infinity, 48),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: state.isSubmitting || _drafts.length >= 100
                          ? null
                          : _add,
                      icon: const Icon(Icons.add, size: 19),
                      label: const Text('Thêm lô'),
                    ),
                    if (state.failure != null) ...[
                      const SizedBox(height: 12),
                      FridgeErrorPanel(failure: state.failure!),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        minimumSize: const Size(double.infinity, 50),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: state.isSubmitting || _drafts.isEmpty
                          ? null
                          : _submit,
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
          ),
        ),
      );
    },
  );
}
