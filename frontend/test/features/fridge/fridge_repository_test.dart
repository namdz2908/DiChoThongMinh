import 'dart:convert';
import 'dart:typed_data';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fridge_test_support.dart';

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
  Object? Function(RequestOptions)? respond;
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
      jsonEncode(respond?.call(options) ?? body),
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
  test('statistics sends only date filters and exposes counts without summing mixed units', () async {
    final localAdapter = _Adapter()
      ..body = {
        'summary': {
          'consumed': {'eventCount': 2, 'totalQuantity': '101'},
          'discarded': {'eventCount': 1, 'totalQuantity': '50'},
          'expired': {'eventCount': 0, 'totalQuantity': '0'},
          'adjusted': {'eventCount': 0, 'totalQuantity': '0'},
        },
      };
    final localApi = ApiClient(tokenStorage: _Storage());
    localApi.dio.httpClientAdapter = localAdapter;
    addTearDown(() => localApi.dio.close(force: true));
    final from = DateTime.utc(2026, 12, 1);
    final stats = await ApiFridgeRepository(localApi).getStatistics(
      InventoryQuery(
        from: from,
        foodId: 'food-1',
        eventType: InventoryEventType.CONSUMED,
      ),
    );
    expect(stats.consumed, 2);
    expect(stats.discarded, 1);
    expect(
      localAdapter.requests.single.uri.path,
      '/it4788/inventory-events/stats',
    );
    expect(localAdapter.requests.single.queryParameters, {
      'from': from.toIso8601String(),
    });
  });

  late _Adapter adapter;
  late ApiClient api;
  late FridgeRepository repository;
  setUp(() {
    adapter = _Adapter();
    api = ApiClient(tokenStorage: _Storage());
    api.dio.httpClientAdapter = adapter;
    repository = ApiFridgeRepository(api);
  });
  tearDown(() => api.dio.close(force: true));

  test(
    'list uses pageSize, exact filters and shared bearer without groupId',
    () async {
      adapter.body = fridgePageJson([fridgeItemJson()], page: 2, total: 21);
      final page = await repository.getItems(
        const FridgeQuery(
          page: 2,
          search: ' cà ',
          categoryId: 'category-1',
          storageLocation: 'Ngăn mát',
          status: FridgeExpiryStatus.EXPIRING,
          includeEmpty: true,
          expiringWithinDays: 7,
        ),
      );
      final request = adapter.requests.single;
      expect(request.uri.path, '/it4788/fridge-items');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.queryParameters, {
        'page': 2,
        'pageSize': 20,
        'search': 'cà',
        'categoryId': 'category-1',
        'storageLocation': 'Ngăn mát',
        'status': 'EXPIRING',
        'expiringWithinDays': 7,
        'includeEmpty': 'true',
        'sortBy': 'expiryDate',
        'sortOrder': 'asc',
      });
      expect(page.page, 2);
      expect(page.items.single.quantity, '1.25');
    },
  );
  test(
    'create sends decimal strings and date-only, with no family scope in body',
    () async {
      adapter.body = fridgeItemJson();
      await repository.create(
        const CreateFridgeItem(
          foodId: 'food-1',
          unitId: 'unit-1',
          quantity: '1.25',
          expiryDate: '2026-12-20',
        ),
      );
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.data, {
        'foodId': 'food-1',
        'unitId': 'unit-1',
        'quantity': '1.25',
        'expiryDate': '2026-12-20',
      });
    },
  );
  test('PATCH clears expiry with null and omits unchanged fields', () async {
    adapter.body = fridgeItemJson();
    await repository.update(
      'lot-1',
      const UpdateFridgeItem(expiryDate: FridgeChange.set(null)),
    );
    expect(adapter.requests.single.method, 'PATCH');
    expect(adapter.requests.single.uri.path, '/it4788/fridge-items/lot-1');
    expect(adapter.requests.single.data, {'expiryDate': null});
  });
  test(
    'consume, discard all and delete use independent exact routes',
    () async {
      adapter.body = fridgeItemJson();
      await repository.consume('lot-1', '0.001', note: 'Nấu ăn');
      await repository.discard('lot-1');
      await repository.remove('lot-1');
      expect(
        adapter.requests[0].uri.path,
        '/it4788/fridge-items/lot-1/consume',
      );
      expect(adapter.requests[0].data, {'quantity': '0.001', 'note': 'Nấu ăn'});
      expect(
        adapter.requests[1].uri.path,
        '/it4788/fridge-items/lot-1/discard',
      );
      expect(adapter.requests[1].data, isEmpty);
      expect(adapter.requests[2].method, 'DELETE');
    },
  );
  test('bulk uses data envelope and checks atomic response count', () async {
    const item = CreateFridgeItem(
      foodId: 'food-1',
      unitId: 'unit-1',
      quantity: '1',
    );
    adapter.body = {
      'data': [fridgeItemJson(), fridgeItemJson()],
    };
    expect(await repository.createMany([item, item]), hasLength(2));
    expect(adapter.requests.single.uri.path, '/it4788/fridge-items/bulk');
    expect((adapter.requests.single.data as Map)['items'], hasLength(2));
    adapter.body = {'data': []};
    await expectLater(repository.createMany([item]), throwsFormatException);
    await expectLater(repository.createMany([]), throwsArgumentError);
  });
  test(
    'overview handles direct array and expiring envelope without mixing units',
    () async {
      adapter.respond = (request) => request.path.endsWith('/summary')
          ? [
              summaryJson(),
              {
                ...summaryJson(),
                'unit': {'id': 'u-2', 'name': 'Gam', 'abbreviation': 'g'},
                'totalQuantity': '100',
              },
            ]
          : {
              'days': 7,
              'data': [fridgeItemJson()],
            };
      final overview = await repository.getOverview(7);
      expect(overview.summary.map((s) => s.unit.abbreviation), ['kg', 'g']);
      expect(overview.expiring.single.expiryDate, '2026-12-20');
      expect(adapter.requests.last.queryParameters, {'days': 7});
    },
  );
  test(
    'history sends ISO timestamps and parses deleted lot relations',
    () async {
      adapter.body = fridgePageJson([
        {...inventoryEventJson(), 'fridgeItem': null, 'fridgeItemId': null},
      ]);
      final from = DateTime.utc(2026, 12, 1);
      final history = await repository.getHistory(
        InventoryQuery(
          from: from,
          eventType: InventoryEventType.CONSUMED,
          fridgeItemId: 'lot-1',
        ),
      );
      expect(
        adapter.requests.single.queryParameters['from'],
        from.toIso8601String(),
      );
      expect(adapter.requests.single.queryParameters['eventType'], 'CONSUMED');
      expect(
        adapter.requests.single.queryParameters.containsKey('groupId'),
        isFalse,
      );
      expect(history.items.single.unit, isNull);
    },
  );
  test('consume-by-food validates returned lot totals exactly', () async {
    adapter.body = {
      'foodId': 'food-1',
      'unitId': 'unit-1',
      'consumedQuantity': '0.3',
      'lots': [
        {'fridgeItemId': 'lot-1', 'quantity': '0.1'},
        {'fridgeItemId': 'lot-2', 'quantity': '0.2'},
      ],
    };
    await repository.consumeByFood(
      foodId: 'food-1',
      unitId: 'unit-1',
      quantity: '0.3',
    );
    expect(
      adapter.requests.single.uri.path,
      '/it4788/fridge-items/consume-by-food',
    );
    adapter.body = {
      'foodId': 'food-1',
      'unitId': 'unit-1',
      'consumedQuantity': '0.3',
      'lots': [
        {'fridgeItemId': 'lot-1', 'quantity': '0.1'},
      ],
    };
    await expectLater(
      repository.consumeByFood(
        foodId: 'food-1',
        unitId: 'unit-1',
        quantity: '0.3',
      ),
      throwsFormatException,
    );
  });
  test(
    '401, 403 and 409 propagate typed errors without automatic mutation retry',
    () async {
      for (final status in [401, 403, 409]) {
        adapter.status = status;
        adapter.body = {'message': 'Failure'};
        final count = adapter.requests.length;
        await expectLater(
          repository.consume('lot-1', '1'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', status),
          ),
        );
        expect(adapter.requests.length, count + 1);
      }
    },
  );
  test(
    'timeout and malformed data never turn into success or empty fixtures',
    () async {
      adapter.offline = true;
      await expectLater(
        repository.getItems(const FridgeQuery()),
        throwsA(isA<ApiException>()),
      );
      adapter.offline = false;
      adapter.body = {'data': [], 'meta': {}};
      await expectLater(
        repository.getItems(const FridgeQuery()),
        throwsFormatException,
      );
    },
  );
}
