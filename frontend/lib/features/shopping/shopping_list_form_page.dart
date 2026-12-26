import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'shopping_cubit.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';
import 'widgets/shopping_widgets.dart';

/// Returns the saved ShoppingList from the backend after a successful save.
class ShoppingListFormPage extends StatelessWidget {
  const ShoppingListFormPage({super.key, required this.membership, this.list});
  final ShoppingMembership membership;
  final ShoppingList? list;
  @override
  Widget build(BuildContext context) {
    if (list == null && !membership.isLeader) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tạo danh sách mua sắm')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Chỉ trưởng nhóm được tạo danh sách mua sắm.'),
          ),
        ),
      );
    }
    return BlocProvider(
      create: (_) => ShoppingActionsCubit(
        context.read<ShoppingRepository>(),
        isLeader: membership.isLeader,
      ),
      child: _ListForm(membership: membership, list: list),
    );
  }
}

class _ListForm extends StatefulWidget {
  const _ListForm({required this.membership, this.list});
  final ShoppingMembership membership;
  final ShoppingList? list;
  @override
  State<_ListForm> createState() => _ListFormState();
}

class _ListFormState extends State<_ListForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _date;
  late final TextEditingController _budget;
  late final TextEditingController _currency;
  late final TextEditingController _note;
  String? _assignee;
  String? _message;
  @override
  void initState() {
    super.initState();
    final list = widget.list;
    _name = TextEditingController(text: list?.name ?? '');
    _date = TextEditingController(text: list?.plannedDate ?? '');
    _budget = TextEditingController(text: list?.budgetAmount ?? '');
    _currency = TextEditingController(text: list?.currency ?? 'VND');
    _note = TextEditingController(text: list?.note ?? '');
  }

  @override
  void dispose() {
    for (final controller in [_name, _date, _budget, _currency, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final cubit = context.read<ShoppingActionsCubit>();
    final name = _name.text.trim();
    final date = _date.text.trim();
    final budget = shoppingEmptyToNull(_budget.text);
    final note = shoppingEmptyToNull(_note.text);
    final currency = _currency.text.trim().toUpperCase();
    bool saved;
    if (widget.list case final ShoppingList list) {
      if (!list.isOpen) {
        setState(() => _message = 'Chỉ sửa được danh sách đang mở.');
        return;
      }
      final sameBudget =
          budget == null && list.budgetAmount == null ||
          budget != null &&
              list.budgetAmount != null &&
              shoppingScaledDecimal(budget, 2) ==
                  shoppingScaledDecimal(list.budgetAmount!, 2);
      if (name == list.name &&
          date == list.plannedDate &&
          sameBudget &&
          currency == list.currency &&
          note == list.note) {
        setState(() => _message = 'Chưa có thay đổi để lưu.');
        return;
      }
      saved = await cubit.update(
        list.id,
        UpdateShoppingList(
          name: name == list.name ? null : name,
          plannedDate: date == list.plannedDate ? null : date,
          currency: currency == list.currency ? null : currency,
          budgetAmount: sameBudget
              ? const ShoppingChange.unchanged()
              : ShoppingChange.set(budget),
          note: shoppingDiff(list.note, note),
        ),
      );
    } else {
      saved = await cubit.create(
        CreateShoppingList(
          name: name,
          plannedDate: date,
          currency: currency,
          budgetAmount: budget,
          note: note,
          assignedToUserId: widget.membership.isLeader ? _assignee : null,
        ),
      );
    }
    if (mounted && saved) Navigator.pop(context, cubit.state.savedList);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ShoppingActionsCubit, ShoppingActionState>(
    builder: (context, state) {
      final enabled =
          !state.isSubmitting && (widget.list == null || widget.list!.isOpen);
      return PopScope(
        canPop: !state.isSubmitting,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              widget.list == null
                  ? 'Tạo danh sách mua sắm'
                  : 'Sửa danh sách mua sắm',
            ),
          ),
          body: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.list != null && !widget.list!.isOpen)
                    const Text('Danh sách đã đóng, không thể chỉnh sửa.'),
                  TextFormField(
                    controller: _name,
                    enabled: enabled,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Tên danh sách',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nhập tên danh sách.'
                        : null,
                  ),
                  TextFormField(
                    controller: _date,
                    enabled: enabled,
                    decoration: InputDecoration(
                      labelText: 'Ngày dự kiến (YYYY-MM-DD)',
                      suffixIcon: IconButton(
                        tooltip: 'Chọn ngày dự kiến',
                        onPressed: !enabled
                            ? null
                            : () async {
                                final date = await pickShoppingDate(
                                  context,
                                  current: _date.text,
                                );
                                if (mounted && date != null) _date.text = date;
                              },
                        icon: const Icon(Icons.calendar_month),
                      ),
                    ),
                    validator: (value) =>
                        value != null && shoppingValidDate(value.trim())
                        ? null
                        : 'Nhập ngày hợp lệ theo YYYY-MM-DD.',
                  ),
                  TextFormField(
                    controller: _budget,
                    enabled: enabled,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Ngân sách',
                      helperText:
                          'Tùy chọn; dùng dấu chấm, tối đa 2 số thập phân.',
                    ),
                    validator: (value) =>
                        validateShoppingDecimal(value, money: true),
                  ),
                  TextFormField(
                    controller: _currency,
                    enabled: enabled,
                    maxLength: 3,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Mã tiền tệ'),
                    validator: (value) =>
                        RegExp(r'^[A-Z]{3}$')
                            .hasMatch(value?.trim().toUpperCase() ?? '')
                        ? null
                        : 'Nhập mã gồm 3 chữ cái, ví dụ VND.',
                  ),
                  if (widget.list == null && widget.membership.isLeader) ...[
                    ShoppingAssigneeField(
                      membership: widget.membership,
                      value: _assignee,
                      enabled: enabled,
                      onChanged: (value) => setState(() => _assignee = value),
                    ),
                    if (widget.membership.members.isEmpty)
                      const Text(
                        'Chưa có thông tin thành viên. Có thể phân công sau khi nhóm được tải.',
                      ),
                  ],
                  TextFormField(
                    controller: _note,
                    enabled: enabled,
                    maxLength: 2000,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú danh sách',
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
                      'Quay lại và tải lại danh sách trước khi sửa tiếp.',
                    ),
                  FilledButton(
                    onPressed:
                        enabled &&
                            state.failure?.kind != ShoppingFailureKind.conflict
                        ? _submit
                        : null,
                    child: Text(
                      state.isSubmitting ? 'Đang lưu...' : 'Lưu danh sách',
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
