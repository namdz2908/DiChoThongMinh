import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:di_cho_thong_minh/features/recipes/widgets/recipe_ingredient_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import 'recipe_test_support.dart';

Finder field(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);
Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  final scrollables = find.byType(Scrollable);
  final viewportHeight =
      tester.view.physicalSize.height / tester.view.devicePixelRatio;
  if (scrollables.evaluate().isNotEmpty &&
      tester.getCenter(finder).dy >= viewportHeight) {
    await tester.drag(scrollables.last, const Offset(0, -160));
    await tester.pumpAndSettle();
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> host(
  WidgetTester tester,
  TestRecipesRepository repo,
  Widget page, {
  TestCatalogRepository? catalog,
}) async {
  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<RecipesRepository>.value(value: repo),
        RepositoryProvider<CatalogRepository>.value(
          value: catalog ?? TestCatalogRepository(),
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
  await tap(tester, find.text('Mở'));
}

void main() {
  testWidgets('unauthorized form blocks edits and disposes safely', (
    tester,
  ) async {
    final repo = TestRecipesRepository();
    await host(
      tester,
      repo,
      RecipeFormPage(
        access: recipeMember,
        initial: Recipe.fromJson(recipeJson(groupId: null)),
      ),
    );
    expect(find.text('Lưu công thức'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(repo.patches, isEmpty);
  });
  testWidgets('unchanged long HTML never blocks a metadata-only update', (
    tester,
  ) async {
    final repo = TestRecipesRepository()
      ..value = Recipe.fromJson(recipeJson(html: '<p>${'<' * 13000}</p>'));
    await host(
      tester,
      repo,
      RecipeFormPage(access: recipeMember, initial: repo.value),
    );
    await tester.enterText(field('Tên công thức'), 'Tên mới');
    await tap(tester, find.text('Lưu công thức'));
    expect(repo.patches.single.toJson(), {'name': 'Tên mới'});
  });
  testWidgets(
    'ingredient replacement blocks remaining inactive food until removed',
    (tester) async {
      final repo = TestRecipesRepository()
        ..value = Recipe.fromJson(
          recipeJson(
            ingredients: [
              ingredientJson(active: false),
              ingredientJson(foodId: 'food-2', order: 1),
            ],
          ),
        );
      await host(
        tester,
        repo,
        RecipeFormPage(access: recipeMember, initial: repo.value),
      );
      await tap(tester, find.byTooltip('Bỏ nguyên liệu').last);
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches, isEmpty);
      expect(find.textContaining('Thay hoặc bỏ nguyên liệu'), findsOneWidget);
      await tap(tester, find.byTooltip('Bỏ nguyên liệu'));
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches.single.toJson(), {'ingredients': []});
    },
  );
  testWidgets('successful confirmed delete returns from detail', (
    tester,
  ) async {
    final repo = TestRecipesRepository();
    await host(
      tester,
      repo,
      const RecipeDetailPage(id: 'recipe-1', access: recipeMember),
    );
    await tap(tester, find.text('Xóa công thức'));
    await tap(tester, find.text('Xóa'));
    expect(repo.removed, ['recipe-1']);
    expect(find.text('Mở'), findsOneWidget);
  });
  testWidgets('unit field supports catalog selection and note edit', (
    tester,
  ) async {
    final repo = TestRecipesRepository();
    await host(
      tester,
      repo,
      RecipeFormPage(access: recipeMember, initial: repo.value),
    );
    await tap(tester, find.text('Sửa nguyên liệu'));
    await tap(tester, find.byTooltip('Chọn từ danh sách'));
    await tap(tester, find.text('Kilôgam').last);
    await tester.enterText(field('Ghi chú nguyên liệu'), 'Luộc mềm');
    await tap(tester, find.text('Xong'));
    await tap(tester, find.text('Lưu công thức'));
    expect(repo.patches.single.ingredients!.single.note, 'Luộc mềm');
    expect(repo.patches.single.ingredients!.single.unitId, 'unit-1');
  });
  testWidgets('without group no recipe requests; callback opens group flow', (
    tester,
  ) async {
    var opened = false;
    final repo = TestRecipesRepository();
    await host(
      tester,
      repo,
      RecipesPage(access: null, onOpenGroups: () => opened = true),
    );
    expect(repo.queries, isEmpty);
    await tap(tester, find.text('Mở nhóm gia đình'));
    expect(opened, isTrue);
  });
  testWidgets('list searches and filters common/group, opens direct detail', (
    tester,
  ) async {
    final repo = TestRecipesRepository();
    await host(tester, repo, const RecipesPage(access: recipeMember));
    expect(find.text('Canh rau'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Canh');
    await tap(tester, find.byTooltip('Tìm kiếm'));
    expect(repo.queries.last.search, 'Canh');
    await tap(tester, find.byType(DropdownButton<RecipeScope>));
    await tap(tester, find.text('Dùng chung').last);
    expect(repo.queries.last.scope, RecipeScope.COMMON);
    expect(repo.queries.last.page, 1);
    await tap(tester, find.text('Canh rau'));
    expect(find.text('Chi tiết công thức'), findsOneWidget);
    expect(repo.detailReads, 1);
  });
  testWidgets(
    'group switch rebuilds loader and clears previous search/filter state',
    (tester) async {
      final repo = TestRecipesRepository();
      RecipeAccess access = recipeMember;
      late StateSetter update;
      await tester.pumpWidget(
        RepositoryProvider<RecipesRepository>.value(
          value: repo,
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return RecipesPage(access: access);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Canh');
      update(
        () => access = const RecipeAccess(groupId: 'group-2', userId: 'user-1'),
      );
      await tester.pumpAndSettle();
      expect(repo.queries.length, 2);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
  );
  testWidgets(
    'common detail is read-only for member and renders text without active HTML',
    (tester) async {
      final repo = TestRecipesRepository()
        ..value = Recipe.fromJson(
          recipeJson(
            groupId: null,
            html: '<p>Rửa rau</p><script>bad()</script><img src="https://bad/a"><a href="javascript:x">Nấu chín</a>',
          ),
        );
      await host(
        tester,
        repo,
        const RecipeDetailPage(id: 'recipe-1', access: recipeMember),
      );
      expect(find.text('Sửa công thức'), findsNothing);
      expect(find.text('Xóa công thức'), findsNothing);
      expect(find.byType(SelectableText), findsOneWidget);
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        'Rửa rau\nNấu chín',
      );
      expect(find.byType(Image), findsNothing);
    },
  );
  testWidgets(
    'metadata-only edit preserves inactive ingredients, exact HTML and image path',
    (tester) async {
      final repo = TestRecipesRepository()
        ..value = Recipe.fromJson(
          recipeJson(
            ingredients: [ingredientJson(active: false)],
            html: '<p data-x="v"><b>Nấu</b> &amp; ăn</p>',
          ),
        );
      await host(
        tester,
        repo,
        RecipeFormPage(access: recipeMember, initial: repo.value),
      );
      await tester.enterText(field('Tên công thức'), 'Canh mới');
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches.single.toJson(), {'name': 'Canh mới'});
      expect(find.text('Mở'), findsOneWidget);
    },
  );
  testWidgets(
    'unchanged editor closes without PATCH; clearing instructions sends null',
    (tester) async {
      final repo = TestRecipesRepository()
        ..value = Recipe.fromJson(
          recipeJson(html: '<script>only hidden</script>'),
        );
      await host(
        tester,
        repo,
        RecipeFormPage(access: recipeMember, initial: repo.value),
      );
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches, isEmpty);
      await tap(tester, find.text('Mở'));
      await tap(tester, find.text('Xóa hướng dẫn'));
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches.single.toJson(), {'instructionsHtml': null});
    },
  );
  testWidgets(
    'edit instructions escapes markup and clears optional description/servings',
    (tester) async {
      final repo = TestRecipesRepository();
      await host(
        tester,
        repo,
        RecipeFormPage(access: recipeMember, initial: repo.value),
      );
      await tester.enterText(field('Mô tả'), '');
      await tester.enterText(field('Số khẩu phần (tùy chọn)'), '');
      await tester.enterText(field('Hướng dẫn nấu'), '<b>Nấu</b>\nĂn');
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.patches.single.toJson(), {
        'description': null,
        'servings': null,
        'instructionsHtml': '<p>&lt;b&gt;Nấu&lt;/b&gt;<br>Ăn</p>',
      });
    },
  );
  testWidgets('reorder and remove serialize full replacement in new order', (
    tester,
  ) async {
    final repo = TestRecipesRepository()
      ..value = Recipe.fromJson(
        recipeJson(
          ingredients: [
            ingredientJson(order: 5),
            ingredientJson(foodId: 'food-2', order: 9),
          ],
        ),
      );
    await host(
      tester,
      repo,
      RecipeFormPage(access: recipeMember, initial: repo.value),
    );
    await tap(tester, find.byTooltip('Đưa lên').last);
    await tap(tester, find.text('Lưu công thức'));
    final ingredients = repo.patches.single.toJson()['ingredients'] as List;
    expect((ingredients.first as Map)['foodId'], 'food-2');
    expect((ingredients.first as Map)['sortOrder'], 0);
    await tap(tester, find.text('Mở'));
    await tap(tester, find.byTooltip('Bỏ nguyên liệu').first);
    await tap(tester, find.byTooltip('Bỏ nguyên liệu'));
    await tap(tester, find.text('Lưu công thức'));
    expect(repo.patches.last.toJson()['ingredients'], isEmpty);
  });
  testWidgets(
    'Catalog picker reused with group context; duplicate food refused',
    (tester) async {
      final repo = TestRecipesRepository();
      final catalog = TestCatalogRepository();
      await host(
        tester,
        repo,
        RecipeFormPage(access: recipeMember, initial: repo.value),
        catalog: catalog,
      );
      await tap(tester, find.text('Thêm nguyên liệu'));
      await tap(tester, find.text('Chọn thực phẩm'));
      await tap(tester, find.text('Cà rốt').last);
      expect(catalog.foodQueries.last.groupId, 'group-1');
      expect(find.text('Thực phẩm này đã có trong công thức.'), findsOneWidget);
      await tap(tester, find.text('Hủy'));
      expect(repo.patches, isEmpty);
    },
  );
  testWidgets(
    'admin common creation picks global Catalog and validates decimal input',
    (tester) async {
      final repo = TestRecipesRepository();
      final catalog = TestCatalogRepository();
      await host(
        tester,
        repo,
        const RecipeFormPage(access: recipeAdmin),
        catalog: catalog,
      );
      await tester.enterText(field('Tên công thức'), 'Món mới');
      await tap(tester, find.byType(DropdownButton<RecipeScope>));
      await tap(tester, find.text('Dùng chung').last);
      await tap(tester, find.text('Thêm nguyên liệu'));
      await tap(tester, find.text('Chọn thực phẩm'));
      await tap(tester, find.text('Cà rốt').last);
      expect(catalog.foodQueries.last.groupId, isNull);
      await tester.enterText(field('Số lượng'), '0');
      await tap(tester, find.text('Xong'));
      expect(find.text('Giá trị phải lớn hơn 0.'), findsOneWidget);
      await tester.enterText(field('Số lượng'), '0.125');
      await tap(tester, find.text('Xong'));
      await tap(tester, find.text('Lưu công thức'));
      expect(repo.creates.single.scope, RecipeScope.COMMON);
      expect(repo.creates.single.ingredients.single.quantity, '0.125');
    },
  );
  testWidgets('form keeps draft on API error and duplicate submit is blocked', (
    tester,
  ) async {
    final pending = Completer<Recipe>();
    final repo = TestRecipesRepository()..write = () => pending.future;
    await host(tester, repo, const RecipeFormPage(access: recipeMember));
    await tester.enterText(field('Tên công thức'), 'Món mới');
    await tester.ensureVisible(find.text('Lưu công thức'));
    await tester.tap(find.text('Lưu công thức'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Đang lưu...'),
          )
          .onPressed,
      isNull,
    );
    pending.completeError(const ApiException('Forbidden', statusCode: 403));
    await tester.pumpAndSettle();
    expect(repo.creates.length, 1);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: field('Tên công thức'),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      'Món mới',
    );
    expect(find.textContaining('Bạn không có quyền'), findsWidgets);
  });
  testWidgets(
    'delete requires confirmation, meal-plan usage error stays visible',
    (tester) async {
      final repo = TestRecipesRepository();
      await host(
        tester,
        repo,
        const RecipeDetailPage(id: 'recipe-1', access: recipeMember),
      );
      await tap(tester, find.text('Xóa công thức'));
      await tap(tester, find.text('Hủy'));
      expect(repo.removed, isEmpty);
      await tap(tester, find.text('Xóa công thức'));
      repo.removeFailure = const ApiException(
        'Recipe is used by meal plans and cannot be deleted',
        statusCode: 400,
      );
      await tap(tester, find.text('Xóa'));
      expect(repo.removed, ['recipe-1']);
      expect(
        find.textContaining('đang được dùng trong kế hoạch'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'phone keyboard keeps ingredient dialog scrollable with no overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: TestCatalogRepository(),
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showRecipeIngredientDialog(
                    context,
                    groupId: 'group-1',
                    usedFoodIds: {},
                  ),
                  child: const Text('Nguyên liệu'),
                ),
              ),
            ),
          ),
        ),
      );
      await tap(tester, find.text('Nguyên liệu'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Xong'));
      final exception = tester.takeException();
      printOnFailure('Dialog exception: $exception');
      expect(exception, isNull);
      expect(find.text('Vui lòng nhập số lượng.'), findsOneWidget);
    },
  );
}
