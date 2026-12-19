import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shopping_test_support.dart';

class _Storage extends TokenStorage {
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Object? body;
  int status = 200;
  bool offline = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException.connectionTimeout(
        requestOptions: options,
        timeout: const Duration(seconds: 12),
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late ApiClient api;
  late ShoppingRepository repository;
  setUp(() {
    adapter = _Adapter();
    api = ApiClient(tokenStorage: _Storage());
    api.dio.httpClientAdapter = adapter;
    repository = ApiShoppingRepository(api);
  });
  tearDown(() => api.dio.close(force: true));

  test(
    'list query uses pageSize/date-only/status and shared auth without groupId',
    () async {
      adapter.body = shoppingPageJson([shoppingListJson()], page: 2, total: 21);
      final page = await repository.getLists(
        const ShoppingQuery(
          page: 2,
          status: ShoppingListStatus.OPEN,
          from: '2026-12-01',
          to: '2026-12-31',
        ),
      );
      final request = adapter.requests.single;
      expect(request.uri.path, '/it4788/shopping-lists');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.queryParameters, {
        'page': 2,
        'pageSize': 20,
        'status': 'OPEN',
        'from': '2026-12-01',
        'to': '2026-12-31',
      });
      expect(page.items.single.plannedDate, '2026-12-20');
    },
  );
  test(
    'create sends direct contract and decimal strings with optional assignment',
    () async {
      adapter.body = shoppingListJson(items: []);
      await repository.create(
        const CreateShoppingList(
          name: ' Test ',
          plannedDate: '2026-12-20',
          budgetAmount: '100000.25',
          assignedToUserId: 'user-2',
        ),
      );
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.data, {
        'name': 'Test',
        'plannedDate': '2026-12-20',
        'currency': 'VND',
        'budgetAmount': '100000.25',
        'assignedToUserId': 'user-2',
      });
    },
  );
  test('metadata PATCH does not replace items or alter assignment', () async {
    adapter.body = shoppingListJson();
    await repository.update(
      'list-1',
      const UpdateShoppingList(
        budgetAmount: ShoppingChange.set(null),
        note: ShoppingChange.set(null),
      ),
    );
    expect(adapter.requests.single.method, 'PATCH');
    expect(adapter.requests.single.data, {'budgetAmount': null, 'note': null});
    expect(adapter.requests.single.uri.path, '/it4788/shopping-lists/list-1');
  });
  test(
    'assignee clear is explicit null on dedicated route; status is uppercase',
    () async {
      adapter.body = shoppingListJson();
      await repository.assign('list-1', null);
      await repository.transition('list-1', ShoppingListStatus.ARCHIVED);
      expect(
        adapter.requests[0].uri.path,
        '/it4788/shopping-lists/list-1/assignee',
      );
      expect(adapter.requests[0].data, {'assignedToUserId': null});
      expect(
        adapter.requests[1].uri.path,
        '/it4788/shopping-lists/list-1/status',
      );
      expect(adapter.requests[1].data, {'status': 'ARCHIVED'});
    },
  );
  test(
    'item create and update use correct paths and nullable PATCH fields',
    () async {
      adapter.body = shoppingItemJson();
      await repository.addItem(
        'list-1',
        const CreateShoppingItem(
          foodId: 'food-1',
          unitId: 'unit-1',
          quantityPlanned: '1.125',
          estimatedUnitPrice: '123.45',
        ),
      );
      expect(
        adapter.requests[0].uri.path,
        '/it4788/shopping-lists/list-1/items',
      );
      expect(adapter.requests[0].data, {
        'foodId': 'food-1',
        'unitId': 'unit-1',
        'quantityPlanned': '1.125',
        'estimatedUnitPrice': '123.45',
      });
      await repository.updateItem(
        'list-1',
        'item-1',
        const UpdateShoppingItem(
          estimatedUnitPrice: ShoppingChange.set(null),
          note: ShoppingChange.set(null),
        ),
      );
      expect(
        adapter.requests[1].uri.path,
        '/it4788/shopping-lists/list-1/items/item-1',
      );
      expect(adapter.requests[1].data, {
        'estimatedUnitPrice': null,
        'note': null,
      });
    },
  );
  test(
    'purchased payload sends actual quantity and price without coercion',
    () async {
      adapter.body = shoppingItemJson(status: 'PURCHASED');
      await repository.updateItem(
        'list-1',
        'item-1',
        const UpdateShoppingItem(
          status: ShoppingItemStatus.PURCHASED,
          quantityPurchased: ShoppingChange.set('1.500'),
          actualUnitPrice: ShoppingChange.set('25000.50'),
        ),
      );
      expect(adapter.requests.single.data, {
        'status': 'PURCHASED',
        'quantityPurchased': '1.500',
        'actualUnitPrice': '25000.50',
      });
    },
  );
  test('delete confirms the actual server deletion response', () async {
    adapter.body = {'deleted': true};
    await repository.removeItem('list-1', 'item-1');
    await repository.remove('list-1');
    expect(adapter.requests[0].method, 'DELETE');
    expect(
      adapter.requests[0].uri.path,
      '/it4788/shopping-lists/list-1/items/item-1',
    );
    adapter.body = {'deleted': false};
    await expectLater(repository.remove('list-1'), throwsFormatException);
  });
  test(
    '401/403/409 never turn into fake success or automatic mutation retry',
    () async {
      for (final status in [401, 403, 409]) {
        adapter.status = status;
        adapter.body = {'message': 'Failure'};
        final count = adapter.requests.length;
        await expectLater(
          repository.assign('list-1', 'user-2'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'status',
              status,
            ),
          ),
        );
        expect(adapter.requests.length, count + 1);
      }
    },
  );
  test(
    'network failure and unexpected data wrapper are visible failures',
    () async {
      adapter.offline = true;
      await expectLater(
        repository.getList('list-1'),
        throwsA(isA<ApiException>()),
      );
      adapter.offline = false;
      adapter.body = {'data': shoppingListJson()};
      await expectLater(repository.getList('list-1'), throwsFormatException);
    },
  );
}
