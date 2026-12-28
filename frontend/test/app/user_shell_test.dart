import 'package:di_cho_thong_minh/app/user_app.dart';
import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/auth/auth_cubit.dart';
import 'package:di_cho_thong_minh/features/auth/auth_repository.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';
import 'package:di_cho_thong_minh/features/groups/group_cubit.dart';
import 'package:di_cho_thong_minh/features/groups/group_models.dart';
import 'package:di_cho_thong_minh/features/groups/group_repository.dart';
import 'package:di_cho_thong_minh/features/notifications/notifications.dart';
import 'package:di_cho_thong_minh/features/recipes/recipe_repository.dart';
import 'package:di_cho_thong_minh/features/users/user_cubit.dart';
import 'package:di_cho_thong_minh/features/users/user_models.dart';
import 'package:di_cho_thong_minh/features/users/user_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/fridge/fridge_test_support.dart';
import '../features/notifications/notification_test_support.dart';
import '../features/recipes/recipe_test_support.dart';

void main() {
  testWidgets('more menu routes show their pages and overview is removed', (
    tester,
  ) async {
    final storage = const TokenStorage();
    final api = ApiClient(tokenStorage: storage);
    final groupRepository = GroupRepository(api);
    final notificationRepository = TestNotificationsRepository();
    final repositories = [
      RepositoryProvider<FridgeRepository>.value(value: TestFridgeRepository()),
      RepositoryProvider<RecipesRepository>.value(
        value: TestRecipesRepository(),
      ),
      RepositoryProvider<NotificationsRepository>.value(
        value: notificationRepository,
      ),
    ];
    final authCubit = _ReadyAuthCubit(
      AuthRepository(api, storage),
      const AuthenticatedUser(
        id: 'user-1',
        email: 'person@example.test',
        fullName: 'Người dùng thử',
      ),
    );
    final groupCubit = _ReadyGroupCubit(
      groupRepository,
      currentUserId: 'user-1',
    );
    final userCubit = _ReadyUserCubit(
      UserRepository(api),
      const UserProfile(
        id: 'user-1',
        email: 'person@example.test',
        fullName: 'Người dùng thử',
        username: 'nguoidung',
      ),
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: repositories,
        child: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<GroupRepository>.value(value: groupRepository),
            RepositoryProvider<UserRepository>.value(
              value: UserRepository(api),
            ),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider<AuthCubit>.value(value: authCubit),
              BlocProvider<GroupCubit>.value(value: groupCubit),
              BlocProvider<UserCubit>.value(value: userCubit),
              BlocProvider(
                create: (_) => NotificationsInboxCubit(notificationRepository),
              ),
            ],
            child: const MaterialApp(home: UserShell()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tổng quan'), findsNothing);
    expect(find.text('Bếp gọn, sống xanh.'), findsOneWidget);
    expect(find.textContaining('nhóm thực phẩm'), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Tủ lạnh'), findsOneWidget);
    expect(find.text('Đi chợ'), findsOneWidget);

    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();
    expect(find.text('Tối ưu theo ngân sách'), findsOneWidget);
    expect(find.text('Quét thực phẩm'), findsOneWidget);
    expect(find.text('Gợi ý bữa ăn theo chế độ'), findsOneWidget);
    for (final entry in const [
      ('Công thức', 'Công thức'),
      ('Thông báo', 'Thông báo'),
      ('Nhóm', 'Nhóm gia đình'),
      ('Tài khoản', 'Tài khoản'),
    ]) {
      final menuItem = find.text(entry.$1).last;
      await tester.ensureVisible(menuItem);
      await tester.pumpAndSettle();
      await tester.tap(menuItem);
      await tester.pumpAndSettle();
      expect(find.text(entry.$2).first, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await authCubit.close();
    await groupCubit.close();
    await userCubit.close();
  });
}

class _ReadyAuthCubit extends AuthCubit {
  _ReadyAuthCubit(super.repository, AuthenticatedUser user) {
    emit(AuthState(status: AuthStatus.signedIn, user: user));
  }
}

class _ReadyGroupCubit extends GroupCubit {
  _ReadyGroupCubit(super.repository, {required super.currentUserId}) {
    emit(
      const MembershipState(
        status: MembershipStatus.success,
        groupId: 'group-1',
        groupName: 'Nhà mình',
        currentUserRole: GroupRole.member,
        members: [
          GroupMember(
            id: 'user-1',
            fullName: 'Người dùng thử',
            role: GroupRole.member,
          ),
        ],
        groups: [
          FamilyGroupSummary(
            id: 'group-1',
            name: 'Nhà mình',
            role: GroupRole.member,
          ),
        ],
      ),
    );
  }
}

class _ReadyUserCubit extends UserCubit {
  _ReadyUserCubit(super.repository, UserProfile profile) {
    emit(UserState(status: UserStatus.success, profile: profile));
  }
}
