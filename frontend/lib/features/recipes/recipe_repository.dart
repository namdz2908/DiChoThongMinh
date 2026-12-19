import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'recipe_models.dart';

abstract interface class RecipesRepository {
  Future<PageResult<Recipe>> getRecipes(RecipeQuery query);
  Future<Recipe> getRecipe(String id);
  Future<Recipe> create(CreateRecipe draft);
  Future<Recipe> update(String id, UpdateRecipe patch);
  Future<void> remove(String id);
}

class ApiRecipesRepository implements RecipesRepository {
  const ApiRecipesRepository(this._api);
  final ApiClient _api;
  String _path(String id) => 'recipes/${Uri.encodeComponent(id)}';
  @override
  Future<PageResult<Recipe>> getRecipes(RecipeQuery query) async =>
      recipePage(await _request('GET', 'recipes', query: query.toQuery()));
  @override
  Future<Recipe> getRecipe(String id) async =>
      Recipe.fromJson(catalogJsonObject(await _request('GET', _path(id))));
  @override
  Future<Recipe> create(CreateRecipe draft) async => Recipe.fromJson(
    catalogJsonObject(await _request('POST', 'recipes', data: draft.toJson())),
  );
  @override
  Future<Recipe> update(String id, UpdateRecipe patch) async => Recipe.fromJson(
    catalogJsonObject(await _request('PATCH', _path(id), data: patch.toJson())),
  );
  @override
  Future<void> remove(String id) async {
    final json = catalogJsonObject(await _request('DELETE', _path(id)));
    if (json['deleted'] != true) {
      throw const FormatException('Invalid recipe deletion response');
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
