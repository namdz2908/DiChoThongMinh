import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter_test/flutter_test.dart';

import 'suggestions_test_support.dart';

void main() {
  test('meal preview preserves typed quantities, scope, warnings and server rank order', () {
    final preview = MealSuggestionsPreview.fromJson(
      mealPreviewJson(
        suggestions: [
          suggestedMealJson(id: 'b', name: 'Z'),
          suggestedMealJson(id: 'a', name: 'A'),
        ],
      ),
    );
    expect(preview.suggestions.map((item) => item.recipeId), ['b', 'a']);
    expect(preview.suggestions.first.scope, RecipeScope.GROUP);
    expect(preview.suggestions.first.ingredients.single.available, '1.250');
    expect(() => preview.suggestions.clear(), throwsUnsupportedError);
    expect(
      () => preview.suggestions.first.ingredients.clear(),
      throwsUnsupportedError,
    );
  });
  test('shopping projection uses allocated stock and date-only period, not total stock', () {
    final preview = ShoppingSuggestionsPreview.fromJson(shoppingPreviewJson());
    expect(preview.period, suggestionPeriod);
    expect(preview.suggestions.single.availableUsed, '3.000');
    expect(preview.suggestions.single.missing, '2.000');
    expect(() => preview.warnings.add('x'), throwsUnsupportedError);
  });
  test('aggregates can exceed per-row DB bounds and round to zero without double loss', () {
    const huge = '123456789012345678901234567890.123';
    expect(suggestionDecimal(huge), huge);
    expect(suggestionDecimal('0.000'), '0.000');
    final row = suggestedShoppingJson()
      ..['required'] = huge
      ..['missing'] = '0.000';
    expect(ShoppingSuggestion.fromJson(row).requiredAmount, huge);
  });
  test('quantities reject JSON numbers, negative/exponent/comma/whitespace or extra precision', () {
    for (final value in [
      1.25,
      null,
      '-1',
      '1e3',
      '1,2',
      'NaN',
      ' 1.000',
      '1.000\n',
      '1.0001',
    ]) {
      expect(
        () => suggestionDecimal(value),
        throwsFormatException,
        reason: '$value',
      );
    }
  });
  test('rounded fields are not recomputed or checked with an invalid arithmetic identity', () {
    final row = suggestedShoppingJson()
      ..['required'] = '1.000'
      ..['availableUsed'] = '0.334'
      ..['missing'] = '0.667';
    expect(ShoppingSuggestion.fromJson(row).missing, '0.667');
    final meal = suggestedMealJson()
      ..['canCookNow'] = true
      ..['coveragePercent'] = 99.9
      ..['ingredients'] = [suggestedIngredientJson()..['missing'] = '0.000'];
    expect(MealSuggestion.fromJson(meal).canCookNow, isTrue);
    expect(
      MealSuggestion.fromJson(
        suggestedMealJson()..['requestedServings'] = '0.00',
      ).requestedServings,
      '0.00',
    );
  });
  test(
    'meal flags/enums/statistical fields validate types and finite bounds',
    () {
      for (final json in [
        suggestedMealJson()..['scope'] = 'PRIVATE',
        suggestedMealJson()..['canCookNow'] = 'true',
        suggestedMealJson()..['coveragePercent'] = double.nan,
        suggestedMealJson()..['coveragePercent'] = 100.1,
        suggestedMealJson()..['expiringSoonScore'] = -1,
        suggestedMealJson()..['expiringSoonScore'] = double.infinity,
      ]) {
        expect(() => MealSuggestion.fromJson(json), throwsFormatException);
      }
      expect(
        MealSuggestion.fromJson(suggestedMealJson()..['expiringSoonScore'] = 12)
            .expiringSoonScore,
        12,
      );
    },
  );
  test('malformed lists/warnings fail explicitly instead of defaulting to empty success', () {
    expect(
      () => MealSuggestionsPreview.fromJson({'policy': mealPolicyJson()}),
      throwsFormatException,
    );
    expect(
      () => MealSuggestion.fromJson(suggestedMealJson()..['warnings'] = [2]),
      throwsFormatException,
    );
    expect(
      () => ShoppingSuggestionsPreview.fromJson(
        shoppingPreviewJson()..['suggestions'] = null,
      ),
      throwsFormatException,
    );
  });
  test('unknown mutation/unit/expiry policies cannot silently claim current preview semantics', () {
    for (final key in ['mutation', 'units', 'expiry', 'dietaryPreferences']) {
      expect(
        () => MealSuggestionsPreview.fromJson(
          mealPreviewJson()..['policy'] = (mealPolicyJson()..[key] = 'changed'),
        ),
        throwsFormatException,
      );
    }
    expect(
      () => ShoppingSuggestionsPreview.fromJson(
        shoppingPreviewJson()
          ..['policy'] = (shoppingPolicyJson()..remove('expiry')),
      ),
      throwsFormatException,
    );
  });
  test('meal request validates maxResults and positive optional arbitrary precision servings', () {
    expect(const MealSuggestionsQuery().toJson(), {'maxResults': 10});
    expect(
      const MealSuggestionsQuery(maxResults: 50, servings: '0.0001').toJson(),
      {'maxResults': 50, 'servings': '0.0001'},
    );
    for (final query in [
      const MealSuggestionsQuery(maxResults: 0),
      const MealSuggestionsQuery(maxResults: 51),
      const MealSuggestionsQuery(servings: '0'),
      const MealSuggestionsQuery(servings: ''),
      const MealSuggestionsQuery(servings: ' 2'),
      const MealSuggestionsQuery(servings: '1,5'),
    ]) {
      expect(query.toJson, throwsFormatException);
    }
  });
  test('shopping query validates calendar order and keeps business dates without timezone shifts', () {
    expect(suggestionPeriod.toJson(), {
      'from': '2026-12-20',
      'to': '2026-12-26',
    });
    expect(
      () => const ShoppingSuggestionsQuery(
        from: '2026-02-29',
        to: '2026-03-01',
      ).toJson(),
      throwsFormatException,
    );
    expect(
      () => const ShoppingSuggestionsQuery(
        from: '2026-12-21',
        to: '2026-12-20',
      ).toJson(),
      throwsFormatException,
    );
    expect(
      ShoppingSuggestionsQuery.thisWeek(DateTime(2027, 1, 1)).from,
      '2026-12-28',
    );
  });
  test(
    'logical query equality allows same-filter refresh to retain prior results',
    () {
      expect(
        const MealSuggestionsQuery(servings: '2'),
        const MealSuggestionsQuery(servings: '2'),
      );
      expect(
        suggestionPeriod,
        const ShoppingSuggestionsQuery(from: '2026-12-20', to: '2026-12-26'),
      );
      expect(
        const MealSuggestionsQuery(servings: '2'),
        isNot(const MealSuggestionsQuery(servings: null)),
      );
    },
  );
  test('warning translation retains missing-base meaning without exposing internal item IDs', () {
    expect(
      mealSuggestionWarning(
        'Recipe has no base servings; quantities are unscaled',
      ),
      contains('chưa được điều chỉnh'),
    );
    expect(
      shoppingSuggestionWarning(
        'Recipe Canh rau has no base servings; its ingredients were not included',
      ),
      contains('“Canh rau”'),
    );
    expect(
      shoppingSuggestionWarning(
        'Meal item secret-id (secret-food) is missing quantity/unit and was not included',
      ),
      isNot(contains('secret-id')),
    );
    expect(
      shoppingSuggestionWarning('unexpected secret-id'),
      isNot(contains('secret-id')),
    );
  });
}
