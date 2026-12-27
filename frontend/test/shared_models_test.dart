import 'package:flutter_test/flutter_test.dart';

import 'package:di_cho_thong_minh/core/page_result.dart';
import 'package:di_cho_thong_minh/features/advanced/advanced_models.dart';
import 'package:di_cho_thong_minh/features/groups/group_models.dart';
import 'package:di_cho_thong_minh/features/users/user_models.dart';

void main() {
  group('PageResult', () {
    test('normalizes limit pagination', () {
      final result = PageResult<String>.fromJson({
        'data': [
          {'value': 'one'},
        ],
        'meta': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
      }, (json) => json['value']! as String);

      expect(result.items, ['one']);
      expect(result.pageSize, 20);
      expect(result.totalPages, 1);
    });

    test('normalizes pageSize pagination', () {
      final result = PageResult<String>.fromJson({
        'data': <Object>[],
        'meta': {'page': 2, 'pageSize': 10, 'total': 21},
      }, (json) => json['value']! as String);

      expect(result.page, 2);
      expect(result.pageSize, 10);
      expect(result.totalPages, 3);
    });
  });

  test('parses nullable profile fields', () {
    final profile = UserProfile.fromJson({
      'id': 'user-id',
      'email': 'user@example.com',
      'username': null,
      'fullName': 'User',
      'gender': null,
      'preferredLanguage': null,
      'timezone': null,
      'avatarStoragePath': null,
      'emailVerifiedAt': '2026-12-01T00:00:00.000Z',
      'createdAt': '2026-11-01T00:00:00.000Z',
      'updatedAt': '2026-12-01T00:00:00.000Z',
    });

    expect(profile.username, isNull);
    expect(profile.emailVerifiedAt, isNotNull);
  });

  test('parses group and preserves API roles', () {
    final group = FamilyGroup.fromJson({
      'groupId': 'group-id',
      'name': 'Gia đình',
      'members': [
        {
          'role': 'LEADER',
          'joinedAt': '2026-12-01T00:00:00.000Z',
          'user': {
            'id': 'user-id',
            'username': 'leader',
            'fullName': 'Leader',
            'avatarStoragePath': null,
          },
        },
      ],
    });

    expect(group.id, 'group-id');
    expect(group.members.single.role, GroupRole.leader);
  });

  test('rejects unknown group roles', () {
    expect(() => GroupRole.fromJson('OWNER'), throwsFormatException);
  });

  test('localizes advanced dietary and allergen options by code', () {
    const options = {
      'low_carb': 'Ít tinh bột',
      'balanced': 'Cân bằng',
      'high_protein': 'Giàu protein',
      'vegan': 'Thuần chay',
      'peanut': 'Đậu phộng',
      'gluten': 'Gluten',
      'dairy': 'Sữa',
      'egg': 'Trứng',
    };

    for (final entry in options.entries) {
      final option = AdvancedOption(
        id: 'option-id',
        code: entry.key,
        name: 'Tên bị lỗi',
      );

      expect(option.localizedName, entry.value);
    }

    const unknown = AdvancedOption(
      id: 'other-id',
      code: 'unknown',
      name: 'Tên API',
    );
    expect(unknown.localizedName, 'Tên API');
  });
}
