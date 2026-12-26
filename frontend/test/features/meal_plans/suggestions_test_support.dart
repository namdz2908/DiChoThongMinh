import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';

Map<String, dynamic> mealPolicyJson() => {
  'mutation': 'preview-only; inventory is not changed',
  'units': 'ingredients match inventory only when food and unit selection are identical',
  'expiry': 'expired lots are ignored; lots expiring within three days are used as a ranking signal',
  'dietaryPreferences': 'not applied in this MVP; dietary and allergen filtering is a later integration',
};
Map<String, dynamic> shoppingPolicyJson() => {
  'mutation': 'preview-only; user confirmation is required before creating or updating a shopping list',
  'units': 'inventory is matched only by identical food and unit selection; no implicit conversion',
  'expiry': 'a stock lot is usable only when it has no expiry date or expires on/after the meal date',
};
Map<String, dynamic> suggestedIngredientJson() => {
  'foodId': 'food-1',
  'foodName': 'Cà rốt',
  'unitId': 'unit-1',
  'unit': 'kg',
  'required': '2.000',
  'available': '1.250',
  'missing': '0.750',
};
Map<String, dynamic> suggestedMealJson({
  String id = 'recipe-1',
  String name = 'Canh rau',
  List<String> warnings = const [],
  List<Object?>? ingredients,
}) => {
  'recipeId': id,
  'recipeName': name,
  'scope': 'GROUP',
  'requestedServings': null,
  'coveragePercent': 62.5,
  'canCookNow': false,
  'expiringSoonScore': 0.625,
  'ingredients': ingredients ?? [suggestedIngredientJson()],
  'warnings': warnings,
};
Map<String, dynamic> mealPreviewJson({List<Object?>? suggestions}) => {
  'suggestions': suggestions ?? [suggestedMealJson()],
  'policy': mealPolicyJson(),
};
Map<String, dynamic> suggestedShoppingJson() => {
  'foodId': 'food-1',
  'foodName': 'Cà rốt',
  'unitId': 'unit-1',
  'unit': 'kg',
  'required': '5.000',
  'availableUsed': '3.000',
  'missing': '2.000',
};
const suggestionPeriod = ShoppingSuggestionsQuery(
  from: '2026-12-20',
  to: '2026-12-26',
);
Map<String, dynamic> shoppingPreviewJson({
  ShoppingSuggestionsQuery period = suggestionPeriod,
  List<Object?>? suggestions,
  List<String> warnings = const [],
}) => {
  'period': {'from': period.from, 'to': period.to},
  'suggestions': suggestions ?? [suggestedShoppingJson()],
  'warnings': warnings,
  'policy': shoppingPolicyJson(),
};

class TestMealSuggestionsRepository implements MealSuggestionsRepository {
  MealSuggestionsPreview value = MealSuggestionsPreview.fromJson(
    mealPreviewJson(),
  );
  final queries = <MealSuggestionsQuery>[];
  Object? failure;
  Future<MealSuggestionsPreview> Function(MealSuggestionsQuery)? read;
  @override
  Future<MealSuggestionsPreview> preview(MealSuggestionsQuery query) async {
    queries.add(query);
    query.toJson();
    if (read != null) return read!(query);
    if (failure case final Object error) throw error;
    return value;
  }
}

class TestShoppingSuggestionsRepository
    implements ShoppingSuggestionsRepository {
  List<Object?> suggestions = [suggestedShoppingJson()];
  List<String> warnings = [];
  final queries = <ShoppingSuggestionsQuery>[];
  Object? failure;
  Future<ShoppingSuggestionsPreview> Function(ShoppingSuggestionsQuery)? read;
  @override
  Future<ShoppingSuggestionsPreview> preview(
    ShoppingSuggestionsQuery query,
  ) async {
    queries.add(query);
    query.toJson();
    if (read != null) return read!(query);
    if (failure case final Object error) throw error;
    return ShoppingSuggestionsPreview.fromJson(
      shoppingPreviewJson(
        period: query,
        suggestions: suggestions,
        warnings: warnings,
      ),
    );
  }
}
