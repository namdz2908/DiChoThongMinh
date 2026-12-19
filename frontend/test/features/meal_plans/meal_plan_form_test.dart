import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:di_cho_thong_minh/features/meal_plans/widgets/meal_plan_item_dialog.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import '../recipes/recipe_test_support.dart';
import 'meal_plan_test_support.dart';
import 'meal_plan_widget_support.dart';

void main() {
  testWidgets(
    'member creates meal with Catalog food and existing Recipe without recipe writes',
    (tester) async {
      final repo = TestMealPlansRepository();
      final catalog = TestCatalogRepository();
      final recipes = TestRecipesRepository();
      await mealHost(
        tester,
        repo,
        const MealPlanFormPage(access: mealMember, initialDate: '2026-12-20'),
        catalog: catalog,
        recipes: recipes,
      );
      await mealTap(tester, find.byType(DropdownButton<MealPeriod>));
      await mealTap(tester, find.text('Bữa tối').last);
      await mealTap(tester, find.text('Thêm thực phẩm'));
      await mealTap(tester, find.text('Chọn thực phẩm'));
      await mealTap(tester, find.text('Cà rốt').last);
      await tester.enterText(mealField('Số lượng món'), '0.125');
      await mealTap(tester, find.text('Xong'));
      await mealTap(tester, find.text('Thêm công thức'));
      await mealTap(tester, find.text('Chọn công thức'));
      await mealTap(tester, find.text('Canh rau').last);
      await tester.enterText(mealField('Khẩu phần món (tùy chọn)'), '4.50');
      await mealTap(tester, find.text('Xong'));
      await mealTap(tester, find.text('Lưu kế hoạch'));
      final draft = repo.creates.single;
      expect(draft.plannedDate, '2026-12-20');
      expect(draft.mealPeriod, MealPeriod.DINNER);
      expect(draft.items.first.toJson(), {
        'foodId': 'food-1',
        'unitId': 'unit-1',
        'quantity': '0.125',
        'sortOrder': 0,
      });
      expect(draft.items.last.toJson(), {
        'recipeId': 'recipe-1',
        'servings': '4.50',
        'sortOrder': 1,
      });
      expect(catalog.foodQueries.single.groupId, 'group-1');
      expect(recipes.queries, hasLength(1));
      expect(recipes.creates, isEmpty);
      expect(recipes.patches, isEmpty);
    },
  );
  testWidgets(
    'metadata-only edit preserves inactive foods, recipe and original item order',
    (tester) async {
      final repo = TestMealPlansRepository()
        ..value = MealPlan.fromJson(
          mealPlanJson(items: [mealFoodJson(active: false), mealRecipeJson()]),
        );
      await mealHost(
        tester,
        repo,
        MealPlanFormPage(access: mealMember, initial: repo.value),
      );
      await tester.enterText(mealField('Ngày dự kiến'), '2026-12-21');
      await tester.enterText(mealField('Ghi chú kế hoạch'), '');
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches.single.toJson(), {
        'plannedDate': '2026-12-21',
        'note': null,
      });
    },
  );
  testWidgets('unchanged form exits without mutation', (tester) async {
    final repo = TestMealPlansRepository();
    await mealHost(
      tester,
      repo,
      MealPlanFormPage(access: mealMember, initial: repo.value),
    );
    await mealTap(tester, find.text('Lưu kế hoạch'));
    expect(repo.patches, isEmpty);
    expect(find.text('Mở'), findsOneWidget);
  });
  testWidgets(
    'reorder serializes both item types and explicit empty list clears all',
    (tester) async {
      final repo = TestMealPlansRepository();
      await mealHost(
        tester,
        repo,
        MealPlanFormPage(access: mealMember, initial: repo.value),
      );
      await mealTap(tester, find.byTooltip('Đưa lên').last);
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches.single.items!.first.toJson(), {
        'recipeId': 'recipe-1',
        'servings': '4',
        'sortOrder': 0,
      });
      await mealTap(tester, find.text('Mở'));
      await mealTap(tester, find.byTooltip('Bỏ món').first);
      await mealTap(tester, find.byTooltip('Bỏ món'));
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches.last.toJson(), {'items': []});
    },
  );
  testWidgets(
    'ingredient formatting alone does not replace existing meal items',
    (tester) async {
      final repo = TestMealPlansRepository();
      await mealHost(
        tester,
        repo,
        MealPlanFormPage(access: mealMember, initial: repo.value),
      );
      await mealTap(tester, find.text('Sửa món').first);
      await tester.enterText(mealField('Số lượng món'), '1.25');
      await mealTap(tester, find.text('Xong'));
      await tester.enterText(mealField('Ghi chú kế hoạch'), 'Ghi chú mới');
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches.single.toJson(), {'note': 'Ghi chú mới'});
    },
  );
  testWidgets(
    'changed item list requires removal of remaining inactive direct food',
    (tester) async {
      final repo = TestMealPlansRepository()
        ..value = MealPlan.fromJson(
          mealPlanJson(items: [mealFoodJson(active: false), mealRecipeJson()]),
        );
      await mealHost(
        tester,
        repo,
        MealPlanFormPage(access: mealMember, initial: repo.value),
      );
      await mealTap(tester, find.byTooltip('Bỏ món').last);
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches, isEmpty);
      expect(find.textContaining('Thay hoặc bỏ món'), findsWidgets);
      await mealTap(tester, find.byTooltip('Bỏ món'));
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches.single.toJson(), {'items': []});
    },
  );
  testWidgets('invalid calendar/quantity rejected before any API mutation', (
    tester,
  ) async {
    final repo = TestMealPlansRepository();
    await mealHost(
      tester,
      repo,
      const MealPlanFormPage(access: mealMember, initialDate: '2026-02-29'),
    );
    await mealTap(tester, find.text('Lưu kế hoạch'));
    expect(find.text('Nhập ngày hợp lệ theo YYYY-MM-DD.'), findsOneWidget);
    expect(repo.creates, isEmpty);
    await tester.enterText(mealField('Ngày dự kiến'), '2026-12-20');
    await mealTap(tester, find.text('Thêm thực phẩm'));
    await tester.enterText(mealField('Số lượng món'), '1,5');
    await mealTap(tester, find.text('Xong'));
    expect(find.textContaining('Dùng dấu chấm'), findsOneWidget);
    expect(repo.creates, isEmpty);
  });
  testWidgets('recipe without base servings requires blank custom servings', (
    tester,
  ) async {
    final repo = TestMealPlansRepository();
    final recipes = TestRecipesRepository()
      ..value = Recipe.fromJson(recipeJson()..['servings'] = null);
    await mealHost(
      tester,
      repo,
      const MealPlanFormPage(access: mealMember, initialDate: '2026-12-20'),
      recipes: recipes,
    );
    await mealTap(tester, find.text('Thêm công thức'));
    await mealTap(tester, find.text('Chọn công thức'));
    await mealTap(tester, find.text('Canh rau').last);
    await tester.enterText(mealField('Khẩu phần món (tùy chọn)'), '4');
    await mealTap(tester, find.text('Xong'));
    expect(
      find.textContaining('Công thức cần có khẩu phần gốc.'),
      findsOneWidget,
    );
    await tester.enterText(mealField('Khẩu phần món (tùy chọn)'), '');
    await mealTap(tester, find.text('Xong'));
    await mealTap(tester, find.text('Lưu kế hoạch'));
    expect(repo.creates.single.items.single.toJson(), {
      'recipeId': 'recipe-1',
      'sortOrder': 0,
    });
  });
  testWidgets('foreign-group recipe selection is refused', (tester) async {
    final repo = TestMealPlansRepository();
    final recipes = TestRecipesRepository()
      ..value = Recipe.fromJson(recipeJson(groupId: 'other'));
    await mealHost(
      tester,
      repo,
      const MealPlanFormPage(access: mealMember),
      recipes: recipes,
    );
    await mealTap(tester, find.text('Thêm công thức'));
    await mealTap(tester, find.text('Chọn công thức'));
    await mealTap(tester, find.text('Canh rau').last);
    expect(find.text('Công thức không còn khả dụng cho nhóm.'), findsOneWidget);
    expect(repo.creates, isEmpty);
  });
  testWidgets(
    'concurrent edit conflict keeps draft and blocks submit until reload',
    (tester) async {
      final repo = TestMealPlansRepository()
        ..writeFailure = const ApiException(
          'Meal plan changed concurrently; retry the request',
          statusCode: 409,
        );
      await mealHost(
        tester,
        repo,
        MealPlanFormPage(access: mealMember, initial: repo.value),
      );
      await tester.enterText(mealField('Ghi chú kế hoạch'), 'Giữ bản nháp');
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.patches, hasLength(1));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Lưu kế hoạch'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: mealField('Ghi chú kế hoạch'),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        'Giữ bản nháp',
      );
      await mealTap(tester, find.text('Quay lại để tải dữ liệu mới'));
      expect(repo.patches, hasLength(1));
    },
  );
  testWidgets(
    'occupied slot error allows user to correct date without automatic retry',
    (tester) async {
      final repo = TestMealPlansRepository()
        ..writeFailure = const ApiException(
          'A meal plan already exists for this date and meal period',
          statusCode: 409,
        );
      await mealHost(
        tester,
        repo,
        const MealPlanFormPage(access: mealMember, initialDate: '2026-12-20'),
      );
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.creates, hasLength(1));
      expect(find.textContaining('Đã có kế hoạch cho ngày'), findsWidgets);
      repo.writeFailure = null;
      await tester.enterText(mealField('Ngày dự kiến'), '2026-12-21');
      await mealTap(tester, find.text('Lưu kế hoạch'));
      expect(repo.creates, hasLength(2));
      expect(repo.creates.last.plannedDate, '2026-12-21');
    },
  );
  testWidgets(
    'in-flight submit disables save and server failure preserves draft',
    (tester) async {
      final pending = Completer<MealPlan>();
      final repo = TestMealPlansRepository()..write = () => pending.future;
      await mealHost(
        tester,
        repo,
        const MealPlanFormPage(access: mealMember, initialDate: '2026-12-20'),
      );
      await tester.enterText(mealField('Ghi chú kế hoạch'), 'Giữ lại');
      await tester.ensureVisible(find.text('Lưu kế hoạch'));
      await tester.tap(find.text('Lưu kế hoạch'));
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Đang lưu...'),
            )
            .onPressed,
        isNull,
      );
      pending.completeError(const ApiException('offline'));
      await tester.pumpAndSettle();
      expect(repo.creates, hasLength(1));
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: mealField('Ghi chú kế hoạch'),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        'Giữ lại',
      );
    },
  );
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    for (final recipe in [false, true]) {
      testWidgets(
        'item dialog $recipe fits $size with keyboard and validation errors',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.view.resetViewInsets();
          });
          final repo = TestMealPlansRepository();
          await mealHost(
            tester,
            repo,
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showMealPlanItemDialog(
                    context,
                    access: mealMember,
                    recipe: recipe,
                  ),
                  child: const Text('Món'),
                ),
              ),
            ),
          );
          await mealTap(tester, find.text('Món'));
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();
          await mealTap(tester, find.text('Xong'));
          final exception = tester.takeException();
          printOnFailure('Dialog exception: $exception');
          expect(exception, isNull);
          expect(repo.creates, isEmpty);
        },
      );
    }
  }
}
