import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import '../recipes/recipe_test_support.dart';
import '../shopping/shopping_test_support.dart';
import 'meal_plan_test_support.dart';
import 'suggestions_test_support.dart';

Finder suggestionField(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);
Future<void> suggestionTap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Widget suggestionsApp(
  Widget home, {
  TestMealSuggestionsRepository? meals,
  TestShoppingSuggestionsRepository? shopping,
  TestMealPlansRepository? plans,
  TestShoppingRepository? lists,
  TestRecipesRepository? recipes,
}) => MultiRepositoryProvider(
  providers: [
    RepositoryProvider<MealSuggestionsRepository>.value(
      value: meals ?? TestMealSuggestionsRepository(),
    ),
    RepositoryProvider<ShoppingSuggestionsRepository>.value(
      value: shopping ?? TestShoppingSuggestionsRepository(),
    ),
    RepositoryProvider<MealPlansRepository>.value(
      value: plans ?? TestMealPlansRepository(),
    ),
    RepositoryProvider<ShoppingRepository>.value(
      value: lists ?? TestShoppingRepository(),
    ),
    RepositoryProvider<RecipesRepository>.value(
      value: recipes ?? TestRecipesRepository(),
    ),
    RepositoryProvider<CatalogRepository>.value(value: TestCatalogRepository()),
  ],
  child: MaterialApp(home: home),
);
Future<void> suggestionsHost(
  WidgetTester tester,
  Widget page, {
  TestMealSuggestionsRepository? meals,
  TestShoppingSuggestionsRepository? shopping,
  TestMealPlansRepository? plans,
  TestShoppingRepository? lists,
  TestRecipesRepository? recipes,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    suggestionsApp(
      Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
            child: const Text('Mở'),
          ),
        ),
      ),
      meals: meals,
      shopping: shopping,
      plans: plans,
      lists: lists,
      recipes: recipes,
    ),
  );
  await suggestionTap(tester, find.text('Mở'));
}
