import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/groups/group_cubit.dart';
import 'package:di_cho_thong_minh/features/groups/group_models.dart';
import 'package:di_cho_thong_minh/features/groups/group_page.dart';
import 'package:di_cho_thong_minh/features/groups/group_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('members can add and leave but cannot delete a group', (
    tester,
  ) async {
    final cubit = _FixedGroupCubit(GroupRole.member);
    await tester.pumpWidget(_page(cubit));
    await tester.pumpAndSettle();

    expect(find.text('Anh An'), findsOneWidget);
    expect(find.text('Chị Bình'), findsOneWidget);
    expect(find.text('Trưởng nhóm'), findsOneWidget);
    expect(find.text('Thành viên'), findsOneWidget);
    expect(find.text('Thêm thành viên'), findsOneWidget);
    expect(find.text('Rời nhóm'), findsOneWidget);
    expect(find.text('Xóa nhóm'), findsNothing);

    await tester.tap(find.text('Rời nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Rời nhóm?'), findsOneWidget);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(cubit.leftGroup, isTrue);

    await cubit.close();
  });

  testWidgets('leaders can add and delete but cannot leave a group', (
    tester,
  ) async {
    final cubit = _FixedGroupCubit(GroupRole.leader);
    await tester.pumpWidget(_page(cubit));
    await tester.pumpAndSettle();

    expect(find.text('Anh An'), findsOneWidget);
    expect(find.text('Chị Bình'), findsOneWidget);
    expect(find.text('Trưởng nhóm'), findsOneWidget);
    expect(find.text('Thành viên'), findsOneWidget);
    expect(find.text('Thêm thành viên'), findsOneWidget);
    expect(find.text('Xóa nhóm'), findsOneWidget);
    expect(find.text('Rời nhóm'), findsNothing);

    await tester.tap(find.text('Xóa nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa nhóm?'), findsOneWidget);
    expect(
      find.textContaining('Các thành viên sẽ được thông báo.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(cubit.deletedGroup, isTrue);

    await cubit.close();
  });

  testWidgets('group details offer creating a new named group', (tester) async {
    final cubit = _FixedGroupCubit(GroupRole.member);
    await tester.pumpWidget(_page(cubit));
    await tester.pumpAndSettle();

    expect(find.text('Tạo nhóm mới'), findsOneWidget);

    await tester.tap(find.text('Tạo nhóm mới'));
    await tester.pumpAndSettle();
    expect(find.text('Tên nhóm'), findsOneWidget);

    await cubit.close();
  });
}

Widget _page(GroupCubit cubit) => BlocProvider<GroupCubit>.value(
  value: cubit,
  child: const MaterialApp(home: GroupPage()),
);

class _FixedGroupCubit extends GroupCubit {
  _FixedGroupCubit(GroupRole role)
    : super(
        GroupRepository(ApiClient(tokenStorage: const TokenStorage())),
        currentUserId: role == GroupRole.leader ? 'leader-id' : 'member-id',
      ) {
    emit(
      MembershipState(
        status: MembershipStatus.success,
        groupId: 'group-id',
        groupName: 'Nhà mình',
        currentUserRole: role,
        groups: [
          FamilyGroupSummary(id: 'group-id', name: 'Nhà mình', role: role),
        ],
        members: const [
          GroupMember(
            id: 'leader-id',
            username: 'leader',
            fullName: 'Anh An',
            role: GroupRole.leader,
          ),
          GroupMember(
            id: 'member-id',
            username: 'member',
            fullName: 'Chị Bình',
            role: GroupRole.member,
          ),
        ],
      ),
    );
  }

  bool leftGroup = false;
  bool deletedGroup = false;

  @override
  Future<bool> leaveGroup() async {
    leftGroup = true;
    return true;
  }

  @override
  Future<bool> deleteGroup() async {
    deletedGroup = true;
    return true;
  }
}
