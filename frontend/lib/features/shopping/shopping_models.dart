// Wire enum values match the backend contract.
// ignore_for_file: constant_identifier_names

import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';

enum ShoppingListStatus { OPEN, COMPLETED, ARCHIVED }

enum ShoppingItemStatus { PENDING, PURCHASED, CANCELLED }

String shoppingListStatusLabel(ShoppingListStatus value) => switch (value) {
  ShoppingListStatus.OPEN => 'Đang mở',
  ShoppingListStatus.COMPLETED => 'Đã hoàn tất',
  ShoppingListStatus.ARCHIVED => 'Đã lưu trữ',
};
String shoppingItemStatusLabel(ShoppingItemStatus value) => switch (value) {
  ShoppingItemStatus.PENDING => 'Chờ mua',
  ShoppingItemStatus.PURCHASED => 'Đã mua',
  ShoppingItemStatus.CANCELLED => 'Đã hủy',
};

@immutable
class ShoppingMember {
  const ShoppingMember({required this.userId, required this.displayName});
  final String userId;
  final String displayName;
}

@immutable
class ShoppingMembership {
  ShoppingMembership({
    required this.groupId,
    required this.userId,
    required this.isLeader,
    List<ShoppingMember> members = const [],
  }) : members = List.unmodifiable(members) {
    if (members.map((member) => member.userId).toSet().length !=
        members.length) {
      throw ArgumentError('Duplicate shopping members');
    }
  }
  final String groupId;
  final String userId;
  final bool isLeader;
  final List<ShoppingMember> members;
  String assigneeLabel(String? id) {
    if (id == null) return 'Chưa phân công';
    for (final member in members) {
      if (member.userId == id) return member.displayName;
    }
    return 'Người mua chưa có trong thông tin nhóm';
  }
}

/// No double conversions: the DB stores quantity Decimal(12,3), money (12,2).
BigInt shoppingScaledDecimal(String value, int places) {
  if (!RegExp('^\\d+(\\.\\d{1,$places})?\$').hasMatch(value)) {
    throw const FormatException('Invalid shopping decimal');
  }
  final parts = value.split('.');
  return BigInt.parse(parts[0]) * BigInt.from(10).pow(places) +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(places, '0'));
}

String? validateShoppingDecimal(
  String? value, {
  required bool money,
  bool required = false,
  bool positive = false,
}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'Vui lòng nhập số lượng.' : null;
  final places = money ? 2 : 3;
  final digits = 12 - places;
  if (!RegExp('^\\d{1,$digits}(\\.\\d{1,$places})?\$').hasMatch(text)) {
    return 'Dùng dấu chấm, tối đa $digits chữ số nguyên và $places số thập phân.';
  }
  if (positive && shoppingScaledDecimal(text, places) == BigInt.zero) {
    return 'Số lượng phải lớn hơn 0.';
  }
  return null;
}

bool shoppingValidDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parts = value.split('-').map(int.parse).toList();
  final date = DateTime.utc(parts[0], parts[1], parts[2]);
  return parts[0] >= 1 &&
      date.year == parts[0] &&
      date.month == parts[1] &&
      date.day == parts[2];
}

String shoppingDate(Object? value) {
  if (value is! String ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}(T00:00:00(\.0{1,6})?Z)?$').hasMatch(value) ||
      !shoppingValidDate(value.substring(0, 10))) {
    throw const FormatException('Invalid shopping date');
  }
  return value.substring(0, 10);
}

@immutable
class ShoppingFood {
  const ShoppingFood({
    required this.id,
    required this.name,
    required this.isActive,
  });
  final String id;
  final String name;
  final bool isActive;
  factory ShoppingFood.fromJson(Map<String, dynamic> json) {
    final active = json['isActive'];
    if (active is! bool) throw const FormatException('Invalid food isActive');
    return ShoppingFood(
      id: shoppingString(json, 'id'),
      name: shoppingString(json, 'name'),
      isActive: active,
    );
  }
}

@immutable
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.listId,
    required this.food,
    required this.unit,
    required this.quantityPlanned,
    required this.status,
    this.productId,
    this.productBrand,
    this.estimatedUnitPrice,
    this.quantityPurchased,
    this.actualUnitPrice,
    this.note,
  });
  final String id;
  final String listId;
  final ShoppingFood food;
  final UnitMeasure unit;
  final String? productId;
  final String? productBrand;
  final String quantityPlanned;
  final String? estimatedUnitPrice;
  final String? quantityPurchased;
  final String? actualUnitPrice;
  final ShoppingItemStatus status;
  final String? note;
  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final product = json['product'] == null
        ? null
        : catalogJsonObject(json['product']);
    final item = ShoppingItem(
      id: shoppingString(json, 'id'),
      listId: shoppingString(json, 'listId'),
      food: ShoppingFood.fromJson(catalogJsonObject(json['food'])),
      unit: UnitMeasure.fromJson(json['unit'], json['customUnit']),
      productId: shoppingOptionalString(json['productId']),
      productBrand: product == null
          ? null
          : shoppingOptionalString(product['brand']),
      quantityPlanned: shoppingDecimal(
        json['quantityPlanned'],
        money: false,
        positive: true,
      ),
      estimatedUnitPrice: shoppingOptionalDecimal(
        json['estimatedUnitPrice'],
        money: true,
      ),
      quantityPurchased: shoppingOptionalDecimal(
        json['quantityPurchased'],
        money: false,
      ),
      actualUnitPrice: shoppingOptionalDecimal(
        json['actualUnitPrice'],
        money: true,
      ),
      status: shoppingEnum(ShoppingItemStatus.values, json['status']),
      note: shoppingOptionalString(json['note']),
    );
    if (item.status == ShoppingItemStatus.PURCHASED &&
        (item.quantityPurchased == null ||
            shoppingScaledDecimal(item.quantityPurchased!, 3) == BigInt.zero)) {
      throw const FormatException('Purchased quantity required');
    }
    return item;
  }
}

@immutable
class ShoppingList {
  ShoppingList({
    required this.id,
    required this.name,
    required this.plannedDate,
    required this.currency,
    required this.status,
    required List<ShoppingItem> items,
    required this.createdAt,
    required this.updatedAt,
    this.budgetAmount,
    this.assignedToUserId,
    this.note,
  }) : items = List.unmodifiable(items);
  final String id;
  final String name;
  final String plannedDate;
  final String currency;
  final ShoppingListStatus status;
  final List<ShoppingItem> items;
  final String? budgetAmount;
  final String? assignedToUserId;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
  bool get isOpen => status == ShoppingListStatus.OPEN;
  int get pendingCount =>
      items.where((item) => item.status == ShoppingItemStatus.PENDING).length;
  bool get canComplete => isOpen && pendingCount == 0;
  bool get canArchive => status != ShoppingListStatus.ARCHIVED;
  factory ShoppingList.fromJson(Map<String, dynamic> json) {
    final id = shoppingString(json, 'id');
    final itemsJson = json['items'];
    if (itemsJson is! List) {
      throw const FormatException('Missing shopping items');
    }
    final items = itemsJson
        .map((value) => ShoppingItem.fromJson(catalogJsonObject(value)))
        .toList();
    if (items.any((item) => item.listId != id) ||
        items.map((item) => item.id).toSet().length != items.length) {
      throw const FormatException('Invalid shopping item ownership');
    }
    final currency = shoppingString(json, 'currency');
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      throw const FormatException('Invalid shopping currency');
    }
    return ShoppingList(
      id: id,
      name: shoppingString(json, 'name'),
      plannedDate: shoppingDate(json['plannedDate']),
      currency: currency,
      status: shoppingEnum(ShoppingListStatus.values, json['status']),
      items: items,
      budgetAmount: shoppingOptionalDecimal(json['budgetAmount'], money: true),
      assignedToUserId: shoppingOptionalString(json['assignedToUserId']),
      note: shoppingOptionalString(json['note']),
      createdAt: shoppingTimestamp(json['createdAt']),
      updatedAt: shoppingTimestamp(json['updatedAt']),
    );
  }
}

@immutable
class ShoppingQuery {
  const ShoppingQuery({
    this.page = 1,
    this.pageSize = 20,
    this.status,
    this.from,
    this.to,
  });
  final int page;
  final int pageSize;
  final ShoppingListStatus? status;
  final String? from;
  final String? to;
  ShoppingQuery atPage(int value) => ShoppingQuery(
    page: value,
    pageSize: pageSize,
    status: status,
    from: from,
    to: to,
  );
  Map<String, Object> toQuery() {
    if (page < 1 ||
        pageSize < 1 ||
        pageSize > 100 ||
        (from != null && !shoppingValidDate(from!)) ||
        (to != null && !shoppingValidDate(to!)) ||
        (from != null && to != null && from!.compareTo(to!) > 0)) {
      throw const FormatException('Invalid shopping query');
    }
    return {
      'page': page,
      'pageSize': pageSize,
      if (status != null) 'status': status!.name,
      'from': ?from,
      'to': ?to,
    };
  }
}

@immutable
class ShoppingChange<T> {
  const ShoppingChange.unchanged() : changed = false, value = null;
  const ShoppingChange.set(this.value) : changed = true;
  final bool changed;
  final T? value;
}

@immutable
class CreateShoppingList {
  const CreateShoppingList({
    required this.name,
    required this.plannedDate,
    this.currency = 'VND',
    this.note,
    this.budgetAmount,
    this.assignedToUserId,
  });
  final String name;
  final String plannedDate;
  final String currency;
  final String? note;
  final String? budgetAmount;
  final String? assignedToUserId;
  Map<String, Object?> toJson() {
    validateShoppingListRequest(
      name: name,
      date: plannedDate,
      currency: currency,
      note: note,
      budget: budgetAmount,
    );
    return {
      'name': name.trim(),
      'plannedDate': plannedDate,
      'currency': currency,
      'note': ?note,
      'budgetAmount': ?budgetAmount,
      'assignedToUserId': ?assignedToUserId,
    };
  }
}

@immutable
class UpdateShoppingList {
  const UpdateShoppingList({
    this.name,
    this.plannedDate,
    this.currency,
    this.note = const ShoppingChange.unchanged(),
    this.budgetAmount = const ShoppingChange.unchanged(),
  });
  final String? name;
  final String? plannedDate;
  final String? currency;
  final ShoppingChange<String> note;
  final ShoppingChange<String> budgetAmount;
  Map<String, Object?> toJson() {
    validateShoppingListRequest(
      name: name,
      date: plannedDate,
      currency: currency,
      note: note.value,
      budget: budgetAmount.value,
    );
    return shoppingNonEmptyPatch({
      'name': ?name,
      'plannedDate': ?plannedDate,
      'currency': ?currency,
      if (note.changed) 'note': note.value,
      if (budgetAmount.changed) 'budgetAmount': budgetAmount.value,
    });
  }
}

@immutable
class CreateShoppingItem {
  const CreateShoppingItem({
    required this.foodId,
    required this.unitId,
    required this.quantityPlanned,
    this.customUnit,
    this.estimatedUnitPrice,
    this.note,
  });
  final String foodId;
  final String? unitId;
  final String? customUnit;
  final String quantityPlanned;
  final String? estimatedUnitPrice;
  final String? note;
  Map<String, Object?> toJson() {
    shoppingDecimal(quantityPlanned, money: false, positive: true);
    shoppingOptionalDecimal(estimatedUnitPrice, money: true);
    _validateUnitSelection(unitId, customUnit);
    if (note != null && note!.length > 1000) {
      throw const FormatException('Shopping note too long');
    }
    return {
      'foodId': foodId,
      if (unitId != null) 'unitId': unitId,
      if (customUnit != null) 'customUnit': customUnit,
      'quantityPlanned': quantityPlanned,
      'estimatedUnitPrice': ?estimatedUnitPrice,
      'note': ?note,
    };
  }
}

@immutable
class UpdateShoppingItem {
  const UpdateShoppingItem({
    this.foodId,
    this.unitId,
    this.customUnit = const ShoppingChange.unchanged(),
    this.unitChanged = false,
    this.quantityPlanned,
    this.status,
    this.productId = const ShoppingChange.unchanged(),
    this.estimatedUnitPrice = const ShoppingChange.unchanged(),
    this.quantityPurchased = const ShoppingChange.unchanged(),
    this.actualUnitPrice = const ShoppingChange.unchanged(),
    this.note = const ShoppingChange.unchanged(),
  });
  final String? foodId;
  final String? unitId;
  final ShoppingChange<String> customUnit;
  final bool unitChanged;
  final String? quantityPlanned;
  final ShoppingItemStatus? status;
  final ShoppingChange<String> productId;
  final ShoppingChange<String> estimatedUnitPrice;
  final ShoppingChange<String> quantityPurchased;
  final ShoppingChange<String> actualUnitPrice;
  final ShoppingChange<String> note;
  Map<String, Object?> toJson() {
    if (quantityPlanned != null) {
      shoppingDecimal(quantityPlanned, money: false, positive: true);
    }
    shoppingOptionalDecimal(estimatedUnitPrice.value, money: true);
    shoppingOptionalDecimal(quantityPurchased.value, money: false);
    shoppingOptionalDecimal(actualUnitPrice.value, money: true);
    if (status == ShoppingItemStatus.PURCHASED && quantityPurchased.changed) {
      shoppingDecimal(quantityPurchased.value, money: false, positive: true);
    }
    if (note.value != null && note.value!.length > 1000) {
      throw const FormatException('Shopping note too long');
    }
    if (unitChanged || unitId != null || customUnit.changed) {
      _validateUnitSelection(unitId, customUnit.value);
    }
    return shoppingNonEmptyPatch({
      'foodId': ?foodId,
      if (unitChanged || unitId != null || customUnit.changed) ...{
        'unitId': unitId,
        'customUnit': customUnit.value,
      },
      'quantityPlanned': ?quantityPlanned,
      if (status != null) 'status': status!.name,
      if (productId.changed) 'productId': productId.value,
      if (estimatedUnitPrice.changed)
        'estimatedUnitPrice': estimatedUnitPrice.value,
      if (quantityPurchased.changed &&
          (status == null || status == ShoppingItemStatus.PURCHASED))
        'quantityPurchased': quantityPurchased.value,
      if (actualUnitPrice.changed &&
          (status == null || status == ShoppingItemStatus.PURCHASED))
        'actualUnitPrice': actualUnitPrice.value,
      if (note.changed) 'note': note.value,
    });
  }
}

void _validateUnitSelection(String? unitId, String? customUnit) {
  if ((unitId == null) == (customUnit == null) ||
      (unitId != null && unitId.trim().isEmpty) ||
      (customUnit != null &&
          (customUnit.trim().isEmpty || customUnit.trim().length > 40))) {
    throw const FormatException('Chọn hoặc nhập đúng một đơn vị.');
  }
}

void validateShoppingListRequest({
  String? name,
  String? date,
  String? currency,
  String? note,
  String? budget,
}) {
  if (name != null && (name.trim().isEmpty || name.trim().length > 120)) {
    throw const FormatException('Invalid shopping name');
  }
  if (date != null && !shoppingValidDate(date)) {
    throw const FormatException('Invalid planned date');
  }
  if (currency != null && !RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
    throw const FormatException('Invalid currency');
  }
  if (note != null && note.length > 2000) {
    throw const FormatException('Shopping note too long');
  }
  shoppingOptionalDecimal(budget, money: true);
}

Map<String, Object?> shoppingNonEmptyPatch(Map<String, Object?> json) {
  if (json.isEmpty) throw const FormatException('Empty shopping patch');
  return json;
}

PageResult<ShoppingList> shoppingPage(Object? value) {
  final json = catalogJsonObject(value);
  final meta = catalogJsonObject(json['meta']);
  final page = meta['page'];
  final size = meta['pageSize'];
  final total = meta['total'];
  final data = json['data'];
  if (page is! int ||
      page < 1 ||
      size is! int ||
      size < 1 ||
      size > 100 ||
      total is! int ||
      total < 0 ||
      data is! List ||
      data.length > size ||
      data.length > total) {
    throw const FormatException('Invalid shopping pagination');
  }
  return PageResult(
    items: data
        .map((value) => ShoppingList.fromJson(catalogJsonObject(value)))
        .toList(),
    page: page,
    pageSize: size,
    total: total,
  );
}

String shoppingString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Invalid shopping field: $key');
}

String? shoppingOptionalString(Object? value) {
  if (value == null || value is String) return value as String?;
  throw const FormatException('Invalid shopping optional string');
}

String shoppingDecimal(
  Object? value, {
  required bool money,
  bool positive = false,
}) {
  if (value is! String ||
      value.isEmpty ||
      value != value.trim() ||
      validateShoppingDecimal(
            value,
            money: money,
            required: true,
            positive: positive,
          ) !=
          null) {
    throw const FormatException('Invalid shopping decimal');
  }
  return value;
}

String? shoppingOptionalDecimal(Object? value, {required bool money}) =>
    value == null ? null : shoppingDecimal(value, money: money);
T shoppingEnum<T extends Enum>(List<T> values, Object? value) {
  for (final item in values) {
    if (item.name == value) return item;
  }
  throw const FormatException('Unknown shopping enum');
}

DateTime shoppingTimestamp(Object? value) {
  if (value is String && RegExp(r'T.*(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw const FormatException('Invalid shopping timestamp');
}
