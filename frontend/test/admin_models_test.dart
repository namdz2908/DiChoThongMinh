import 'package:flutter_test/flutter_test.dart';

import 'package:di_cho_thong_minh/features/admin/admin_models.dart';
import 'package:di_cho_thong_minh/core/page_result.dart';

void main() {
  group('Admin API models', () {
    test('parses paginated user responses with server metadata', () {
      final result = PageResult.fromJson({
        'data': [
          {
            'id': 'user-id',
            'email': 'admin@example.com',
            'fullName': 'Admin',
            'username': null,
            'isActive': true,
            'isSystemAdmin': true,
            'emailVerifiedAt': '2026-01-01T00:00:00.000Z',
          },
        ],
        'meta': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
      }, AdminUser.fromJson);

      expect(result.total, 1);
      expect(result.items.single.email, 'admin@example.com');
      expect(result.items.single.isSystemAdmin, isTrue);
    });

    test('rejects a response without pagination metadata', () {
      expect(
        () => PageResult.fromJson({
          'data': <Object>[],
          'meta': {'page': 1, 'limit': 20},
        }, AdminUser.fromJson),
        throwsFormatException,
      );
    });

    test('parses food category and default unit relations', () {
      final food = FoodItem.fromJson({
        'id': 'food-id',
        'name': 'Rice',
        'isActive': true,
        'category': {'id': 'category-id', 'name': 'Grains'},
        'defaultUnit': {
          'id': 'unit-id',
          'name': 'Kilogram',
          'abbreviation': 'kg',
        },
      });

      expect(food.categoryName, 'Grains');
      expect(food.categoryId, 'category-id');
      expect(food.unitName, 'Kilogram (kg)');
      expect(food.unitId, 'unit-id');
    });
  });
}
