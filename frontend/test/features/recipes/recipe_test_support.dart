import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';

import '../catalog/catalog_test_support.dart';

const recipeMember = RecipeAccess(groupId: 'group-1', userId: 'user-1');
const recipeAdmin = RecipeAccess(
  groupId: 'group-1',
  userId: 'admin-1',
  isSystemAdmin: true,
);
Map<String, dynamic> ingredientJson({
  String foodId = 'food-1',
  bool active = true,
  int order = 0,
}) => {
  'id': 'ingredient-$foodId',
  'recipeId': 'recipe-1',
  'foodId': foodId,
  'unitId': 'unit-1',
  'food': {
    'id': foodId,
    'name': foodId == 'food-1' ? 'Cà rốt' : 'Khoai tây',
    'groupId': null,
    'isActive': active,
  },
  'unit': unitJson(),
  'quantity': '1.250',
  'note': 'Thái nhỏ',
  'sortOrder': order,
};
Map<String, dynamic> recipeJson({
  String? groupId = 'group-1',
  List<Object?>? ingredients,
  String? html = '<p>Rửa rau<br><b>Nấu chín</b></p>',
}) => {
  'id': 'recipe-1',
  'groupId': groupId,
  'createdByUserId': 'user-2',
  'name': 'Canh rau',
  'description': 'Món ăn gia đình',
  'servings': '2',
  'instructionsHtml': html,
  'imageStoragePath': 'old/image.jpg',
  'ingredients': ingredients ?? [ingredientJson()],
  'dietaryTags': [],
  'createdAt': '2026-12-18T12:00:00.000Z',
  'updatedAt': '2026-12-19T12:00:00.000Z',
};
Map<String, dynamic> recipePageJson(
  List<Object?> values, {
  int page = 1,
  int? total,
}) => {
  'data': values,
  'meta': {'page': page, 'pageSize': 20, 'total': total ?? values.length},
};

class TestRecipesRepository implements RecipesRepository {
  Recipe value = Recipe.fromJson(recipeJson());
  Object? failure;
  Object? removeFailure;
  final queries = <RecipeQuery>[];
  final creates = <CreateRecipe>[];
  final patches = <UpdateRecipe>[];
  final removed = <String>[];
  int detailReads = 0;
  Future<PageResult<Recipe>> Function(RecipeQuery)? listRead;
  Future<Recipe> Function()? detailRead;
  Future<Recipe> Function()? write;
  void check() {
    if (failure case final Object error) throw error;
  }

  @override
  Future<PageResult<Recipe>> getRecipes(RecipeQuery query) async {
    queries.add(query);
    if (listRead != null) return listRead!(query);
    check();
    return PageResult(
      items: [value],
      page: query.page,
      pageSize: query.pageSize,
      total: 1,
    );
  }

  @override
  Future<Recipe> getRecipe(String id) async {
    detailReads++;
    if (detailRead != null) return detailRead!();
    check();
    return value;
  }

  @override
  Future<Recipe> create(CreateRecipe draft) async {
    creates.add(draft);
    draft.toJson();
    check();
    return write == null ? value : write!();
  }

  @override
  Future<Recipe> update(String id, UpdateRecipe patch) async {
    patches.add(patch);
    patch.toJson();
    check();
    return write == null ? value : write!();
  }

  @override
  Future<void> remove(String id) async {
    removed.add(id);
    if (removeFailure case final Object error) throw error;
    check();
  }
}
