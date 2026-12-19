import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../fridge_cubit.dart';
import '../fridge_models.dart';
import '../fridge_repository.dart';
import 'fridge_widgets.dart';

enum FridgeAmountAction { consume, discard, consumeByFood }

Future<bool> showFridgeAmountDialog(
  BuildContext context, {
  required FridgeAmountAction action,
  FridgeItem? item,
  FridgeSummary? summary,
}) async {
  assert(item != null || summary != null);
  final repository = context.read<FridgeRepository>();
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BlocProvider(
          create: (_) => FridgeActionsCubit(repository),
          child: _AmountDialog(action: action, item: item, summary: summary),
        ),
      ) ??
      false;
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.action, this.item, this.summary});
  final FridgeAmountAction action;
  final FridgeItem? item;
  final FridgeSummary? summary;
  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  bool _all = false;
  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final cubit = context.read<FridgeActionsCubit>();
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final success = switch (widget.action) {
      FridgeAmountAction.consume => await cubit.consume(
        widget.item!.id,
        _quantity.text.trim(),
        note: note,
      ),
      FridgeAmountAction.discard => await cubit.discard(
        widget.item!.id,
        quantity: _all ? null : _quantity.text.trim(),
        note: note,
      ),
      FridgeAmountAction.consumeByFood => await cubit.consumeByFood(
        widget.summary!,
        _quantity.text.trim(),
        note: note,
      ),
    };
    if (mounted && success) Navigator.pop(context, true);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FridgeActionsCubit, FridgeActionState>(
    builder: (context, state) {
      final discard = widget.action == FridgeAmountAction.discard;
      final quantity = widget.item?.quantity ?? widget.summary!.totalQuantity;
      final unit = widget.item?.unit ?? widget.summary!.unit;
      return PopScope(
        canPop: !state.isSubmitting,
        child: AlertDialog(
          // Title and content must scroll together when the keyboard leaves
          // little vertical room; actions stay reachable on small web views.
          scrollable: true,
          title: Text(discard ? 'Bỏ thực phẩm' : 'Tiêu thụ thực phẩm'),
          content: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${widget.item?.food.name ?? widget.summary!.food.name} · Tồn $quantity ${unit.abbreviation}',
                  ),
                  if (discard)
                    const Text(
                      'Xác nhận bỏ số lượng bên dưới. Thao tác sẽ giảm tồn kho.',
                    ),
                  if (widget.action == FridgeAmountAction.consumeByFood)
                    const Text(
                      'Tự trừ lô còn hạn theo hạn dùng gần nhất, cùng đơn vị. Lô hết hạn không được tính vào lượng khả dụng.',
                    ),
                  if (discard)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bỏ toàn bộ lô'),
                      value: _all,
                      onChanged: state.isSubmitting
                          ? null
                          : (value) => setState(() => _all = value!),
                    ),
                  if (!_all)
                    TextFormField(
                      controller: _quantity,
                      enabled: !state.isSubmitting,
                      decoration: InputDecoration(
                        labelText: 'Số lượng (${unit.abbreviation})',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) =>
                          validateFridgeQuantity(value, maximum: quantity),
                    ),
                  TextFormField(
                    controller: _note,
                    enabled: !state.isSubmitting,
                    maxLength: 1000,
                    decoration: const InputDecoration(labelText: 'Ghi chú'),
                  ),
                  if (state.failure != null)
                    FridgeErrorPanel(failure: state.failure!),
                  if (state.failure?.kind == FridgeFailureKind.conflict)
                    const Text(
                      'Đóng hộp thoại và tải lại tồn kho trước khi gửi tiếp.',
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: state.isSubmitting
                  ? null
                  : () => Navigator.pop(context, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed:
                  state.isSubmitting ||
                      state.failure?.kind == FridgeFailureKind.conflict
                  ? null
                  : _submit,
              child: Text(
                state.isSubmitting
                    ? 'Đang gửi...'
                    : discard
                    ? 'Xác nhận bỏ'
                    : 'Xác nhận dùng',
              ),
            ),
          ],
        ),
      );
    },
  );
}
