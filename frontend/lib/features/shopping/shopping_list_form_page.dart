import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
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
    _assignee = list?.assignedToUserId;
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
      final assignmentChanged =
          widget.membership.isLeader && _assignee != list.assignedToUserId;
      final metadataChanged =
          name != list.name ||
          date != list.plannedDate ||
          !sameBudget ||
          currency != list.currency ||
          note != list.note;
      if (!metadataChanged && !assignmentChanged) {
        setState(() => _message = 'Chưa có thay đổi để lưu.');
        return;
      }
      if (metadataChanged) {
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
        if (!saved) return;
      }
      if (assignmentChanged) {
        saved = await cubit.assign(list.id, _assignee);
      } else {
        saved = true;
      }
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
      final theme = Theme.of(context);
      const helperStyle = TextStyle(color: AppColors.muted, fontSize: 12.5);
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
                        if (widget.list != null && !widget.list!.isOpen) ...[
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
                              'Danh sách đã đóng, không thể chỉnh sửa.',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_bag_outlined,
                              size: 19,
                              color: AppColors.forest,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Thông tin chung',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _name,
                          enabled: enabled,
                          maxLength: 120,
                          decoration: const InputDecoration(
                            labelText: 'Tên danh sách',
                            hintText: 'VD: Đi chợ cuối tuần',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Nhập tên danh sách.'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _date,
                          enabled: enabled,
                          decoration: InputDecoration(
                            labelText: 'Ngày dự kiến (YYYY-MM-DD)',
                            hintText: 'VD: 2026-12-27',
                            suffixIcon: IconButton(
                              tooltip: 'Chọn ngày dự kiến',
                              onPressed: !enabled
                                  ? null
                                  : () async {
                                      final date = await pickShoppingDate(
                                        context,
                                        current: _date.text,
                                      );
                                      if (mounted && date != null) {
                                        _date.text = date;
                                      }
                                    },
                              icon: const Icon(Icons.calendar_month),
                            ),
                          ),
                          validator: (value) =>
                              value != null && shoppingValidDate(value.trim())
                              ? null
                              : 'Nhập ngày hợp lệ theo YYYY-MM-DD.',
                        ),
                        if (widget.membership.isLeader) ...[
                          const SizedBox(height: 18),
                          ShoppingAssigneeField(
                            membership: widget.membership,
                            value: _assignee,
                            enabled: enabled,
                            onChanged: (value) =>
                                setState(() => _assignee = value),
                          ),
                          if (widget.membership.members.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 6, left: 4),
                              child: Text(
                                'Chưa có thông tin thành viên. Có thể phân công sau khi nhóm được tải.',
                                style: helperStyle,
                              ),
                            ),
                        ],
                        const SizedBox(height: 22),
                        const Divider(height: 1),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Icon(
                              Icons.payments_outlined,
                              size: 19,
                              color: AppColors.forest,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Ngân sách & ghi chú',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _budget,
                          enabled: enabled,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Ngân sách',
                            hintText: 'VD: 500000',
                            helperText: 'Tùy chọn; dùng dấu chấm, tối đa 2 số thập phân.',
                            helperStyle: helperStyle,
                            helperMaxLines: 2,
                          ),
                          validator: (value) =>
                              validateShoppingDecimal(value, money: true),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _currency,
                          enabled: enabled,
                          maxLength: 3,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Mã tiền tệ',
                            hintText: 'VND',
                          ),
                          validator: (value) =>
                              RegExp(r'^[A-Z]{3}$')
                                  .hasMatch(value?.trim().toUpperCase() ?? '')
                              ? null
                              : 'Nhập mã gồm 3 chữ cái, ví dụ VND.',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _note,
                          enabled: enabled,
                          maxLength: 2000,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú danh sách',
                            hintText:
                                'VD: Ưu tiên chọn rau tươi, ít đóng gói...',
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
                            'Quay lại và tải lại danh sách trước khi sửa tiếp.',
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
                                : 'Lưu danh sách',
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
