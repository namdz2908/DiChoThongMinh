import 'dart:async';

import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';

const testMembership = FridgeMembership(
  groupId: 'group-1',
  userId: 'creator-1',
  isLeader: false,
);
Map<String, dynamic> fridgeFoodJson() => {
  'id': 'food-1',
  'name': 'Cà rốt',
  'category': {'id': 'category-1', 'name': 'Rau củ'},
};
Map<String, dynamic> fridgeUnitJson() => {
  'id': 'unit-1',
  'name': 'Kilôgam',
  'abbreviation': 'kg',
};
Map<String, dynamic> fridgeItemJson({String quantity = '1.25'}) => {
  'id': 'lot-1',
  'food': fridgeFoodJson(),
  'unit': fridgeUnitJson(),
  'quantity': quantity,
  'expiryStatus': 'EXPIRING',
  'expiryDate': '2026-12-20T00:00:00.000Z',
  'daysUntilExpiry': 1,
  'storageLocation': 'Ngăn mát',
  'note': null,
  'createdByUserId': 'creator-1',
  'addedAt': '2026-12-18T03:00:00.000Z',
  'updatedAt': '2026-12-18T03:00:00.000Z',
};
Map<String, dynamic> inventoryEventJson() => {
  'id': 'event-1',
  'eventType': 'CONSUMED',
  'quantityDelta': '-0.25',
  'occurredAt': '2026-12-19T03:00:00.000Z',
  'food': fridgeFoodJson(),
  'fridgeItemId': 'lot-1',
  'fridgeItem': {'id': 'lot-1', 'unit': fridgeUnitJson()},
  'actor': {'id': 'creator-1', 'fullName': 'Người dùng thử'},
  'note': null,
};
Map<String, dynamic> summaryJson() => {
  'food': fridgeFoodJson(),
  'unit': fridgeUnitJson(),
  'totalQuantity': '1.25',
  'lotCount': 1,
  'expiryStatus': 'EXPIRING',
  'nearestExpiryDate': '2026-12-20T00:00:00.000Z',
  'daysUntilNearestExpiry': 1,
};
Map<String, dynamic> fridgePageJson(
  List<Object?> items, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) => {
  'data': items,
  'meta': {'page': page, 'pageSize': pageSize, 'total': total ?? items.length},
};

class TestFridgeRepository implements FridgeRepository {
  final calls = <String>[];
  final queries = <FridgeQuery>[];
  final historyQueries = <InventoryQuery>[];
  @override
  Future<InventoryStatistics> getStatistics(InventoryQuery query) async {
    calls.add('statistics');
    _read();
    return const InventoryStatistics(
      consumed: 1,
      discarded: 0,
      expired: 0,
      adjusted: 0,
    );
  }

  Object? readFailure;
  Object? writeFailure;
  FridgeItem item = FridgeItem.fromJson(fridgeItemJson());
  Future<PageResult<FridgeItem>> Function(FridgeQuery)? onList;
  Completer<FridgeItem>? createPending;
  CreateFridgeItem? lastCreate;
  UpdateFridgeItem? lastUpdate;
  List<CreateFridgeItem>? lastBulk;
  String? lastQuantity;
  bool removed = false;
  void _read() {
    if (readFailure case final Object error) throw error;
  }

  void _write() {
    if (writeFailure case final Object error) throw error;
  }

  @override
  Future<PageResult<FridgeItem>> getItems(FridgeQuery query) async {
    calls.add('list');
    queries.add(query);
    _read();
    if (onList != null) return onList!(query);
    final items = removed || query.search.isNotEmpty ? <FridgeItem>[] : [item];
    return PageResult(
      items: items,
      page: query.page,
      pageSize: query.pageSize,
      total: items.length,
    );
  }

  @override
  Future<FridgeDetail> getDetail(String id) async {
    calls.add('detail');
    _read();
    return FridgeDetail(
      item: item,
      recentEvents: [InventoryEvent.fromJson(inventoryEventJson())],
    );
  }

  @override
  Future<FridgeOverview> getOverview(int days) async {
    calls.add('overview');
    _read();
    return FridgeOverview(
      summary: [FridgeSummary.fromJson(summaryJson())],
      expiring: [item],
      days: days,
    );
  }

  @override
  Future<PageResult<InventoryEvent>> getHistory(InventoryQuery query) async {
    calls.add('history');
    historyQueries.add(query);
    _read();
    return PageResult(
      items: [InventoryEvent.fromJson(inventoryEventJson())],
      page: query.page,
      pageSize: query.pageSize,
      total: 1,
    );
  }

  @override
  Future<FridgeItem> create(CreateFridgeItem draft) async {
    calls.add('create');
    lastCreate = draft;
    _write();
    return createPending?.future ?? Future.value(item);
  }

  @override
  Future<List<FridgeItem>> createMany(List<CreateFridgeItem> items) async {
    calls.add('bulk');
    lastBulk = items;
    _write();
    return items.map((_) => item).toList();
  }

  @override
  Future<FridgeItem> update(String id, UpdateFridgeItem changes) async {
    calls.add('update');
    lastUpdate = changes;
    _write();
    return item;
  }

  @override
  Future<FridgeItem> consume(String id, String quantity, {String? note}) async {
    calls.add('consume');
    lastQuantity = quantity;
    _write();
    item = FridgeItem.fromJson(fridgeItemJson(quantity: '1'));
    return item;
  }

  @override
  Future<FridgeItem> discard(
    String id, {
    String? quantity,
    String? note,
  }) async {
    calls.add('discard');
    lastQuantity = quantity;
    _write();
    return item;
  }

  @override
  Future<void> consumeByFood({
    required String foodId,
    required String? unitId,
    String? customUnit,
    required String quantity,
    String? note,
  }) async {
    calls.add('consumeByFood');
    lastQuantity = quantity;
    _write();
  }

  @override
  Future<void> remove(String id) async {
    calls.add('remove');
    _write();
    removed = true;
  }
}
