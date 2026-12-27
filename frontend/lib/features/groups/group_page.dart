import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'group_cubit.dart';
import 'group_models.dart';

class GroupPage extends StatelessWidget {
  const GroupPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nhóm gia đình')),
    body: BlocConsumer<GroupCubit, MembershipState>(
      listenWhen: (previous, current) =>
          previous.message != current.message ||
          previous.failure != current.failure,
      listener: (context, state) {
        final message = state.failure?.message ?? state.message;
        if (message != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) => switch (state.status) {
        MembershipStatus.initial || MembershipStatus.loading => const Center(
          child: CircularProgressIndicator(),
        ),
        MembershipStatus.notMember => _CreateGroup(state: state),
        MembershipStatus.failure => _Failure(message: state.failure?.message),
        MembershipStatus.success => _GroupDetails(state: state),
      },
    ),
  );
}

class _CreateGroup extends StatefulWidget {
  const _CreateGroup({required this.state});
  final MembershipState state;

  @override
  State<_CreateGroup> createState() => _CreateGroupState();
}

class _CreateGroupState extends State<_CreateGroup> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.group_add_outlined, size: 56),
            const SizedBox(height: 12),
            Text(
              'Bạn chưa tham gia nhóm nào',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Tên nhóm'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: widget.state.isSubmitting
                  ? null
                  : () {
                      final name = _name.text.trim();
                      if (name.isNotEmpty) {
                        context.read<GroupCubit>().create(name);
                      }
                    },
              child: const Text('Tạo nhóm'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _GroupDetails extends StatelessWidget {
  const _GroupDetails({required this.state});
  final MembershipState state;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: context.read<GroupCubit>().load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _showCreateGroupDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Tạo nhóm mới'),
          ),
        ),
        const SizedBox(height: 12),
        if (state.groups.length > 1)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: state.groupId,
                  items: state.groups
                      .map(
                        (group) => DropdownMenuItem(
                          value: group.id,
                          child: Text(group.name),
                        ),
                      )
                      .toList(),
                  onChanged: (groupId) {
                    if (groupId != null) {
                      context.read<GroupCubit>().switchGroup(groupId);
                    }
                  },
                ),
              ),
            ),
          ),
        if (state.groups.length > 1) const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.groups_outlined),
                  ),
                  title: Text(state.groupName ?? ''),
                  subtitle: Text('${state.members.length} thành viên'),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: state.isSubmitting
                          ? null
                          : () => _addMember(context),
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Thêm thành viên'),
                    ),
                    if (state.isLeader)
                      TextButton.icon(
                        onPressed: state.isSubmitting
                            ? null
                            : () => _deleteGroup(context),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Xóa nhóm'),
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: state.isSubmitting
                            ? null
                            : () => _leaveGroup(context),
                        icon: const Icon(Icons.logout),
                        label: const Text('Rời nhóm'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...state.members.map(
          (member) => Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(member.fullName),
              subtitle: Text(
                member.username == null
                    ? 'Chưa có username'
                    : '@${member.username}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Chip(
                    label: Text(
                      member.role == GroupRole.leader
                          ? 'Trưởng nhóm'
                          : 'Thành viên',
                    ),
                  ),
                  if (state.isLeader && member.role != GroupRole.leader)
                    PopupMenuButton<String>(
                      onSelected: (action) => action == 'leader'
                          ? _makeLeader(context, member)
                          : _remove(context, member),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'leader',
                          child: Text('Chuyển quyền trưởng nhóm'),
                        ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text('Xóa khỏi nhóm'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _addMember(BuildContext context) async {
    final username = await _askUsername(context, 'Thêm thành viên');
    if (username != null && context.mounted) {
      await context.read<GroupCubit>().addMember(username);
    }
  }

  Future<void> _makeLeader(BuildContext context, GroupMember member) async {
    final confirmed = await _confirm(
      context,
      'Chuyển quyền trưởng nhóm?',
      'Bạn sẽ trở thành thành viên sau khi chuyển quyền cho ${member.fullName}.',
    );
    if (confirmed && context.mounted && member.username != null) {
      await context.read<GroupCubit>().makeLeader(member.username!);
    }
  }

  Future<void> _remove(BuildContext context, GroupMember member) async {
    final confirmed = await _confirm(
      context,
      'Xóa thành viên?',
      '${member.fullName} sẽ bị xóa khỏi nhóm.',
    );
    if (confirmed && context.mounted && member.username != null) {
      await context.read<GroupCubit>().removeMember(member.username!);
    }
  }

  Future<void> _leaveGroup(BuildContext context) async {
    final confirmed = await _confirm(
      context,
      'Rời nhóm?',
      'Bạn sẽ rời khỏi nhóm "${state.groupName}".',
    );
    if (confirmed && context.mounted) {
      await context.read<GroupCubit>().leaveGroup();
    }
  }

  Future<void> _deleteGroup(BuildContext context) async {
    final confirmed = await _confirm(
      context,
      'Xóa nhóm?',
      'Nhóm "${state.groupName}" cùng dữ liệu tủ lạnh, mua sắm, công thức và kế hoạch bữa ăn sẽ bị xóa. Các thành viên sẽ được thông báo.',
    );
    if (confirmed && context.mounted) {
      await context.read<GroupCubit>().deleteGroup();
    }
  }
}

class _Failure extends StatelessWidget {
  const _Failure({this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message ?? 'Không thể tải thông tin nhóm.'),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => context.read<GroupCubit>().load(),
          child: const Text('Thử lại'),
        ),
      ],
    ),
  );
}

Future<void> _showCreateGroupDialog(BuildContext context) async {
  final nameController = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Tạo nhóm mới'),
      content: TextField(
        controller: nameController,
        autofocus: true,
        maxLength: 100,
        decoration: const InputDecoration(labelText: 'Tên nhóm'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            final name = nameController.text.trim();
            if (name.isNotEmpty) Navigator.pop(dialogContext, name);
          },
          child: const Text('Tạo'),
        ),
      ],
    ),
  );
  nameController.dispose();
  if (name != null && context.mounted) {
    await context.read<GroupCubit>().create(name);
  }
}

Future<String?> _askUsername(BuildContext context, String title) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 30,
        decoration: const InputDecoration(labelText: 'Username'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            final value = controller.text.trim();
            if (value.isNotEmpty) Navigator.pop(dialogContext, value);
          },
          child: const Text('Xác nhận'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    ) ??
    false;
