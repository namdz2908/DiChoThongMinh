import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'group_models.dart';
import 'group_repository.dart';

enum MembershipStatus { initial, loading, notMember, success, failure }

class MembershipState {
  const MembershipState({
    this.status = MembershipStatus.initial,
    this.groupId,
    this.groupName,
    this.currentUserRole,
    this.members = const [],
    this.groups = const [],
    this.isSubmitting = false,
    this.message,
    this.failure,
  });

  final MembershipStatus status;
  final String? groupId;
  final String? groupName;
  final GroupRole? currentUserRole;
  final List<GroupMember> members;
  final List<FamilyGroupSummary> groups;
  final bool isSubmitting;
  final String? message;
  final ApiException? failure;

  bool get isLeader => currentUserRole == GroupRole.leader;

  MembershipState copyWith({
    MembershipStatus? status,
    String? groupId,
    String? groupName,
    GroupRole? currentUserRole,
    List<GroupMember>? members,
    List<FamilyGroupSummary>? groups,
    bool? isSubmitting,
    String? message,
    ApiException? failure,
    bool clearFeedback = false,
  }) => MembershipState(
    status: status ?? this.status,
    groupId: groupId ?? this.groupId,
    groupName: groupName ?? this.groupName,
    currentUserRole: currentUserRole ?? this.currentUserRole,
    members: members ?? this.members,
    groups: groups ?? this.groups,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    message: clearFeedback ? null : message ?? this.message,
    failure: clearFeedback ? null : failure ?? this.failure,
  );
}

class GroupCubit extends Cubit<MembershipState> {
  GroupCubit(this._repository, {required this.currentUserId})
    : super(const MembershipState());

  final GroupRepository _repository;
  final String currentUserId;

  Future<void> load({String? groupId}) async {
    emit(state.copyWith(status: MembershipStatus.loading, clearFeedback: true));
    try {
      final groups = await _repository.getGroups();
      final preferredGroupId = groupId ?? state.groupId;
      final selectedGroupId =
          groups.any((group) => group.id == preferredGroupId)
          ? preferredGroupId
          : groups.isEmpty
          ? null
          : groups.first.id;
      if (selectedGroupId == null) {
        emit(
          MembershipState(status: MembershipStatus.notMember, groups: groups),
        );
        return;
      }
      _repository.api.activeGroupId = selectedGroupId;
      final group = await _repository.getGroup(selectedGroupId);
      if (group == null) {
        emit(
          MembershipState(status: MembershipStatus.notMember, groups: groups),
        );
        return;
      }
      final current = group.members.where(
        (member) => member.id == currentUserId,
      );
      if (current.length != 1) {
        throw const FormatException('Current member is missing from group');
      }
      emit(
        MembershipState(
          status: MembershipStatus.success,
          groupId: group.id,
          groupName: group.name,
          currentUserRole: current.single.role,
          members: group.members,
          groups: groups,
        ),
      );
    } on ApiException catch (error) {
      emit(MembershipState(status: MembershipStatus.failure, failure: error));
    } on FormatException {
      emit(
        const MembershipState(
          status: MembershipStatus.failure,
          failure: ApiException(
            'Máy chủ trả về thông tin nhóm không đúng định dạng.',
            type: ApiFailureType.malformedResponse,
          ),
        ),
      );
    }
  }

  Future<bool> create(String name) =>
      _mutate(() => _repository.create(name), 'Tạo nhóm thành công.');

  Future<bool> addMember(String username) => _mutate(
    () => _repository.addMember(username, groupId: state.groupId),
    'Thêm thành viên thành công.',
  );

  Future<bool> removeMember(String username) => _mutate(
    () => _repository.removeMember(username, groupId: state.groupId),
    'Xóa thành viên thành công.',
  );

  Future<bool> leaveGroup() => _mutate(
    () => _repository.leaveGroup(_requiredGroupId()),
    'Bạn đã rời nhóm thành công.',
  );

  Future<bool> deleteGroup() => _mutate(
    () => _repository.deleteGroup(_requiredGroupId()),
    'Đã xóa nhóm.',
  );

  Future<bool> makeLeader(String username) => _mutate(
    () => _repository.updateRole(
      username,
      GroupRole.leader,
      groupId: state.groupId,
    ),
    'Chuyển quyền trưởng nhóm thành công.',
  );

  Future<void> switchGroup(String groupId) => load(groupId: groupId);

  String _requiredGroupId() {
    final groupId = state.groupId;
    if (groupId == null) {
      throw StateError('Không thể thao tác khi chưa chọn nhóm');
    }
    return groupId;
  }

  Future<bool> _mutate(
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (state.isSubmitting) return false;
    emit(state.copyWith(isSubmitting: true, clearFeedback: true));
    try {
      await action();
      await load();
      emit(state.copyWith(message: successMessage));
      return true;
    } on ApiException catch (error) {
      emit(state.copyWith(isSubmitting: false, failure: error));
      return false;
    }
  }
}
