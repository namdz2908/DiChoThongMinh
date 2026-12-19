import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../shopping_cubit.dart';
import '../shopping_models.dart';
import '../shopping_repository.dart';
import 'shopping_widgets.dart';

Future<bool> showShoppingAssigneeDialog(
  BuildContext context,
  ShoppingList list,
  ShoppingMembership membership,
) async {
  final repository = context.read<ShoppingRepository>();
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BlocProvider(
          create: (_) =>
              ShoppingActionsCubit(repository, isLeader: membership.isLeader),
          child: _AssigneeDialog(list: list, membership: membership),
        ),
      ) ??
      false;
}

class _AssigneeDialog extends StatefulWidget {
  const _AssigneeDialog({required this.list, required this.membership});
  final ShoppingList list;
  final ShoppingMembership membership;
  @override
  State<_AssigneeDialog> createState() => _AssigneeDialogState();
}

class _AssigneeDialogState extends State<_AssigneeDialog> {
  late String? _selected;
  @override
  void initState() {
    super.initState();
    _selected = widget.list.assignedToUserId;
  }

  Future<void> _submit() async {
    final saved = await context.read<ShoppingActionsCubit>().assign(
      widget.list.id,
      _selected,
    );
    if (mounted && saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ShoppingActionsCubit, ShoppingActionState>(
        builder: (context, state) => PopScope(
          canPop: !state.isSubmitting,
          child: AlertDialog(
            scrollable: true,
            title: const Text('Phân công người mua'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShoppingAssigneeField(
                    membership: widget.membership,
                    value: _selected,
                    enabled: !state.isSubmitting,
                    onChanged: (value) => setState(() => _selected = value),
                  ),
                  const Text('Chọn “Chưa phân công” để gỡ người mua hiện tại.'),
                  if (widget.membership.members.isEmpty)
                    const Text(
                      'Chưa có danh sách thành viên. Hãy cập nhật thông tin nhóm để chọn người mua.',
                    ),
                  if (state.failure != null)
                    ShoppingErrorPanel(failure: state.failure!),
                ],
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
                        !widget.list.isOpen ||
                        !widget.membership.isLeader ||
                        _selected == widget.list.assignedToUserId ||
                        state.failure?.kind == ShoppingFailureKind.conflict
                    ? null
                    : _submit,
                child: Text(
                  state.isSubmitting ? 'Đang lưu...' : 'Lưu phân công',
                ),
              ),
            ],
          ),
        ),
      );
}
