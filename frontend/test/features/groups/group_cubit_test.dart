import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/groups/group_cubit.dart';
import 'package:di_cho_thong_minh/features/groups/group_models.dart';
import 'package:di_cho_thong_minh/features/groups/group_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'selects a remaining group when the current membership was removed',
    () async {
      final remainingGroup = FamilyGroupSummary(
        id: 'remaining-group',
        name: 'Nhóm còn lại',
        role: GroupRole.member,
      );
      final repository = _GroupRepository(
        groups: [remainingGroup],
        details: {
          'remaining-group': FamilyGroup(
            id: 'remaining-group',
            name: 'Nhóm còn lại',
            members: const [
              GroupMember(
                id: 'member-id',
                fullName: 'Người dùng',
                role: GroupRole.member,
              ),
            ],
          ),
        },
      );
      final cubit = _GroupCubit(repository);

      await cubit.load();

      expect(repository.requestedGroupIds, ['remaining-group']);
      expect(cubit.state.groupId, 'remaining-group');
      await cubit.close();
    },
  );
}

class _GroupRepository extends GroupRepository {
  _GroupRepository({required this.groups, required this.details})
    : super(ApiClient(tokenStorage: const TokenStorage()));

  final List<FamilyGroupSummary> groups;
  final Map<String, FamilyGroup> details;
  final requestedGroupIds = <String>[];

  @override
  Future<List<FamilyGroupSummary>> getGroups() async => groups;

  @override
  Future<FamilyGroup?> getGroup(String groupId) async {
    requestedGroupIds.add(groupId);
    return details[groupId];
  }
}

class _GroupCubit extends GroupCubit {
  // ignore: use_super_parameters
  _GroupCubit(_GroupRepository repository)
    : super(repository, currentUserId: 'member-id') {
    emit(
      const MembershipState(
        status: MembershipStatus.success,
        groupId: 'deleted-group',
        groupName: 'Nhóm đã rời',
        currentUserRole: GroupRole.member,
      ),
    );
  }
}
