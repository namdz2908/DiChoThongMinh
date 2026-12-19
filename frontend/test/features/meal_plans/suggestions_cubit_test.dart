import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter_test/flutter_test.dart';

import 'suggestions_test_support.dart';

void main() {
  test('meal old failure cannot replace newer servings result', () async {
    final old = Completer<MealSuggestionsPreview>();
    final latest = Completer<MealSuggestionsPreview>();
    final repo = TestMealSuggestionsRepository()
      ..read = (q) => q.servings == null ? old.future : latest.future;
    final cubit = MealSuggestionsCubit(repo);
    final a = cubit.load();
    final b = cubit.load(query: const MealSuggestionsQuery(servings: '4'));
    latest.complete(
      MealSuggestionsPreview.fromJson(mealPreviewJson(suggestions: [])),
    );
    await b;
    old.completeError(const ApiException('old', statusCode: 500));
    await a;
    expect(cubit.state.status, SuggestionsStatus.empty);
    expect(cubit.state.query.servings, '4');
    await cubit.close();
  });
  test(
    'shopping latest date range wins over an older successful response',
    () async {
      final old = Completer<ShoppingSuggestionsPreview>();
      final latest = Completer<ShoppingSuggestionsPreview>();
      const next = ShoppingSuggestionsQuery(
        from: '2027-01-01',
        to: '2027-01-07',
      );
      final repo = TestShoppingSuggestionsRepository()
        ..read = (q) => q == suggestionPeriod ? old.future : latest.future;
      final cubit = ShoppingSuggestionsCubit(repo, query: suggestionPeriod);
      final a = cubit.load();
      final b = cubit.load(query: next);
      latest.complete(
        ShoppingSuggestionsPreview.fromJson(
          shoppingPreviewJson(period: next, suggestions: []),
        ),
      );
      await b;
      old.complete(ShoppingSuggestionsPreview.fromJson(shoppingPreviewJson()));
      await a;
      expect(cubit.state.query, next);
      expect(cubit.state.data?.period, next);
      await cubit.close();
    },
  );
  test(
    'logical same-query refresh retains data while loading or failing',
    () async {
      final repo = TestShoppingSuggestionsRepository();
      final cubit = ShoppingSuggestionsCubit(repo, query: suggestionPeriod);
      await cubit.load();
      final pending = Completer<ShoppingSuggestionsPreview>();
      repo.read = (_) => pending.future;
      final read = cubit.load(
        query: const ShoppingSuggestionsQuery(
          from: '2026-12-20',
          to: '2026-12-26',
        ),
      );
      expect(cubit.state.status, SuggestionsStatus.loading);
      expect(cubit.state.data?.suggestions.single.missing, '2.000');
      pending.completeError(const ApiException('offline'));
      await read;
      expect(cubit.state.failure?.kind, SuggestionFailureKind.network);
      expect(cubit.state.data?.suggestions, hasLength(1));
      await cubit.close();
    },
  );
  test(
    'changing parameters clears old data before a failed new read',
    () async {
      final repo = TestMealSuggestionsRepository();
      final cubit = MealSuggestionsCubit(repo);
      await cubit.load();
      repo.failure = const ApiException('Forbidden', statusCode: 403);
      await cubit.load(query: const MealSuggestionsQuery(maxResults: 5));
      expect(cubit.state.data, isNull);
      expect(cubit.state.failure?.kind, SuggestionFailureKind.forbidden);
      await cubit.close();
    },
  );
  test('empty shopping preview preserves warnings instead of implying a complete calculation', () async {
    final repo = TestShoppingSuggestionsRepository()
      ..suggestions = []
      ..warnings = [
        'Recipe Soup has no base servings; its ingredients were not included',
      ];
    final cubit = ShoppingSuggestionsCubit(repo, query: suggestionPeriod);
    await cubit.load();
    expect(cubit.state.status, SuggestionsStatus.empty);
    expect(cubit.state.data?.warnings, hasLength(1));
    await cubit.close();
  });
  test('late response after closing either preview does not emit', () async {
    final mealRead = Completer<MealSuggestionsPreview>();
    final shopRead = Completer<ShoppingSuggestionsPreview>();
    final meal = MealSuggestionsCubit(
      TestMealSuggestionsRepository()..read = (_) => mealRead.future,
    );
    final shop = ShoppingSuggestionsCubit(
      TestShoppingSuggestionsRepository()..read = (_) => shopRead.future,
      query: suggestionPeriod,
    );
    final a = meal.load();
    final b = shop.load();
    await meal.close();
    await shop.close();
    mealRead.completeError(const FormatException());
    shopRead.completeError(const ApiException('late'));
    await Future.wait([a, b]);
    expect(meal.state.status, SuggestionsStatus.loading);
    expect(shop.state.status, SuggestionsStatus.loading);
  });
  test('explicit retry recovers; errors never produce automatic read loops or empty success', () async {
    final repo = TestMealSuggestionsRepository()
      ..failure = const ApiException('offline');
    final cubit = MealSuggestionsCubit(repo);
    await cubit.load();
    expect(repo.queries, hasLength(1));
    expect(cubit.state.status, SuggestionsStatus.failure);
    repo.failure = null;
    await cubit.load();
    expect(repo.queries, hasLength(2));
    expect(cubit.state.status, SuggestionsStatus.success);
    await cubit.close();
  });
  test('typed failures localize permissions/conflict and do not expose raw server messages', () {
    for (final pair in {
      400: SuggestionFailureKind.validation,
      401: SuggestionFailureKind.unauthorized,
      403: SuggestionFailureKind.forbidden,
      404: SuggestionFailureKind.notFound,
      409: SuggestionFailureKind.conflict,
      500: SuggestionFailureKind.server,
    }.entries) {
      final failure = SuggestionFailure.fromError(
        ApiException('secret-id', statusCode: pair.key),
      );
      expect(failure.kind, pair.value);
      expect(failure.message, isNot(contains('secret-id')));
    }
    expect(
      SuggestionFailure.fromError(const FormatException()).kind,
      SuggestionFailureKind.invalidResponse,
    );
  });
}
