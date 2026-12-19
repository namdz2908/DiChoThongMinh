import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recipe_test_support.dart';

void main() {
  test('list ignores stale requests even when older request fails', () async {
    final old = Completer<PageResult<Recipe>>();
    final latest = Completer<PageResult<Recipe>>();
    final repo = TestRecipesRepository()
      ..listRead = (q) => q.search == 'old' ? old.future : latest.future;
    final cubit = RecipesCubit(repo);
    final a = cubit.load(query: const RecipeQuery(search: 'old'));
    final b = cubit.load(query: const RecipeQuery(search: 'new'));
    latest.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await b;
    old.completeError(const ApiException('old failure', statusCode: 500));
    await a;
    expect(cubit.state.status, RecipeStatus.empty);
    expect(cubit.state.query.search, 'new');
    await cubit.close();
  });
  test(
    'failed refresh retains data; changed filters clear previous results',
    () async {
      final repo = TestRecipesRepository();
      final cubit = RecipesCubit(repo);
      await cubit.load();
      repo.failure = const ApiException('offline');
      await cubit.load();
      expect(cubit.state.data?.items.single.id, 'recipe-1');
      expect(cubit.state.failure?.kind, RecipeFailureKind.network);
      await cubit.load(query: const RecipeQuery(scope: RecipeScope.COMMON));
      expect(cubit.state.data, isNull);
      await cubit.close();
    },
  );
  test(
    'detail ignores late responses after close and newer detail reload wins',
    () async {
      final a = Completer<Recipe>();
      final b = Completer<Recipe>();
      var count = 0;
      final repo = TestRecipesRepository()
        ..detailRead = () => count++ == 0 ? a.future : b.future;
      final cubit = RecipeDetailCubit(repo, 'recipe-1');
      final old = cubit.load();
      final next = cubit.load();
      b.complete(repo.value);
      await next;
      await cubit.close();
      a.completeError(const FormatException('old'));
      await old;
      expect(cubit.state.data?.name, 'Canh rau');
    },
  );
  test('no next page request when list exhausted', () async {
    final repo = TestRecipesRepository();
    final cubit = RecipesCubit(repo);
    await cubit.load();
    await cubit.goToPage(2);
    expect(repo.queries.length, 1);
    await cubit.close();
  });
  test(
    'member common writes and foreign group update rejected before repository',
    () async {
      final repo = TestRecipesRepository();
      final cubit = RecipeActionsCubit(repo, access: recipeMember);
      expect(
        await cubit.create(
          CreateRecipe(
            name: 'Common',
            scope: RecipeScope.COMMON,
            ingredients: [],
          ),
        ),
        isFalse,
      );
      expect(
        await cubit.update(
          Recipe.fromJson(recipeJson(groupId: 'other')),
          UpdateRecipe(name: 'X'),
        ),
        isFalse,
      );
      expect(
        await cubit.remove(Recipe.fromJson(recipeJson(groupId: null))),
        isFalse,
      );
      expect(repo.creates, isEmpty);
      expect(repo.patches, isEmpty);
      expect(repo.removed, isEmpty);
      expect(cubit.state.failure?.kind, RecipeFailureKind.forbidden);
      await cubit.close();
    },
  );
  test(
    'member can edit another creator group recipe; admin common CRUD permitted',
    () async {
      final repo = TestRecipesRepository();
      final member = RecipeActionsCubit(repo, access: recipeMember);
      expect(
        await member.update(repo.value, UpdateRecipe(name: 'Mới')),
        isTrue,
      );
      final admin = RecipeActionsCubit(repo, access: recipeAdmin);
      expect(
        await admin.create(
          CreateRecipe(
            name: 'Common',
            scope: RecipeScope.COMMON,
            ingredients: [],
          ),
        ),
        isTrue,
      );
      expect(
        await admin.remove(Recipe.fromJson(recipeJson(groupId: null))),
        isTrue,
      );
      await member.close();
      await admin.close();
    },
  );
  test(
    'write lock prevents duplicate mutation; no automatic retries on failure',
    () async {
      final pending = Completer<Recipe>();
      final repo = TestRecipesRepository()..write = () => pending.future;
      final cubit = RecipeActionsCubit(repo, access: recipeMember);
      final first = cubit.create(CreateRecipe(name: 'Canh', ingredients: []));
      expect(
        await cubit.create(CreateRecipe(name: 'Canh', ingredients: [])),
        isFalse,
      );
      pending.completeError(const ApiException('offline'));
      expect(await first, isFalse);
      expect(repo.creates.length, 1);
      expect(cubit.state.isSubmitting, isFalse);
      expect(cubit.state.failure?.kind, RecipeFailureKind.network);
      await cubit.close();
    },
  );
  test('API failures map permissions, used-by-meals, conflict and invalid response', () {
    expect(
      RecipeFailure.fromError(
        const ApiException(
          'Recipe is used by meal plans and cannot be deleted',
          statusCode: 400,
        ),
      ).message,
      contains('kế hoạch bữa ăn'),
    );
    for (final entry in {
      401: RecipeFailureKind.unauthorized,
      403: RecipeFailureKind.forbidden,
      404: RecipeFailureKind.notFound,
      409: RecipeFailureKind.conflict,
      500: RecipeFailureKind.server,
    }.entries) {
      expect(
        RecipeFailure.fromError(ApiException('error', statusCode: entry.key))
            .kind,
        entry.value,
      );
    }
    expect(
      RecipeFailure.fromError(const FormatException()).kind,
      RecipeFailureKind.invalidResponse,
    );
  });
}
