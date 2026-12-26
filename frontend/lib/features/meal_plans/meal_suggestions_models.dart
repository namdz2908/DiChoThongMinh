import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';
import '../recipes/recipe_models.dart';

/// Preview aggregates may exceed individual DB row limits, and may round to zero.
/// Do not reapply Recipe/Fridge decimal precision bounds or recompute shortages.
String suggestionDecimal(Object? value, {int places = 3}) {
  if (value is! String ||
      value != value.trim() ||
      !RegExp('^\\d+(\\.\\d{1,$places})?\$').hasMatch(value)) {
    throw const FormatException('Invalid suggestion decimal');
  }
  return value;
}

List<String> suggestionWarnings(Object? value) {
  if (value is! List ||
      value.any((item) => item is! String || item.trim().isEmpty)) {
    throw const FormatException('Invalid suggestion warnings');
  }
  return List<String>.unmodifiable(value.cast<String>());
}

String? validateSuggestionServings(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(text) ||
      !RegExp('[1-9]').hasMatch(text)) {
    return 'Nhập khẩu phần lớn hơn 0, dùng dấu chấm thập phân.';
  }
  return null;
}

@immutable
class PreviewPolicy {
  const PreviewPolicy._(this.isMeal);
  final bool isMeal;
  // These fixed texts describe the current API semantics. Fail explicitly if changed.
  static const mealContract = {
    'mutation': 'preview-only; inventory is not changed',
    'units': 'ingredients match inventory only when food and unit selection are identical',
    'expiry': 'expired lots are ignored; lots expiring within three days are used as a ranking signal',
    'dietaryPreferences': 'not applied in this MVP; dietary and allergen filtering is a later integration',
  };
  static const shoppingContract = {
    'mutation': 'preview-only; user confirmation is required before creating or updating a shopping list',
    'units': 'inventory is matched only by identical food and unit selection; no implicit conversion',
    'expiry': 'a stock lot is usable only when it has no expiry date or expires on/after the meal date',
  };
  factory PreviewPolicy.fromJson(Object? value, {required bool meal}) {
    final json = catalogJsonObject(value);
    for (final entry in (meal ? mealContract : shoppingContract).entries) {
      if (json[entry.key] != entry.value) {
        throw const FormatException('Unsupported preview policy');
      }
    }
    return PreviewPolicy._(meal);
  }
}

@immutable
class MealSuggestionsQuery {
  const MealSuggestionsQuery({this.maxResults = 10, this.servings});
  final int maxResults;
  final String? servings;
  Map<String, Object> toJson() {
    if (maxResults < 1 ||
        maxResults > 50 ||
        (servings != null &&
            (servings!.isEmpty ||
                servings != servings!.trim() ||
                validateSuggestionServings(servings) != null))) {
      throw const FormatException('Invalid meal suggestion query');
    }
    return {'maxResults': maxResults, 'servings': ?servings};
  }

  @override
  bool operator ==(Object other) =>
      other is MealSuggestionsQuery &&
      other.maxResults == maxResults &&
      other.servings == servings;
  @override
  int get hashCode => Object.hash(maxResults, servings);
}

@immutable
class MealSuggestionIngredient {
  const MealSuggestionIngredient({
    required this.foodId,
    required this.foodName,
    required this.unit,
    this.unitId,
    this.customUnit,
    required this.requiredAmount,
    required this.available,
    required this.missing,
  });
  final String foodId;
  final String foodName;
  final String? unitId;
  final String? customUnit;
  final String unit;
  final String requiredAmount;
  final String available;
  final String missing;
  factory MealSuggestionIngredient.fromJson(Map<String, dynamic> json) =>
      MealSuggestionIngredient(
        foodId: recipeString(json, 'foodId'),
        foodName: recipeString(json, 'foodName'),
        unitId: recipeOptionalString(json['unitId']),
        customUnit: recipeOptionalString(json['customUnit']),
        unit: recipeString(json, 'unit'),
        requiredAmount: suggestionDecimal(json['required']),
        available: suggestionDecimal(json['available']),
        missing: suggestionDecimal(json['missing']),
      );
}

@immutable
class MealSuggestion {
  MealSuggestion({
    required this.recipeId,
    required this.recipeName,
    required this.scope,
    required this.requestedServings,
    required this.coveragePercent,
    required this.canCookNow,
    required this.expiringSoonScore,
    required List<MealSuggestionIngredient> ingredients,
    required List<String> warnings,
  }) : ingredients = List.unmodifiable(ingredients),
       warnings = List.unmodifiable(warnings);
  final String recipeId;
  final String recipeName;
  final RecipeScope scope;
  final String? requestedServings;
  final num coveragePercent;
  final bool canCookNow;
  final num expiringSoonScore;
  final List<MealSuggestionIngredient> ingredients;
  final List<String> warnings;
  factory MealSuggestion.fromJson(Map<String, dynamic> json) {
    final scope = RecipeScope.values
        .where((scope) => scope.name == json['scope'])
        .firstOrNull;
    final coverage = json['coveragePercent'];
    final score = json['expiringSoonScore'];
    final canCook = json['canCookNow'];
    final ingredients = json['ingredients'];
    if (scope == null ||
        coverage is! num ||
        !coverage.isFinite ||
        coverage < 0 ||
        coverage > 100 ||
        score is! num ||
        !score.isFinite ||
        score < 0 ||
        canCook is! bool ||
        ingredients is! List ||
        !json.containsKey('requestedServings')) {
      throw const FormatException('Invalid meal suggestion');
    }
    return MealSuggestion(
      recipeId: recipeString(json, 'recipeId'),
      recipeName: recipeString(json, 'recipeName'),
      scope: scope,
      requestedServings: json['requestedServings'] == null
          ? null
          : suggestionDecimal(json['requestedServings'], places: 2),
      coveragePercent: coverage,
      canCookNow: canCook,
      expiringSoonScore: score,
      ingredients: ingredients
          .map(
            (item) =>
                MealSuggestionIngredient.fromJson(catalogJsonObject(item)),
          )
          .toList(),
      warnings: suggestionWarnings(json['warnings']),
    );
  }
}

@immutable
class MealSuggestionsPreview {
  MealSuggestionsPreview({
    required List<MealSuggestion> suggestions,
    required this.policy,
  }) : suggestions = List.unmodifiable(suggestions);
  final List<MealSuggestion> suggestions;
  final PreviewPolicy policy;
  factory MealSuggestionsPreview.fromJson(Map<String, dynamic> json) {
    final values = json['suggestions'];
    if (values is! List) throw const FormatException('Invalid meal preview');
    return MealSuggestionsPreview(
      suggestions: values
          .map((item) => MealSuggestion.fromJson(catalogJsonObject(item)))
          .toList(),
      policy: PreviewPolicy.fromJson(json['policy'], meal: true),
    );
  }
}

String mealSuggestionWarning(String message) =>
    message == 'Recipe has no base servings; quantities are unscaled'
    ? 'Công thức chưa có khẩu phần gốc; lượng nguyên liệu chưa được điều chỉnh theo khẩu phần yêu cầu.'
    : 'Máy chủ có cảnh báo cho công thức này. Kiểm tra công thức trước khi sử dụng kết quả.';
