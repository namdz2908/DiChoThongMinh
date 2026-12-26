// Keep backend scope values unchanged on the wire.
// ignore_for_file: constant_identifier_names

import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';

enum RecipeScope { GROUP, COMMON }

String recipeScopeLabel(RecipeScope scope) =>
    scope == RecipeScope.GROUP ? 'Của gia đình' : 'Dùng chung';

@immutable
class RecipeAccess {
  const RecipeAccess({
    required this.groupId,
    required this.userId,
    this.isSystemAdmin = false,
  });
  final String groupId;
  final String userId;

  /// Must come from verified shared Admin access, never from Leader membership.
  final bool isSystemAdmin;
  bool canEdit(Recipe recipe) => recipe.scope == RecipeScope.COMMON
      ? isSystemAdmin
      : recipe.groupId == groupId;
}

BigInt recipeScaledDecimal(String value, int places) {
  if (!RegExp('^\\d+(\\.\\d{1,$places})?\$').hasMatch(value)) {
    throw const FormatException('Invalid recipe decimal');
  }
  final parts = value.split('.');
  return BigInt.parse(parts[0]) * BigInt.from(10).pow(places) +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(places, '0'));
}

String? validateRecipeDecimal(
  String? value, {
  bool servings = false,
  bool required = false,
}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'Vui lòng nhập số lượng.' : null;
  final places = servings ? 2 : 3;
  final digits = servings ? 6 : 9;
  if (!RegExp('^\\d{1,$digits}(\\.\\d{1,$places})?\$').hasMatch(text)) {
    return 'Dùng dấu chấm, tối đa $digits chữ số nguyên và $places số thập phân.';
  }
  if (recipeScaledDecimal(text, places) == BigInt.zero) {
    return 'Giá trị phải lớn hơn 0.';
  }
  return null;
}

@immutable
class RecipeFood {
  const RecipeFood({
    required this.id,
    required this.name,
    required this.isActive,
    required this.groupId,
  });
  final String id;
  final String name;
  final bool isActive;
  final String? groupId;
  factory RecipeFood.fromJson(Map<String, dynamic> json) {
    final active = json['isActive'];
    if (active is! bool || !json.containsKey('groupId')) {
      throw const FormatException('Invalid recipe food');
    }
    return RecipeFood(
      id: recipeString(json, 'id'),
      name: recipeString(json, 'name'),
      isActive: active,
      groupId: recipeOptionalString(json['groupId']),
    );
  }
  factory RecipeFood.fromCatalog(CatalogFood food) => RecipeFood(
    id: food.id,
    name: food.name,
    isActive: food.isActive,
    groupId: food.groupId,
  );
}

@immutable
class RecipeIngredient {
  const RecipeIngredient({
    required this.id,
    required this.recipeId,
    required this.food,
    required this.unit,
    required this.quantity,
    required this.sortOrder,
    this.note,
  });
  final String id;
  final String recipeId;
  final RecipeFood food;
  final UnitMeasure unit;
  final String quantity;
  final String? note;
  final int sortOrder;
  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    final sort = json['sortOrder'];
    if (sort is! int || sort < 0) {
      throw const FormatException('Invalid ingredient order');
    }
    return RecipeIngredient(
      id: recipeString(json, 'id'),
      recipeId: recipeString(json, 'recipeId'),
      food: RecipeFood.fromJson(catalogJsonObject(json['food'])),
      unit: UnitMeasure.fromJson(json['unit'], json['customUnit']),
      quantity: recipeDecimal(json['quantity']),
      sortOrder: sort,
      note: recipeOptionalString(json['note']),
    );
  }
}

@immutable
class Recipe {
  Recipe({
    required this.id,
    required this.groupId,
    required this.name,
    required List<RecipeIngredient> ingredients,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.instructionsHtml,
    this.servings,
    this.imageStoragePath,
  }) : ingredients = List.unmodifiable(ingredients);
  final String id;
  final String? groupId;
  final String name;
  final List<RecipeIngredient> ingredients;
  final String? description;
  final String? instructionsHtml;
  final String? servings;
  final String? imageStoragePath;
  final DateTime createdAt;
  final DateTime updatedAt;
  RecipeScope get scope =>
      groupId == null ? RecipeScope.COMMON : RecipeScope.GROUP;
  factory Recipe.fromJson(Map<String, dynamic> json) {
    final id = recipeString(json, 'id');
    final values = json['ingredients'];
    if (!json.containsKey('groupId') || values is! List) {
      throw const FormatException('Invalid recipe object');
    }
    final ingredients = values
        .map((value) => RecipeIngredient.fromJson(catalogJsonObject(value)))
        .toList();
    if (ingredients.any((item) => item.recipeId != id) ||
        ingredients.map((item) => item.food.id).toSet().length !=
            ingredients.length) {
      throw const FormatException('Invalid recipe ingredients');
    }
    return Recipe(
      id: id,
      groupId: recipeOptionalString(json['groupId']),
      name: recipeString(json, 'name'),
      ingredients: ingredients,
      description: recipeOptionalString(json['description']),
      instructionsHtml: recipeOptionalString(json['instructionsHtml']),
      servings: json['servings'] == null
          ? null
          : recipeDecimal(json['servings'], servings: true),
      imageStoragePath: recipeOptionalString(json['imageStoragePath']),
      createdAt: recipeTimestamp(json['createdAt']),
      updatedAt: recipeTimestamp(json['updatedAt']),
    );
  }
}

@immutable
class RecipeQuery {
  const RecipeQuery({
    this.page = 1,
    this.pageSize = 20,
    this.search = '',
    this.scope,
  });
  final int page;
  final int pageSize;
  final String search;
  final RecipeScope? scope;
  RecipeQuery atPage(int value) => RecipeQuery(
    page: value,
    pageSize: pageSize,
    search: search,
    scope: scope,
  );
  RecipeQuery searching(String value) =>
      RecipeQuery(pageSize: pageSize, search: value, scope: scope);
  Map<String, Object> toQuery() {
    if (page < 1 ||
        pageSize < 1 ||
        pageSize > 100 ||
        search.trim().length > 160) {
      throw const FormatException('Invalid recipe query');
    }
    return {
      'page': page,
      'pageSize': pageSize,
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (scope != null) 'scope': scope!.name,
    };
  }
}

@immutable
class RecipeIngredientInput {
  const RecipeIngredientInput({
    required this.foodId,
    required this.unitId,
    this.customUnit,
    required this.quantity,
    required this.sortOrder,
    this.note,
  });
  final String foodId;
  final String? unitId;
  final String? customUnit;
  final String quantity;
  final int sortOrder;
  final String? note;
  Map<String, Object?> toJson() {
    recipeDecimal(quantity);
    _validateRecipeUnit(unitId, customUnit);
    if (sortOrder < 0 || (note != null && note!.length > 200)) {
      throw const FormatException('Invalid recipe ingredient');
    }
    return {
      'foodId': foodId,
      if (unitId != null) 'unitId': unitId,
      if (customUnit != null) 'customUnit': customUnit,
      'quantity': quantity,
      'sortOrder': sortOrder,
      'note': ?note,
    };
  }
}

@immutable
class RecipeIngredientDraft {
  const RecipeIngredientDraft({
    required this.food,
    required this.unit,
    required this.quantity,
    this.note,
  });
  final RecipeFood food;
  final UnitMeasure unit;
  final String quantity;
  final String? note;
  factory RecipeIngredientDraft.fromIngredient(RecipeIngredient item) =>
      RecipeIngredientDraft(
        food: item.food,
        unit: item.unit,
        quantity: item.quantity,
        note: item.note,
      );
  RecipeIngredientInput toInput(int order) => RecipeIngredientInput(
    foodId: food.id,
    unitId: unit.id,
    customUnit: unit.customUnit,
    quantity: quantity,
    sortOrder: order,
    note: note,
  );
}

bool sameRecipeIngredients(
  List<RecipeIngredientDraft> a,
  List<RecipeIngredientDraft> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].food.id != b[i].food.id ||
        a[i].unit.id != b[i].unit.id ||
        a[i].unit.customUnit != b[i].unit.customUnit ||
        a[i].note != b[i].note ||
        recipeScaledDecimal(a[i].quantity, 3) !=
            recipeScaledDecimal(b[i].quantity, 3)) {
      return false;
    }
  }
  return true;
}

void _validateRecipeUnit(String? unitId, String? customUnit) {
  if ((unitId == null) == (customUnit == null) ||
      (unitId != null && unitId.trim().isEmpty) ||
      (customUnit != null &&
          (customUnit.trim().isEmpty || customUnit.trim().length > 40))) {
    throw const FormatException('Chọn hoặc nhập đúng một đơn vị.');
  }
}

@immutable
class RecipeChange<T> {
  const RecipeChange.unchanged() : changed = false, value = null;
  const RecipeChange.set(this.value) : changed = true;
  final bool changed;
  final T? value;
}

@immutable
class CreateRecipe {
  CreateRecipe({
    required this.name,
    required List<RecipeIngredientInput> ingredients,
    this.scope = RecipeScope.GROUP,
    this.description,
    this.instructionsHtml,
    this.servings,
  }) : ingredients = List.unmodifiable(ingredients);
  final String name;
  final RecipeScope scope;
  final List<RecipeIngredientInput> ingredients;
  final String? description;
  final String? instructionsHtml;
  final String? servings;
  Map<String, Object> toJson() {
    validateRecipeFields(
      name: name,
      description: description,
      instructionsHtml: instructionsHtml,
      servings: servings,
    );
    validateRecipeIngredients(ingredients);
    return {
      'name': name.trim(),
      'scope': scope.name,
      'ingredients': ingredients.map((item) => item.toJson()).toList(),
      'description': ?description,
      'instructionsHtml': ?instructionsHtml,
      'servings': ?servings,
    };
  }
}

@immutable
class UpdateRecipe {
  UpdateRecipe({
    this.name,
    this.description = const RecipeChange.unchanged(),
    this.instructionsHtml = const RecipeChange.unchanged(),
    this.servings = const RecipeChange.unchanged(),
    List<RecipeIngredientInput>? ingredients,
  }) : ingredients = ingredients == null
           ? null
           : List.unmodifiable(ingredients);
  final String? name;
  final RecipeChange<String> description;
  final RecipeChange<String> instructionsHtml;
  final RecipeChange<String> servings;

  /// Null omits the field; [] replaces the recipe ingredients with an empty list.
  final List<RecipeIngredientInput>? ingredients;
  Map<String, Object?> toJson() {
    validateRecipeFields(
      name: name,
      description: description.value,
      instructionsHtml: instructionsHtml.value,
      servings: servings.value,
    );
    if (ingredients != null) validateRecipeIngredients(ingredients!);
    final json = <String, Object?>{
      'name': ?name,
      if (description.changed) 'description': description.value,
      if (instructionsHtml.changed) 'instructionsHtml': instructionsHtml.value,
      if (servings.changed) 'servings': servings.value,
      if (ingredients != null)
        'ingredients': ingredients!.map((item) => item.toJson()).toList(),
    };
    if (json.isEmpty) throw const FormatException('Empty recipe patch');
    return json;
  }
}

void validateRecipeFields({
  String? name,
  String? description,
  String? instructionsHtml,
  String? servings,
}) {
  if (name != null && (name.trim().isEmpty || name.trim().length > 160)) {
    throw const FormatException('Invalid recipe name');
  }
  if (description != null && description.length > 4000) {
    throw const FormatException('Recipe description too long');
  }
  if (instructionsHtml != null && instructionsHtml.length > 50000) {
    throw const FormatException('Recipe instructions too long');
  }
  if (servings != null) recipeDecimal(servings, servings: true);
}

void validateRecipeIngredients(List<RecipeIngredientInput> items) {
  if (items.map((item) => item.foodId).toSet().length != items.length) {
    throw const FormatException('Duplicate recipe food');
  }
  for (final item in items) {
    item.toJson();
  }
}

PageResult<Recipe> recipePage(Object? value) {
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
    throw const FormatException('Invalid recipe pagination');
  }
  return PageResult(
    items: data
        .map((item) => Recipe.fromJson(catalogJsonObject(item)))
        .toList(),
    page: page,
    pageSize: size,
    total: total,
  );
}

String recipeString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Invalid recipe field: $key');
}

String? recipeOptionalString(Object? value) {
  if (value == null || value is String) return value as String?;
  throw const FormatException('Invalid optional recipe string');
}

String recipeDecimal(Object? value, {bool servings = false}) {
  if (value is! String ||
      value.isEmpty ||
      value != value.trim() ||
      validateRecipeDecimal(value, servings: servings, required: true) !=
          null) {
    throw const FormatException('Invalid recipe decimal');
  }
  return value;
}

DateTime recipeTimestamp(Object? value) {
  if (value is String && RegExp(r'T.*(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    final date = DateTime.tryParse(value);
    if (date != null) return date;
  }
  throw const FormatException('Invalid recipe timestamp');
}
