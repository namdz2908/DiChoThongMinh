import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';
import '../meal_plans/meal_plan_models.dart';
import '../meal_plans/meal_suggestions_models.dart';
import '../recipes/recipe_models.dart';

@immutable
class ShoppingSuggestionsQuery {
  const ShoppingSuggestionsQuery({required this.from, required this.to});
  factory ShoppingSuggestionsQuery.thisWeek(DateTime today) {
    final week = MealPlanQuery.thisWeek(today);
    return ShoppingSuggestionsQuery(from: week.from, to: week.to);
  }
  final String from;
  final String to;
  Map<String, Object> toJson() {
    if (!mealValidDate(from) || !mealValidDate(to) || from.compareTo(to) > 0) {
      throw const FormatException('Invalid shopping preview period');
    }
    return {'from': from, 'to': to};
  }

  @override
  bool operator ==(Object other) =>
      other is ShoppingSuggestionsQuery && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
}

@immutable
class ShoppingSuggestion {
  const ShoppingSuggestion({
    required this.foodId,
    required this.foodName,
    required this.unit,
    this.unitId,
    this.customUnit,
    required this.requiredAmount,
    required this.availableUsed,
    required this.missing,
  });
  final String foodId;
  final String foodName;
  final String? unitId;
  final String? customUnit;
  final String unit;
  final String requiredAmount;

  /// Allocated to the selected planned meals, not total stock in the fridge.
  final String availableUsed;
  final String missing;
  factory ShoppingSuggestion.fromJson(Map<String, dynamic> json) =>
      ShoppingSuggestion(
        foodId: recipeString(json, 'foodId'),
        foodName: recipeString(json, 'foodName'),
        unitId: recipeOptionalString(json['unitId']),
        customUnit: recipeOptionalString(json['customUnit']),
        unit: recipeString(json, 'unit'),
        requiredAmount: suggestionDecimal(json['required']),
        availableUsed: suggestionDecimal(json['availableUsed']),
        missing: suggestionDecimal(json['missing']),
      );
}

@immutable
class ShoppingSuggestionsPreview {
  ShoppingSuggestionsPreview({
    required this.period,
    required List<ShoppingSuggestion> suggestions,
    required List<String> warnings,
    required this.policy,
  }) : suggestions = List.unmodifiable(suggestions),
       warnings = List.unmodifiable(warnings);
  final ShoppingSuggestionsQuery period;
  final List<ShoppingSuggestion> suggestions;
  final List<String> warnings;
  final PreviewPolicy policy;
  factory ShoppingSuggestionsPreview.fromJson(Map<String, dynamic> json) {
    final period = catalogJsonObject(json['period']);
    final values = json['suggestions'];
    if (values is! List) {
      throw const FormatException('Invalid shopping preview');
    }
    final query = ShoppingSuggestionsQuery(
      from: mealDate(period['from']),
      to: mealDate(period['to']),
    );
    query.toJson();
    return ShoppingSuggestionsPreview(
      period: query,
      suggestions: values
          .map((item) => ShoppingSuggestion.fromJson(catalogJsonObject(item)))
          .toList(),
      warnings: suggestionWarnings(json['warnings']),
      policy: PreviewPolicy.fromJson(json['policy'], meal: false),
    );
  }
}

String shoppingSuggestionWarning(String message) {
  const suffix = ' has no base servings; its ingredients were not included';
  if (message.startsWith('Recipe ') && message.endsWith(suffix)) {
    final name = message.substring(7, message.length - suffix.length);
    return 'Công thức “$name” chưa có khẩu phần gốc; nguyên liệu của món này chưa được tính.';
  }
  if (message.startsWith('Meal item ') &&
      message.endsWith(' is missing quantity/unit and was not included')) {
    return 'Một món trong kế hoạch thiếu số lượng hoặc đơn vị và chưa được tính. Kiểm tra lại kế hoạch bữa ăn.';
  }
  return 'Máy chủ có cảnh báo về một phần dữ liệu. Kiểm tra kế hoạch và công thức trước khi sử dụng kết quả.';
}
