import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recipe_test_support.dart';

void main() {
  test('parse raw nested food/unit, scope, decimal strings and immutable ingredients', () {
    final group = Recipe.fromJson(recipeJson());
    expect(group.scope, RecipeScope.GROUP);
    expect(group.ingredients.single.food.name, 'Cà rốt');
    expect(group.ingredients.single.quantity, '1.250');
    expect(group.ingredients.single.unit.abbreviation, 'kg');
    expect(() => group.ingredients.clear(), throwsUnsupportedError);
    expect(
      Recipe.fromJson(recipeJson(groupId: null)).scope,
      RecipeScope.COMMON,
    );
  });
  test(
    'reject missing scope source, numeric decimals and malformed nested data',
    () {
      final missing = recipeJson()..remove('groupId');
      expect(() => Recipe.fromJson(missing), throwsFormatException);
      expect(
        () => Recipe.fromJson(recipeJson()..['servings'] = 2),
        throwsFormatException,
      );
      expect(
        () => Recipe.fromJson(
          recipeJson(ingredients: [ingredientJson()..['quantity'] = 1.25]),
        ),
        throwsFormatException,
      );
      expect(
        () => Recipe.fromJson(
          recipeJson(ingredients: [ingredientJson()..['recipeId'] = 'other']),
        ),
        throwsFormatException,
      );
      expect(
        () => Recipe.fromJson(
          recipeJson(ingredients: [ingredientJson(), ingredientJson()]),
        ),
        throwsFormatException,
      );
    },
  );
  test('domain pageSize contract rejects catalog meta.limit and malformed envelopes', () {
    final page = recipePage(recipePageJson([recipeJson()], page: 2, total: 21));
    expect(page.page, 2);
    expect(page.hasNextPage, false);
    expect(
      () => recipePage({
        'data': [],
        'meta': {'page': 1, 'limit': 20, 'total': 0},
      }),
      throwsFormatException,
    );
    expect(
      () => recipePage(recipePageJson([recipeJson()], total: 0)),
      throwsFormatException,
    );
  });
  test(
    'decimal validation uses positive exact database bounds without doubles',
    () {
      for (final value in [
        '0',
        '-1',
        '1,5',
        '1e2',
        '1.0001',
        '1000000000',
        'NaN',
      ]) {
        expect(
          validateRecipeDecimal(value, required: true),
          isNotNull,
          reason: value,
        );
      }
      expect(validateRecipeDecimal('999999999.999', required: true), isNull);
      expect(validateRecipeDecimal('999999.99', servings: true), isNull);
      expect(validateRecipeDecimal('1000000', servings: true), isNotNull);
      expect(validateRecipeDecimal('2.001', servings: true), isNotNull);
      expect(
        recipeScaledDecimal('999999999.999', 3),
        BigInt.parse('999999999999'),
      );
      expect(validateRecipeDecimal(''), isNull);
      expect(validateRecipeDecimal('', required: true), isNotNull);
    },
  );
  test(
    'create permits empty ingredients; duplicates rejected regardless of unit',
    () {
      expect(CreateRecipe(name: ' Canh ', ingredients: []).toJson(), {
        'name': 'Canh',
        'scope': 'GROUP',
        'ingredients': [],
      });
      expect(
        () => CreateRecipe(
          name: 'Canh',
          ingredients: [
            const RecipeIngredientInput(
              foodId: 'food-1',
              unitId: 'u1',
              quantity: '1',
              sortOrder: 0,
            ),
            const RecipeIngredientInput(
              foodId: 'food-1',
              unitId: 'u2',
              quantity: '2',
              sortOrder: 1,
            ),
          ],
        ).toJson(),
        throwsFormatException,
      );
    },
  );
  test('recipe ingredients support per-record custom unit labels', () {
    expect(
      const RecipeIngredientInput(
        foodId: 'food-1',
        unitId: null,
        customUnit: 'nhúm',
        quantity: '2',
        sortOrder: 0,
      ).toJson(),
      {
        'foodId': 'food-1',
        'customUnit': 'nhúm',
        'quantity': '2',
        'sortOrder': 0,
      },
    );
  });
  test('patch distinguishes omitted, null clears and empty replacement; no scope/image writes', () {
    expect(UpdateRecipe(name: 'Tên mới').toJson(), {'name': 'Tên mới'});
    expect(
      UpdateRecipe(
        description: const RecipeChange.set(null),
        instructionsHtml: const RecipeChange.set(null),
        servings: const RecipeChange.set(null),
        ingredients: [],
      ).toJson(),
      {
        'description': null,
        'instructionsHtml': null,
        'servings': null,
        'ingredients': [],
      },
    );
    expect(() => UpdateRecipe().toJson(), throwsFormatException);
  });
  test('ingredient equality preserves original rows for decimal-only formatting changes', () {
    final item = RecipeIngredientDraft.fromIngredient(
      Recipe.fromJson(recipeJson()).ingredients.single,
    );
    expect(
      sameRecipeIngredients(
        [item],
        [
          RecipeIngredientDraft(
            food: item.food,
            unit: item.unit,
            quantity: '1.25',
            note: item.note,
          ),
        ],
      ),
      isTrue,
    );
    expect(sameRecipeIngredients([item], []), isFalse);
    expect(
      sameRecipeIngredients(
        [item],
        [
          RecipeIngredientDraft(
            food: item.food,
            unit: item.unit,
            quantity: '1.251',
            note: item.note,
          ),
        ],
      ),
      isFalse,
    );
  });
  test(
    'members edit any recipe in own group; only verified admin edits common',
    () {
      expect(recipeMember.canEdit(Recipe.fromJson(recipeJson())), isTrue);
      expect(
        recipeMember.canEdit(Recipe.fromJson(recipeJson(groupId: 'other'))),
        isFalse,
      );
      expect(
        recipeMember.canEdit(Recipe.fromJson(recipeJson(groupId: null))),
        isFalse,
      );
      expect(
        recipeAdmin.canEdit(Recipe.fromJson(recipeJson(groupId: null))),
        isTrue,
      );
    },
  );
  test(
    'query trims search, resets pagination and serializes uppercase scope',
    () {
      const query = RecipeQuery(page: 3, scope: RecipeScope.COMMON);
      expect(query.searching(' soup ').toQuery(), {
        'page': 1,
        'pageSize': 20,
        'search': 'soup',
        'scope': 'COMMON',
      });
      expect(
        () => const RecipeQuery(pageSize: 101).toQuery(),
        throwsFormatException,
      );
    },
  );
  test(
    'plain instructions ignore active blocks, attributes and image/link URLs',
    () {
      expect(
        recipeInstructionsText(
          '<p title="a > b">Rửa &amp; thái</p><script>alert(1)</script><style>body{}</style><img src="https://bad/a"><a href="javascript:bad()">Nấu</a><iframe>hidden</iframe>',
        ),
        'Rửa & thái\nNấu',
      );
      expect(recipeInstructionsText('Trước<script>unclosed'), 'Trước');
      expect(
        recipeInstructionsText('<ul><li>Bước 1</li><li>Bước 2</li></ul>'),
        '• Bước 1\n\n• Bước 2',
      );
    },
  );
  test(
    'instructions decode entities once and escape edited literal markup',
    () {
      expect(
        recipeInstructionsText(
          '&lt;script&gt; &#x1F955; &#189; &frac12; &amp;lt; 2 < 3',
        ),
        '<script> 🥕 ½ ½ &lt; 2 < 3',
      );
      expect(
        recipeInstructionsHtml(' <b>Rửa</b> & nấu\nXong '),
        '<p>&lt;b&gt;Rửa&lt;/b&gt; &amp; nấu<br>Xong</p>',
      );
      expect(recipeInstructionsHtml('  '), isNull);
    },
  );
}
