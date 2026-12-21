enum GroupRole {
  leader('LEADER'),
  member('MEMBER');

  const GroupRole(this.apiValue);
  final String apiValue;

  static GroupRole fromJson(Object? value) => switch (value) {
    'LEADER' => GroupRole.leader,
    'MEMBER' => GroupRole.member,
    _ => throw FormatException('Unknown group role: $value'),
  };
}

class GroupMember {
  const GroupMember({
    required this.id,
    required this.fullName,
    required this.role,
    this.username,
    this.avatarStoragePath,
    this.joinedAt,
  });

  final String id;
  final String fullName;
  final String? username;
  final String? avatarStoragePath;
  final GroupRole role;
  final DateTime? joinedAt;

  factory GroupMember.fromJson(Object? value) {
    final json = _jsonMap(value);
    final user = _jsonMap(json['user']);
    return GroupMember(
      id: _requiredString(user, 'id'),
      fullName: _requiredString(user, 'fullName'),
      username: _nullableString(user, 'username'),
      avatarStoragePath: _nullableString(user, 'avatarStoragePath'),
      role: GroupRole.fromJson(json['role']),
      joinedAt: _nullableDate(json['joinedAt']),
    );
  }
}

class FamilyGroup {
  const FamilyGroup({
    required this.id,
    required this.name,
    required this.members,
  });

  final String id;
  final String name;
  final List<GroupMember> members;

  factory FamilyGroup.fromJson(Object? value) {
    final json = _jsonMap(value);
    final members = json['members'];
    if (members is! List) {
      throw const FormatException('Group members are missing');
    }

    return FamilyGroup(
      id: _requiredString(json, json.containsKey('groupId') ? 'groupId' : 'id'),
      name: _requiredString(json, 'name'),
      members: members.map(GroupMember.fromJson).toList(),
    );
  }
}

class FamilyGroupSummary {
  const FamilyGroupSummary({
    required this.id,
    required this.name,
    required this.role,
  });

  final String id;
  final String name;
  final GroupRole role;

  factory FamilyGroupSummary.fromJson(Object? value) {
    final json = _jsonMap(value);
    return FamilyGroupSummary(
      id: _requiredString(json, 'id'),
      name: _requiredString(json, 'name'),
      role: GroupRole.fromJson(json['role']),
    );
  }
}

Map<String, dynamic> _jsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Expected an object in group response');
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('Missing string field "$key" in group response');
}

String? _nullableString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid string field "$key" in group response');
}

DateTime? _nullableDate(Object? value) {
  if (value == null) return null;
  if (value is String) {
    return DateTime.tryParse(value) ??
        (throw const FormatException('Invalid joinedAt in group response'));
  }
  throw const FormatException('Invalid joinedAt in group response');
}
