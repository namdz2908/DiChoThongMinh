import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';

final shoppingMember = ShoppingMembership(
  groupId: 'group-1',
  userId: 'user-1',
  isLeader: false,
  members: const [
    ShoppingMember(userId: 'user-1', displayName: 'Tính'),
    ShoppingMember(userId: 'user-2', displayName: 'Minh'),
  ],
);
final shoppingLeader = ShoppingMembership(
  groupId: 'group-1',
  userId: 'user-1',
  isLeader: true,
  members: shoppingMember.members,
);
Map<String, dynamic> shoppingItemJson({
  String status = 'PENDING',
  String id = 'item-1',
}) => {
  'id': id,
  'listId': 'list-1',
  'foodId': 'food-1',
  'unitId': 'unit-1',
  'food': {'id': 'food-1', 'name': 'Cà rốt', 'isActive': true},
  'unit': {'id': 'unit-1', 'name': 'Kilôgam', 'abbreviation': 'kg'},
  'productId': null,
  'product': null,
  'quantityPlanned': '1.25',
  'estimatedUnitPrice': '20000.50',
  'quantityPurchased': status == 'PURCHASED' ? '1.5' : null,
  'actualUnitPrice': status == 'PURCHASED' ? '21000' : null,
  'status': status,
  'note': null,
};
Map<String, dynamic> shoppingListJson({
  String status = 'OPEN',
  List<Map<String, dynamic>>? items,
}) => {
  'id': 'list-1',
  'groupId': 'group-1',
  'createdByUserId': 'user-1',
  'assignedToUserId': null,
  'name': 'Đi chợ cuối tuần',
  'plannedDate': '2026-12-20T00:00:00.000Z',
  'budgetAmount': '100000.25',
  'currency': 'VND',
  'status': status,
  'note': null,
  'items': items ?? [shoppingItemJson()],
  'createdAt': '2026-12-19T00:00:00.000Z',
  'updatedAt': '2026-12-19T00:00:00.000Z',
};
Map<String, dynamic> shoppingPageJson(
  List<Object?> data, {
  int page = 1,
  int pageSize = 20,
  int? total,
}) => {
  'data': data,
  'meta': {'page': page, 'pageSize': pageSize, 'total': total ?? data.length},
};

class TestShoppingRepository implements ShoppingRepository {
  Map<String, dynamic> data = shoppingListJson();
  final calls = <String>[];
  final queries = <ShoppingQuery>[];
  Object? readError;
  Object? writeError;
  bool deleted = false;
  CreateShoppingList? lastCreate;
  UpdateShoppingList? lastUpdate;
  CreateShoppingItem? lastAdd;
  UpdateShoppingItem? lastItemUpdate;
  String? lastAssignee;
  Completer<ShoppingList>? createPending;
  Future<PageResult<ShoppingList>> Function(ShoppingQuery)? onLists;
  ShoppingList get list => ShoppingList.fromJson(data);
  void _read() {
    if (readError case final Object error) throw error;
  }

  void _write() {
    if (writeError case final Object error) throw error;
  }

  @override
  Future<PageResult<ShoppingList>> getLists(ShoppingQuery query) async {
    calls.add('lists');
    queries.add(query);
    _read();
    if (onLists != null) return onLists!(query);
    final matches =
        !deleted && (query.status == null || query.status == list.status);
    return PageResult(
      items: matches ? [list] : [],
      page: query.page,
      pageSize: query.pageSize,
      total: matches ? 1 : 0,
    );
  }

  @override
  Future<ShoppingList> getList(String id) async {
    calls.add('detail');
    _read();
    if (deleted) throw const ApiException('missing', statusCode: 404);
    return list;
  }

  @override
  Future<ShoppingList> create(CreateShoppingList draft) async {
    calls.add('create');
    lastCreate = draft;
    _write();
    data = {
      ...shoppingListJson(items: []),
      'budgetAmount': null,
      ...draft.toJson(),
    };
    return createPending?.future ?? Future.value(list);
  }

  @override
  Future<ShoppingList> update(String id, UpdateShoppingList patch) async {
    calls.add('update');
    lastUpdate = patch;
    _write();
    data = {...data, ...patch.toJson()};
    return list;
  }

  @override
  Future<void> remove(String id) async {
    calls.add('remove');
    _write();
    deleted = true;
  }

  @override
  Future<ShoppingList> assign(String id, String? userId) async {
    calls.add('assign');
    lastAssignee = userId;
    _write();
    data = {...data, 'assignedToUserId': userId};
    return list;
  }

  @override
  Future<ShoppingList> transition(String id, ShoppingListStatus status) async {
    calls.add('transition:${status.name}');
    _write();
    data = {...data, 'status': status.name};
    return list;
  }

  @override
  Future<ShoppingItem> addItem(String listId, CreateShoppingItem draft) async {
    calls.add('addItem');
    lastAdd = draft;
    _write();
    final json = {...shoppingItemJson(id: 'item-new'), ...draft.toJson()};
    data = {
      ...data,
      'items': [...(data['items'] as List), json],
    };
    return ShoppingItem.fromJson(json);
  }

  @override
  Future<ShoppingItem> updateItem(
    String listId,
    String id,
    UpdateShoppingItem patch,
  ) async {
    calls.add('updateItem');
    lastItemUpdate = patch;
    _write();
    final items = List<Map<String, dynamic>>.from(data['items'] as List);
    final index = items.indexWhere((item) => item['id'] == id);
    final updated = {...items[index], ...patch.toJson()};
    if (patch.status == ShoppingItemStatus.PENDING ||
        patch.status == ShoppingItemStatus.CANCELLED) {
      updated['quantityPurchased'] = null;
      updated['actualUnitPrice'] = null;
    }
    if (patch.foodId != null) {
      updated['food'] = {
        'id': patch.foodId,
        'name': 'Cà rốt',
        'isActive': true,
      };
    }
    items[index] = updated;
    data = {...data, 'items': items};
    return ShoppingItem.fromJson(updated);
  }

  @override
  Future<void> removeItem(String listId, String id) async {
    calls.add('removeItem');
    _write();
    data = {
      ...data,
      'items': (data['items'] as List)
          .where((item) => (item as Map)['id'] != id)
          .toList(),
    };
  }
}
