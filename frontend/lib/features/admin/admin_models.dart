class PageResult<T> {
  const PageResult({required this.data, required this.total});

  final List<T> data;
  final int total;

  factory PageResult.fromJson(
    Object? value,
    T Function(Map<String, dynamic>) decode,
  ) {
    if (value is! Map || value['data'] is! List || value['meta'] is! Map) {
      throw const FormatException('Invalid paginated API response');
    }
    final data = (value['data'] as List)
        .map((item) => decode(_jsonMap(item)))
        .toList();
    final meta = _jsonMap(value['meta']);
    final total = meta['total'];
    if (total is! int) {
      throw const FormatException('Pagination total is missing');
    }
    return PageResult(data: data, total: total);
  }
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.isActive,
    required this.isSystemAdmin,
    this.username,
    this.emailVerifiedAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String? username;
  final bool isActive;
  final bool isSystemAdmin;
  final String? emailVerifiedAt;

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: _string(json, 'id'),
    email: _string(json, 'email'),
    fullName: _string(json, 'fullName'),
    username: json['username'] as String?,
    isActive: _bool(json, 'isActive'),
    isSystemAdmin: _bool(json, 'isSystemAdmin'),
    emailVerifiedAt: json['emailVerifiedAt'] as String?,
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
    required this.unitName,
    required this.categoryId,
    required this.unitId,
  });

  final String id;
  final String name;
  final bool isActive;
  final String categoryName;
  final String unitName;
  final String categoryId;
  final String unitId;

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final category = _jsonMap(json['category']);
    final unit = _jsonMap(json['defaultUnit']);
    return FoodItem(
      id: _string(json, 'id'),
      name: _string(json, 'name'),
      isActive: _bool(json, 'isActive'),
      categoryName: _string(category, 'name'),
      unitName: _string(unit, 'name'),
      categoryId: _string(category, 'id'),
      unitId: _string(unit, 'id'),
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
