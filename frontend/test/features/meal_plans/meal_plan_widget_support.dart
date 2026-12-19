import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import '../recipes/recipe_test_support.dart';
import 'meal_plan_test_support.dart';

Finder mealField(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);
Future<void> mealTap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> mealHost(
  WidgetTester tester,
  TestMealPlansRepository repository,
  Widget page, {
  TestCatalogRepository? catalog,
  TestRecipesRepository? recipes,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<MealPlansRepository>.value(value: repository),
        RepositoryProvider<CatalogRepository>.value(
          value: catalog ?? TestCatalogRepository(),
        ),
        RepositoryProvider<RecipesRepository>.value(
          value: recipes ?? TestRecipesRepository(),
        ),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => Navigator.push<Object?>(
                context,
                MaterialPageRoute(builder: (_) => page),
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      ),
    ),
  );
  await mealTap(tester, find.text('Mở'));
}
