import 'package:flutter/foundation.dart';

@immutable
class CatalogCategory {
  const CatalogCategory({
    required this.id,
    required this.name,
    this.description,
    this.groupId,
  });

  final String id;
  final String name;
  final String? description;
  final String? groupId;

  factory CatalogCategory.fromJson(Map<String, dynamic> json) =>
      CatalogCategory(
        id: _string(json, 'id'),
        name: _string(json, 'name'),
        description: _optionalString(json, 'description'),
        groupId: _optionalString(json, 'groupId'),
      );
}

@immutable
class CatalogUnit {
  const CatalogUnit({
    required this.id,
    required this.name,
    required this.abbreviation,
  });

  final String id;
  final String name;
  final String abbreviation;

  factory CatalogUnit.fromJson(Map<String, dynamic> json) => CatalogUnit(
    id: _string(json, 'id'),
    name: _string(json, 'name'),
    abbreviation: _string(json, 'abbreviation'),
  );
}

@immutable
class UnitMeasure {
  const UnitMeasure({
    required this.id,
    required this.name,
    required this.abbreviation,
    this.customUnit,
  });

  final String? id;
  final String name;
  final String abbreviation;
  final String? customUnit;

  bool get isCustom => id == null;
  String get displayName => isCustom ? name : '$name ($abbreviation)';

  factory UnitMeasure.fromCatalog(CatalogUnit unit) => UnitMeasure(
    id: unit.id,
    name: unit.name,
    abbreviation: unit.abbreviation,
  );

  factory UnitMeasure.custom(String value) {
    final name = value.trim();
    if (name.isEmpty || name.length > 40) {
      throw const FormatException('Invalid custom unit');
    }
    return UnitMeasure(
      id: null,
      name: name,
      abbreviation: name,
      customUnit: name,
    );
  }

  factory UnitMeasure.fromJson(Object? unit, Object? customUnit) {
    if (unit != null) {
      if (customUnit != null) {
        throw const FormatException('Conflicting unit values');
      }
      return UnitMeasure.fromCatalog(
        CatalogUnit.fromJson(catalogJsonObject(unit)),
      );
    }
    if (customUnit is String) return UnitMeasure.custom(customUnit);
    throw const FormatException('Missing unit value');
  }

  Map<String, Object?> toRequestFields() => {
    'unitId': id,
    'customUnit': customUnit,
  };
}

@immutable
class CatalogFood {
  const CatalogFood({
    required this.id,
    required this.name,
    required this.isActive,
    required this.category,
    required this.defaultUnit,
    required this.hasImages,
    this.description,
    this.groupId,
  });

  final String id;
  final String name;
  final bool isActive;
  final CatalogCategory category;
  final UnitMeasure defaultUnit;
  final bool hasImages;
  final String? description;
  final String? groupId;

  String get categoryId => category.id;
  String? get defaultUnitId => defaultUnit.id;

  factory CatalogFood.fromJson(Map<String, dynamic> json) {
    final isActive = json['isActive'];
    if (isActive is! bool) throw const FormatException('Invalid food isActive');
    final images = json['images'];
    if (images is! List) throw const FormatException('Invalid food images');
    return CatalogFood(
      id: _string(json, 'id'),
      name: _string(json, 'name'),
      isActive: isActive,
      category: CatalogCategory.fromJson(catalogJsonObject(json['category'])),
      defaultUnit: UnitMeasure.fromJson(
        json['defaultUnit'],
        json['defaultCustomUnit'],
      ),
      hasImages: images.isNotEmpty,
      description: _optionalString(json, 'description'),
      groupId: _optionalString(json, 'groupId'),
    );
  }
}

/// Feature-local until the app owner publishes a shared pagination contract.
/// UI uses pageSize/items; only the repository deals with BE limit/data.
@immutable
class PageResult<T> {
  PageResult({
    required List<T> items,
    required this.page,
    required this.pageSize,
    required this.total,
  }) : items = List.unmodifiable(items);

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;

  int get totalPages => (total / pageSize).ceil();
  bool get hasNextPage => page < totalPages;
  bool get hasPreviousPage => page > 1;

  factory PageResult.fromJson(
    Object? value,
    T Function(Map<String, dynamic>) decode,
  ) {
    final json = catalogJsonObject(value);
    final data = json['data'];
    final meta = catalogJsonObject(json['meta']);
    final page = meta['page'];
    final limit = meta['limit'];
    final total = meta['total'];
    final totalPages = meta['totalPages'];
    if (data is! List ||
        page is! int ||
        page < 1 ||
        limit is! int ||
        limit < 1 ||
        limit > 100 ||
        total is! int ||
        total < 0 ||
        totalPages is! int ||
        totalPages != (total / limit).ceil()) {
      throw const FormatException('Invalid catalog pagination');
    }
    if (data.length > limit || data.length > total) {
      throw const FormatException('Invalid catalog item count');
    }
    return PageResult(
      items: data.map((item) => decode(catalogJsonObject(item))).toList(),
      page: page,
      pageSize: limit,
      total: total,
    );
  }
}

@immutable
class CatalogQuery {
  const CatalogQuery({
    this.page = 1,
    this.pageSize = 20,
    this.search = '',
    this.groupId,
    this.categoryId,
  });

  final int page;
  final int pageSize;
  final String search;
  final String? groupId;
  final String? categoryId;

  CatalogQuery copyWith({
    int? page,
    String? search,
    String? categoryId,
    bool clearCategory = false,
  }) => CatalogQuery(
    page: page ?? this.page,
    pageSize: pageSize,
    search: search ?? this.search,
    groupId: groupId,
    categoryId: clearCategory ? null : categoryId ?? this.categoryId,
  );
}

Map<String, dynamic> catalogJsonObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map && value.keys.every((key) => key is String)) {
    return Map<String, dynamic>.from(value);
  }
  throw const FormatException('Expected catalog object');
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Invalid catalog field: $key');
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid optional catalog field: $key');
}
