import '../catalog/catalog_models.dart';

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.isActive,
    required this.isSystemAdmin,
    this.username,
    this.emailVerifiedAt,
    this.groupRoles = const [],
  });

  final String id;
  final String email;
  final String fullName;
  final String? username;
  final bool isActive;
  final bool isSystemAdmin;
  final String? emailVerifiedAt;
  final List<String> groupRoles;

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: _string(json, 'id'),
    email: _string(json, 'email'),
    fullName: _string(json, 'fullName'),
    username: json['username'] as String?,
    isActive: _bool(json, 'isActive'),
    isSystemAdmin: _bool(json, 'isSystemAdmin'),
    emailVerifiedAt: json['emailVerifiedAt'] as String?,
    groupRoles: json['groupRoles'] is List
        ? (json['groupRoles'] as List).whereType<String>().toList(
            growable: false,
          )
        : const [],
  );
}

class FoodCategory {
  const FoodCategory({required this.id, required this.name, this.description});

  final String id;
  final String name;
  final String? description;

  factory FoodCategory.fromJson(Map<String, dynamic> json) => FoodCategory(
    id: _string(json, 'id'),
    name: _string(json, 'name'),
    description: json['description'] as String?,
  );
}

class FoodUnit {
  const FoodUnit({
    required this.id,
    required this.name,
    required this.abbreviation,
  });

  final String id;
  final String name;
  final String abbreviation;

  factory FoodUnit.fromJson(Map<String, dynamic> json) => FoodUnit(
    id: _string(json, 'id'),
    name: _string(json, 'name'),
    abbreviation: _string(json, 'abbreviation'),
  );
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.isActive,
    required this.categoryName,
    required this.defaultUnit,
    required this.categoryId,
  });

  final String id;
  final String name;
  final bool isActive;
  final String categoryName;
  final UnitMeasure defaultUnit;
  final String categoryId;
  String get unitName => defaultUnit.displayName;
  String? get unitId => defaultUnit.id;

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final category = _jsonMap(json['category']);
    return FoodItem(
      id: _string(json, 'id'),
      name: _string(json, 'name'),
      isActive: _bool(json, 'isActive'),
      categoryName: _string(category, 'name'),
      defaultUnit: UnitMeasure.fromJson(
        json['defaultUnit'],
        json['defaultCustomUnit'],
      ),
      categoryId: _string(category, 'id'),
    );
  }
}

class DashboardStats {
  const DashboardStats({
    required this.users,
    required this.activeUsers,
    required this.categories,
    required this.foods,
    required this.units,
  });

  final int users;
  final int activeUsers;
  final int categories;
  final int foods;
  final int units;
}

Map<String, dynamic> _jsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Expected an object in API response');
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('Missing string field "$key" in API response');
}

bool _bool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) return value;
  throw FormatException('Missing boolean field "$key" in API response');
}
