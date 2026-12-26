// Preserve uppercase backend enum names as required by the frontend contract.
// ignore_for_file: constant_identifier_names

import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';

enum FridgeExpiryStatus { EXPIRED, EXPIRING, FRESH, NO_EXPIRY }

enum InventoryEventType { CONSUMED, DISCARDED, EXPIRED, ADJUSTED }

String expiryLabel(FridgeExpiryStatus status) => switch (status) {
  FridgeExpiryStatus.EXPIRED => 'Đã hết hạn',
  FridgeExpiryStatus.EXPIRING => 'Sắp hết hạn',
  FridgeExpiryStatus.FRESH => 'Còn hạn',
  FridgeExpiryStatus.NO_EXPIRY => 'Không có hạn dùng',
};

String eventLabel(InventoryEventType type) => switch (type) {
  InventoryEventType.CONSUMED => 'Đã tiêu thụ',
  InventoryEventType.DISCARDED => 'Đã bỏ',
  InventoryEventType.EXPIRED => 'Bỏ do hết hạn',
  InventoryEventType.ADJUSTED => 'Điều chỉnh',
};

@immutable
class FridgeMembership {
  const FridgeMembership({
    required this.groupId,
    required this.userId,
    required this.isLeader,
  });
  final String groupId;
  final String userId;
  final bool isLeader;
  bool canDelete(FridgeItem item) => isLeader || item.createdByUserId == userId;
}

/// Exact thousandths, including on Flutter Web. No double arithmetic.
BigInt quantityThousandths(String value) {
  if (!RegExp(r'^-?\d+(\.\d{1,3})?$').hasMatch(value)) {
    throw const FormatException('Invalid decimal quantity');
  }
  final negative = value.startsWith('-');
  final parts = (negative ? value.substring(1) : value).split('.');
  final scaled =
      BigInt.parse(parts.first) * BigInt.from(1000) +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(3, '0'));
  return negative ? -scaled : scaled;
}

String? validateFridgeQuantity(
  String? value, {
  bool allowZero = false,
  String? maximum,
}) {
  final text = value?.trim() ?? '';
  if (!RegExp(r'^\d{1,9}(\.\d{1,3})?$').hasMatch(text)) {
    return 'Nhập số với dấu chấm, tối đa 9 chữ số nguyên và 3 số thập phân.';
  }
  final quantity = quantityThousandths(text);
  if (!allowZero && quantity == BigInt.zero) return 'Số lượng phải lớn hơn 0.';
  if (maximum != null && quantity > quantityThousandths(maximum)) {
    return 'Số lượng vượt quá tồn kho ($maximum).';
  }
  return null;
}

bool isDateOnly(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parts = value.split('-').map(int.parse).toList();
  final date = DateTime.utc(parts[0], parts[1], parts[2]);
  return parts[0] >= 1 &&
      date.year == parts[0] &&
      date.month == parts[1] &&
      date.day == parts[2];
}

/// Prisma @db.Date is serialized at UTC midnight; retain the calendar date.
String? fridgeDateOnly(Object? value) {
  if (value == null) return null;
  if (value is! String ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}(T00:00:00(\.0{1,6})?Z)?$').hasMatch(value) ||
      !isDateOnly(value.substring(0, 10))) {
    throw const FormatException('Invalid fridge date');
  }
  return value.substring(0, 10);
}

@immutable
class FridgeFood {
  const FridgeFood({
    required this.id,
    required this.name,
    required this.category,
  });
  final String id;
  final String name;
  final CatalogCategory category;
  factory FridgeFood.fromJson(Map<String, dynamic> json) => FridgeFood(
    id: fridgeString(json, 'id'),
    name: fridgeString(json, 'name'),
    category: CatalogCategory.fromJson(catalogJsonObject(json['category'])),
  );
}

@immutable
class FridgeItem {
  const FridgeItem({
    required this.id,
    required this.food,
    required this.unit,
    required this.quantity,
    required this.expiryStatus,
    required this.addedAt,
    required this.updatedAt,
    this.expiryDate,
    this.daysUntilExpiry,
    this.storageLocation,
    this.note,
    this.createdByUserId,
  });
  final String id;
  final FridgeFood food;
  final UnitMeasure unit;
  final String quantity;
  final FridgeExpiryStatus expiryStatus;
  final String? expiryDate;
  final int? daysUntilExpiry;
  final String? storageLocation;
  final String? note;
  final String? createdByUserId;
  final DateTime addedAt;
  final DateTime updatedAt;
  bool get hasStock => quantityThousandths(quantity) > BigInt.zero;

  factory FridgeItem.fromJson(Map<String, dynamic> json) => FridgeItem(
    id: fridgeString(json, 'id'),
    food: FridgeFood.fromJson(catalogJsonObject(json['food'])),
    unit: UnitMeasure.fromJson(json['unit'], json['customUnit']),
    quantity: fridgeDecimal(json, 'quantity'),
    expiryStatus: fridgeEnum(FridgeExpiryStatus.values, json['expiryStatus']),
    expiryDate: fridgeDateOnly(json['expiryDate']),
    daysUntilExpiry: fridgeNullableInt(json['daysUntilExpiry']),
    storageLocation: fridgeOptionalString(json['storageLocation']),
    note: fridgeOptionalString(json['note']),
    createdByUserId: fridgeOptionalString(json['createdByUserId']),
    addedAt: fridgeTimestamp(json['addedAt']),
    updatedAt: fridgeTimestamp(json['updatedAt']),
  );
}

@immutable
class InventoryEvent {
  const InventoryEvent({
    required this.id,
    required this.type,
    required this.quantityDelta,
    required this.occurredAt,
    this.food,
    this.unit,
    this.fridgeItemId,
    this.actorName,
    this.note,
  });
  final String id;
  final InventoryEventType type;
  final String quantityDelta;
  final DateTime occurredAt;
  final FridgeFood? food;
  final UnitMeasure? unit;
  final String? fridgeItemId;
  final String? actorName;
  final String? note;
  factory InventoryEvent.fromJson(Map<String, dynamic> json) {
    final lot = json['fridgeItem'] == null
        ? null
        : catalogJsonObject(json['fridgeItem']);
    final actor = json['actor'] == null
        ? null
        : catalogJsonObject(json['actor']);
    return InventoryEvent(
      id: fridgeString(json, 'id'),
      type: fridgeEnum(InventoryEventType.values, json['eventType']),
      quantityDelta: fridgeDecimal(json, 'quantityDelta', signed: true),
      occurredAt: fridgeTimestamp(json['occurredAt']),
      food: json['food'] == null
          ? null
          : FridgeFood.fromJson(catalogJsonObject(json['food'])),
      unit: lot == null
          ? null
          : UnitMeasure.fromJson(lot['unit'], lot['customUnit']),
      fridgeItemId: fridgeOptionalString(json['fridgeItemId']),
      actorName: actor == null ? null : fridgeString(actor, 'fullName'),
      note: fridgeOptionalString(json['note']),
    );
  }
}

@immutable
class FridgeDetail {
  FridgeDetail({required this.item, required List<InventoryEvent> recentEvents})
    : recentEvents = List.unmodifiable(recentEvents);
  final FridgeItem item;
  final List<InventoryEvent> recentEvents;
  factory FridgeDetail.fromJson(Map<String, dynamic> json) => FridgeDetail(
    item: FridgeItem.fromJson(json),
    recentEvents: fridgeList(json['recentEvents'], InventoryEvent.fromJson),
  );
}

@immutable
class FridgeSummary {
  const FridgeSummary({
    required this.food,
    required this.unit,
    required this.totalQuantity,
    required this.lotCount,
    required this.status,
    this.nearestExpiryDate,
  });
  final FridgeFood food;
  final UnitMeasure unit;
  final String totalQuantity;
  final int lotCount;
  final FridgeExpiryStatus status;
  final String? nearestExpiryDate;
  factory FridgeSummary.fromJson(Map<String, dynamic> json) => FridgeSummary(
    food: FridgeFood.fromJson(catalogJsonObject(json['food'])),
    unit: UnitMeasure.fromJson(json['unit'], json['customUnit']),
    totalQuantity: fridgeDecimal(json, 'totalQuantity'),
    lotCount: fridgeInt(json['lotCount'], minimum: 0),
    status: fridgeEnum(FridgeExpiryStatus.values, json['expiryStatus']),
    nearestExpiryDate: fridgeDateOnly(json['nearestExpiryDate']),
  );
}

@immutable
class InventoryStatistics {
  const InventoryStatistics({
    required this.consumed,
    required this.discarded,
    required this.expired,
    required this.adjusted,
  });
  final int consumed;
  final int discarded;
  final int expired;
  final int adjusted;
  factory InventoryStatistics.fromJson(Map<String, dynamic> json) {
    final summary = catalogJsonObject(json['summary']);
    int count(String key) =>
        fridgeInt(catalogJsonObject(summary[key])['eventCount'], minimum: 0);
    // BE totals group by food/event, not unit. Only event counts are comparable.
    return InventoryStatistics(
      consumed: count('consumed'),
      discarded: count('discarded'),
      expired: count('expired'),
      adjusted: count('adjusted'),
    );
  }
}

@immutable
class FridgeOverview {
  FridgeOverview({
    required List<FridgeSummary> summary,
    required List<FridgeItem> expiring,
    required this.days,
  }) : summary = List.unmodifiable(summary),
       expiring = List.unmodifiable(expiring);
  final List<FridgeSummary> summary;
  final List<FridgeItem> expiring;
  final int days;
}

@immutable
class FridgeQuery {
  const FridgeQuery({
    this.page = 1,
    this.pageSize = 20,
    this.search = '',
    this.foodId,
    this.categoryId,
    this.storageLocation = '',
    this.status,
    this.expiringWithinDays = 3,
    this.includeEmpty = false,
    this.sortBy = 'expiryDate',
    this.sortOrder = 'asc',
  });
  final int page;
  final int pageSize;
  final String search;
  final String? foodId;
  final String? categoryId;
  final String storageLocation;
  final FridgeExpiryStatus? status;
  final int expiringWithinDays;
  final bool includeEmpty;
  final String sortBy;
  final String sortOrder;
  FridgeQuery searching(String value) => FridgeQuery(
    pageSize: pageSize,
    search: value,
    foodId: foodId,
    categoryId: categoryId,
    storageLocation: storageLocation,
    status: status,
    expiringWithinDays: expiringWithinDays,
    includeEmpty: includeEmpty,
    sortBy: sortBy,
    sortOrder: sortOrder,
  );
  FridgeQuery filteringStatus(FridgeExpiryStatus? value) => FridgeQuery(
    pageSize: pageSize,
    search: search,
    foodId: foodId,
    categoryId: categoryId,
    storageLocation: storageLocation,
    status: value,
    expiringWithinDays: expiringWithinDays,
    includeEmpty: includeEmpty,
    sortBy: sortBy,
    sortOrder: sortOrder,
  );
  FridgeQuery atPage(int value) => FridgeQuery(
    page: value,
    pageSize: pageSize,
    search: search,
    foodId: foodId,
    categoryId: categoryId,
    storageLocation: storageLocation,
    status: status,
    expiringWithinDays: expiringWithinDays,
    includeEmpty: includeEmpty,
    sortBy: sortBy,
    sortOrder: sortOrder,
  );
  Map<String, Object> toQuery() => {
    'page': page,
    'pageSize': pageSize,
    if (search.trim().isNotEmpty) 'search': search.trim(),
    'foodId': ?foodId,
    'categoryId': ?categoryId,
    if (storageLocation.trim().isNotEmpty)
      'storageLocation': storageLocation.trim(),
    if (status != null) 'status': status!.name,
    'expiringWithinDays': expiringWithinDays,
    'includeEmpty': includeEmpty.toString(),
    'sortBy': sortBy,
    'sortOrder': sortOrder,
  };
}

@immutable
class InventoryQuery {
  const InventoryQuery({
    this.page = 1,
    this.pageSize = 20,
    this.foodId,
    this.fridgeItemId,
    this.eventType,
    this.from,
    this.to,
  });
  final int page;
  final int pageSize;
  final String? foodId;
  final String? fridgeItemId;
  final InventoryEventType? eventType;
  final DateTime? from;
  final DateTime? to;
  InventoryQuery atPage(int value) => InventoryQuery(
    page: value,
    pageSize: pageSize,
    foodId: foodId,
    fridgeItemId: fridgeItemId,
    eventType: eventType,
    from: from,
    to: to,
  );
  Map<String, Object> toQuery() => {
    'page': page,
    'pageSize': pageSize,
    'foodId': ?foodId,
    'fridgeItemId': ?fridgeItemId,
    if (eventType != null) 'eventType': eventType!.name,
    if (from != null) 'from': from!.toUtc().toIso8601String(),
    if (to != null) 'to': to!.toUtc().toIso8601String(),
  };
}

@immutable
class CreateFridgeItem {
  const CreateFridgeItem({
    required this.foodId,
    required this.unitId,
    required this.quantity,
    this.customUnit,
    this.expiryDate,
    this.storageLocation,
    this.note,
  });
  final String foodId;
  final String? unitId;
  final String? customUnit;
  final String quantity;
  final String? expiryDate;
  final String? storageLocation;
  final String? note;
  Map<String, Object?> toJson() {
    validateWriteQuantity(quantity);
    _validateUnitSelection(unitId, customUnit);
    if (expiryDate != null && !isDateOnly(expiryDate!)) {
      throw const FormatException('Ngày không hợp lệ.');
    }
    return {
      'foodId': foodId,
      if (unitId != null) 'unitId': unitId,
      if (customUnit != null) 'customUnit': customUnit,
      'quantity': quantity.trim(),
      'expiryDate': ?expiryDate,
      'storageLocation': ?storageLocation,
      'note': ?note,
    };
  }
}

/// Distinguish an omitted PATCH field from an explicit null (clear).
@immutable
class FridgeChange<T> {
  const FridgeChange.unchanged() : changed = false, value = null;
  const FridgeChange.set(this.value) : changed = true;
  final bool changed;
  final T? value;
}

@immutable
class UpdateFridgeItem {
  const UpdateFridgeItem({
    this.quantity,
    this.unit,
    this.expiryDate = const FridgeChange.unchanged(),
    this.storageLocation = const FridgeChange.unchanged(),
    this.note = const FridgeChange.unchanged(),
  });
  final String? quantity;
  final UnitMeasure? unit;
  final FridgeChange<String> expiryDate;
  final FridgeChange<String> storageLocation;
  final FridgeChange<String> note;
  Map<String, Object?> toJson() {
    if (quantity != null) validateWriteQuantity(quantity!, allowZero: true);
    if (expiryDate.changed &&
        expiryDate.value != null &&
        !isDateOnly(expiryDate.value!)) {
      throw const FormatException('Ngày không hợp lệ.');
    }
    final json = <String, Object?>{
      if (quantity != null) 'quantity': quantity!.trim(),
      if (unit != null) ...unit!.toRequestFields(),
      if (expiryDate.changed) 'expiryDate': expiryDate.value,
      if (storageLocation.changed) 'storageLocation': storageLocation.value,
      if (note.changed) 'note': note.value,
    };
    if (json.isEmpty) throw const FormatException('Chưa có thay đổi để lưu.');
    return json;
  }
}

void _validateUnitSelection(String? unitId, String? customUnit) {
  if ((unitId == null) == (customUnit == null) ||
      (unitId != null && unitId.trim().isEmpty) ||
      (customUnit != null && customUnit.trim().isEmpty)) {
    throw const FormatException('Chọn hoặc nhập đúng một đơn vị.');
  }
}

void validateWriteQuantity(String value, {bool allowZero = false}) {
  final error = validateFridgeQuantity(value, allowZero: allowZero);
  if (error != null) throw FormatException(error);
}

PageResult<T> fridgePage<T>(
  Object? value,
  T Function(Map<String, dynamic>) decode,
) {
  final json = catalogJsonObject(value);
  final meta = catalogJsonObject(json['meta']);
  final page = fridgeInt(meta['page'], minimum: 1);
  final size = fridgeInt(meta['pageSize'], minimum: 1);
  final total = fridgeInt(meta['total'], minimum: 0);
  final items = fridgeList(json['data'], decode);
  if (size > 100 || items.length > size || items.length > total) {
    throw const FormatException('Invalid fridge pagination');
  }
  return PageResult(items: items, page: page, pageSize: size, total: total);
}

List<T> fridgeList<T>(Object? value, T Function(Map<String, dynamic>) decode) {
  if (value is! List) throw const FormatException('Expected fridge list');
  return value.map((item) => decode(catalogJsonObject(item))).toList();
}

String fridgeString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Invalid fridge field: $key');
}

String? fridgeOptionalString(Object? value) {
  if (value == null || value is String) return value as String?;
  throw const FormatException('Invalid optional fridge string');
}

String fridgeDecimal(
  Map<String, dynamic> json,
  String key, {
  bool signed = false,
}) {
  final text = fridgeString(json, key);
  final scaled = quantityThousandths(text);
  if (!signed && scaled < BigInt.zero) {
    throw const FormatException('Negative stock');
  }
  return text;
}

int fridgeInt(Object? value, {required int minimum}) {
  if (value is int && value >= minimum) return value;
  throw const FormatException('Invalid fridge integer');
}

int? fridgeNullableInt(Object? value) {
  if (value == null || value is int) return value as int?;
  throw const FormatException('Invalid optional fridge integer');
}

DateTime fridgeTimestamp(Object? value) {
  if (value is String && RegExp(r'T.*(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    final date = DateTime.tryParse(value);
    if (date != null) return date;
  }
  throw const FormatException('Invalid fridge timestamp');
}

T fridgeEnum<T extends Enum>(List<T> values, Object? value) {
  for (final item in values) {
    if (item.name == value) return item;
  }
  throw const FormatException('Unknown fridge enum');
}
