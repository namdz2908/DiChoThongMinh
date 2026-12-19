import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'shopping_models.dart';

abstract interface class ShoppingRepository {
  Future<PageResult<ShoppingList>> getLists(ShoppingQuery query);
  Future<ShoppingList> getList(String id);
  Future<ShoppingList> create(CreateShoppingList draft);
  Future<ShoppingList> update(String id, UpdateShoppingList patch);
  Future<void> remove(String id);
  Future<ShoppingList> assign(String id, String? userId);
  Future<ShoppingList> transition(String id, ShoppingListStatus status);
  Future<ShoppingItem> addItem(String listId, CreateShoppingItem draft);
  Future<ShoppingItem> updateItem(
    String listId,
    String itemId,
    UpdateShoppingItem patch,
  );
  Future<void> removeItem(String listId, String itemId);
}

class ApiShoppingRepository implements ShoppingRepository {
  const ApiShoppingRepository(this._api);
  final ApiClient _api;
  String _path(String id) => 'shopping-lists/${Uri.encodeComponent(id)}';
  @override
  Future<PageResult<ShoppingList>> getLists(ShoppingQuery query) async =>
      shoppingPage(
        await _request('GET', 'shopping-lists', query: query.toQuery()),
      );
  @override
  Future<ShoppingList> getList(String id) async =>
      _list(await _request('GET', _path(id)));
  @override
  Future<ShoppingList> create(CreateShoppingList draft) async =>
      _list(await _request('POST', 'shopping-lists', data: draft.toJson()));
  @override
  Future<ShoppingList> update(String id, UpdateShoppingList patch) async =>
      _list(await _request('PATCH', _path(id), data: patch.toJson()));
  @override
  Future<ShoppingList> assign(String id, String? userId) async => _list(
    await _request(
      'PATCH',
      '${_path(id)}/assignee',
      data: {'assignedToUserId': userId},
    ),
  );
  @override
  Future<ShoppingList> transition(String id, ShoppingListStatus status) async =>
      _list(
        await _request(
          'PATCH',
          '${_path(id)}/status',
          data: {'status': status.name},
        ),
      );
  @override
  Future<ShoppingItem> addItem(String listId, CreateShoppingItem draft) async =>
      ShoppingItem.fromJson(
        catalogJsonObject(
          await _request(
            'POST',
            '${_path(listId)}/items',
            data: draft.toJson(),
          ),
        ),
      );
  @override
  Future<ShoppingItem> updateItem(
    String listId,
    String itemId,
    UpdateShoppingItem patch,
  ) async => ShoppingItem.fromJson(
    catalogJsonObject(
      await _request(
        'PATCH',
        '${_path(listId)}/items/${Uri.encodeComponent(itemId)}',
        data: patch.toJson(),
      ),
    ),
  );
  @override
  Future<void> remove(String id) async =>
      _deleted(await _request('DELETE', _path(id)));
  @override
  Future<void> removeItem(String listId, String itemId) async => _deleted(
    await _request(
      'DELETE',
      '${_path(listId)}/items/${Uri.encodeComponent(itemId)}',
    ),
  );
  ShoppingList _list(Object? json) =>
      ShoppingList.fromJson(catalogJsonObject(json));
  void _deleted(Object? json) {
    if (catalogJsonObject(json)['deleted'] != true) {
      throw const FormatException('Invalid shopping delete response');
    }
  }

  Future<Object?> _request(
    String method,
    String path, {
    Map<String, Object?>? data,
    Map<String, Object>? query,
  }) async {
    try {
      return (await _api.dio.request<Object?>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method),
      )).data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
