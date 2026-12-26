import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'fridge_models.dart';

abstract interface class FridgeRepository {
  Future<PageResult<FridgeItem>> getItems(FridgeQuery query);
  Future<FridgeDetail> getDetail(String id);
  Future<FridgeOverview> getOverview(int days);
  Future<PageResult<InventoryEvent>> getHistory(InventoryQuery query);
  Future<InventoryStatistics> getStatistics(InventoryQuery query);
  Future<FridgeItem> create(CreateFridgeItem item);
  Future<List<FridgeItem>> createMany(List<CreateFridgeItem> items);
  Future<FridgeItem> update(String id, UpdateFridgeItem changes);
  Future<FridgeItem> consume(String id, String quantity, {String? note});
  Future<FridgeItem> discard(String id, {String? quantity, String? note});
  Future<void> consumeByFood({
    required String foodId,
    required String? unitId,
    String? customUnit,
    required String quantity,
    String? note,
  });
  Future<void> remove(String id);
}

class ApiFridgeRepository implements FridgeRepository {
  const ApiFridgeRepository(this._api);
  final ApiClient _api;

  @override
  Future<InventoryStatistics> getStatistics(InventoryQuery query) async =>
      InventoryStatistics.fromJson(
        catalogJsonObject(
          await _request(
            'GET',
            'inventory-events/stats',
            query: {
              if (query.from != null)
                'from': query.from!.toUtc().toIso8601String(),
              if (query.to != null) 'to': query.to!.toUtc().toIso8601String(),
            },
          ),
        ),
      );

  @override
  Future<PageResult<FridgeItem>> getItems(FridgeQuery query) async =>
      fridgePage(
        await _request('GET', 'fridge-items', query: query.toQuery()),
        FridgeItem.fromJson,
      );

  @override
  Future<FridgeDetail> getDetail(String id) async => FridgeDetail.fromJson(
    catalogJsonObject(
      await _request('GET', 'fridge-items/${Uri.encodeComponent(id)}'),
    ),
  );

  @override
  Future<FridgeOverview> getOverview(int days) async {
    if (days < 0 || days > 60) throw ArgumentError.value(days, 'days');
    final result = await Future.wait([
      _request('GET', 'fridge-items/summary'),
      _request('GET', 'fridge-items/expiring', query: {'days': days}),
    ]);
    final expiring = catalogJsonObject(result[1]);
    if (expiring['days'] != days) {
      throw const FormatException('Invalid expiry window');
    }
    return FridgeOverview(
      summary: fridgeList(result[0], FridgeSummary.fromJson),
      expiring: fridgeList(expiring['data'], FridgeItem.fromJson),
      days: days,
    );
  }

  @override
  Future<PageResult<InventoryEvent>> getHistory(InventoryQuery query) async =>
      fridgePage(
        await _request('GET', 'inventory-events', query: query.toQuery()),
        InventoryEvent.fromJson,
      );

  @override
  Future<FridgeItem> create(CreateFridgeItem item) async =>
      _item(await _request('POST', 'fridge-items', data: item.toJson()));

  @override
  Future<List<FridgeItem>> createMany(List<CreateFridgeItem> items) async {
    if (items.isEmpty || items.length > 100) {
      throw ArgumentError('Bulk import requires 1–100 items');
    }
    final json = catalogJsonObject(
      await _request(
        'POST',
        'fridge-items/bulk',
        data: {'items': items.map((item) => item.toJson()).toList()},
      ),
    );
    final result = fridgeList(json['data'], FridgeItem.fromJson);
    if (result.length != items.length) {
      throw const FormatException('Invalid bulk response');
    }
    return result;
  }

  @override
  Future<FridgeItem> update(String id, UpdateFridgeItem changes) async => _item(
    await _request(
      'PATCH',
      'fridge-items/${Uri.encodeComponent(id)}',
      data: changes.toJson(),
    ),
  );

  @override
  Future<FridgeItem> consume(String id, String quantity, {String? note}) async {
    validateWriteQuantity(quantity);
    return _item(
      await _request(
        'POST',
        'fridge-items/${Uri.encodeComponent(id)}/consume',
        data: {'quantity': quantity.trim(), 'note': ?note},
      ),
    );
  }

  @override
  Future<FridgeItem> discard(
    String id, {
    String? quantity,
    String? note,
  }) async {
    if (quantity != null) validateWriteQuantity(quantity);
    return _item(
      await _request(
        'POST',
        'fridge-items/${Uri.encodeComponent(id)}/discard',
        data: {
          if (quantity != null) 'quantity': quantity.trim(),
          'note': ?note,
        },
      ),
    );
  }

  @override
  Future<void> consumeByFood({
    required String foodId,
    required String? unitId,
    String? customUnit,
    required String quantity,
    String? note,
  }) async {
    validateWriteQuantity(quantity);
    final json = catalogJsonObject(
      await _request(
        'POST',
        'fridge-items/consume-by-food',
        data: {
          'foodId': foodId,
          'unitId': ?unitId,
          'customUnit': ?customUnit,
          'quantity': quantity.trim(),
          'note': ?note,
        },
      ),
    );
    if (json['foodId'] != foodId ||
        json['unitId'] != unitId ||
        json['customUnit'] != customUnit ||
        quantityThousandths(fridgeDecimal(json, 'consumedQuantity')) !=
            quantityThousandths(quantity)) {
      throw const FormatException('Invalid consumption response');
    }
    final lots = json['lots'];
    if (lots is! List || lots.isEmpty) {
      throw const FormatException('Invalid consumed lots');
    }
    var total = BigInt.zero;
    for (final value in lots) {
      final lot = catalogJsonObject(value);
      fridgeString(lot, 'fridgeItemId');
      final consumed = quantityThousandths(fridgeDecimal(lot, 'quantity'));
      if (consumed <= BigInt.zero) {
        throw const FormatException('Invalid consumed quantity');
      }
      total += consumed;
    }
    if (total != quantityThousandths(quantity)) {
      throw const FormatException('Invalid consumed total');
    }
  }

  @override
  Future<void> remove(String id) async {
    await _request('DELETE', 'fridge-items/${Uri.encodeComponent(id)}');
  }

  FridgeItem _item(Object? json) =>
      FridgeItem.fromJson(catalogJsonObject(json));

  Future<Object?> _request(
    String method,
    String path, {
    Map<String, Object?>? data,
    Map<String, Object>? query,
  }) async {
    try {
      final response = await _api.dio.request<Object?>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method),
      );
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
