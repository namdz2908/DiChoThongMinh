import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recipes/recipe_test_support.dart';
import '../shopping/shopping_test_support.dart';
import 'meal_plan_test_support.dart';
import 'suggestions_test_support.dart';
import 'suggestions_widget_support.dart';

void main() {
  testWidgets('no group makes no preview request and offers group flow', (
    tester,
  ) async {
    final repo = TestMealSuggestionsRepository();
    var opened = false;
    await suggestionsHost(
      tester,
      MealSuggestionsPage(access: null, onOpenGroups: () => opened = true),
      meals: repo,
    );
    expect(repo.queries, isEmpty);
    await suggestionTap(tester, find.text('Mở nhóm gia đình'));
    expect(opened, isTrue);
  });
  testWidgets(
    'valid servings/max fields submit exact query and render original shortage values',
    (tester) async {
      final repo = TestMealSuggestionsRepository();
      await suggestionsHost(
        tester,
        const MealSuggestionsPage(access: mealMember),
        meals: repo,
      );
      await tester.enterText(
        suggestionField('Khẩu phần gợi ý (tùy chọn)'),
        '0.0001',
      );
      await tester.enterText(suggestionField('Số món tối đa (1–50)'), '5');
      await suggestionTap(tester, find.text('Xem gợi ý món ăn'));
      expect(repo.queries.last.toJson(), {
        'maxResults': 5,
        'servings': '0.0001',
      });
      expect(find.textContaining('0.0001 khẩu phần'), findsOneWidget);
      await suggestionTap(tester, find.text('Chi tiết nguyên liệu'));
      expect(
        find.text('Cần: 2.000\nTrong tủ: 1.250\nThiếu: 0.750'),
        findsOneWidget,
      );
    },
  );
  testWidgets('invalid input does not send another preview request', (
    tester,
  ) async {
    final repo = TestMealSuggestionsRepository();
    await suggestionsHost(
      tester,
      const MealSuggestionsPage(access: mealMember),
      meals: repo,
    );
    await tester.enterText(suggestionField('Khẩu phần gợi ý (tùy chọn)'), '0');
    await tester.enterText(suggestionField('Số món tối đa (1–50)'), '51');
    await suggestionTap(tester, find.text('Xem gợi ý món ăn'));
    expect(repo.queries, hasLength(1));
    expect(find.text('Nhập số nguyên từ 1 đến 50.'), findsOneWidget);
    expect(find.textContaining('Nhập khẩu phần lớn hơn 0'), findsOneWidget);
  });
  testWidgets(
    'draft edits do not relabel old results; explicit refresh uses applied query',
    (tester) async {
      final repo = TestMealSuggestionsRepository();
      await suggestionsHost(
        tester,
        const MealSuggestionsPage(access: mealMember),
        meals: repo,
      );
      await tester.enterText(
        suggestionField('Khẩu phần gợi ý (tùy chọn)'),
        '4',
      );
      await tester.pumpAndSettle();
      expect(repo.queries, hasLength(1));
      expect(
        find.textContaining('kết quả bên dưới vẫn theo yêu cầu trước'),
        findsOneWidget,
      );
      await suggestionTap(tester, find.byTooltip('Tải lại gợi ý'));
      expect(repo.queries.last.servings, isNull);
      await suggestionTap(tester, find.text('Xem gợi ý món ăn'));
      expect(repo.queries.last.servings, '4');
    },
  );
  testWidgets(
    'missing base warning is localized and failed refresh labels retained data as old',
    (tester) async {
      final repo = TestMealSuggestionsRepository()
        ..value = MealSuggestionsPreview.fromJson(
          mealPreviewJson(
            suggestions: [
              suggestedMealJson(
                warnings: [
                  'Recipe has no base servings; quantities are unscaled',
                ],
              ),
            ],
          ),
        );
      await suggestionsHost(
        tester,
        const MealSuggestionsPage(access: mealMember),
        meals: repo,
      );
      expect(
        find.textContaining('chưa được điều chỉnh theo khẩu phần yêu cầu'),
        findsOneWidget,
      );
      repo.failure = const ApiException('offline');
      await suggestionTap(tester, find.byTooltip('Tải lại gợi ý'));
      expect(find.text('Canh rau'), findsOneWidget);
      expect(find.textContaining('kết quả xem trước cũ'), findsOneWidget);
      repo.failure = null;
      await suggestionTap(tester, find.text('Tải lại gợi ý'));
      expect(find.textContaining('kết quả xem trước cũ'), findsNothing);
    },
  );
  testWidgets(
    'existing Recipe detail is reused and return refreshes preview without mutations',
    (tester) async {
      final repo = TestMealSuggestionsRepository();
      final recipes = TestRecipesRepository();
      final plans = TestMealPlansRepository();
      final lists = TestShoppingRepository();
      await suggestionsHost(
        tester,
        const MealSuggestionsPage(access: mealMember),
        meals: repo,
        recipes: recipes,
        plans: plans,
        lists: lists,
      );
      await suggestionTap(tester, find.text('Xem công thức'));
      expect(find.text('Chi tiết công thức'), findsOneWidget);
      expect(recipes.detailReads, 1);
      await suggestionTap(tester, find.byType(BackButton));
      expect(repo.queries, hasLength(2));
      expect(recipes.creates, isEmpty);
      expect(recipes.patches, isEmpty);
      expect(recipes.removed, isEmpty);
      expect(plans.creates, isEmpty);
      expect(plans.transitions, isEmpty);
      expect(lists.calls, isEmpty);
    },
  );
  testWidgets(
    'meal page entry opens preview and does not create or complete plans',
    (tester) async {
      final plans = TestMealPlansRepository();
      final repo = TestMealSuggestionsRepository();
      await suggestionsHost(
        tester,
        const MealPlansPage(access: mealMember),
        plans: plans,
        meals: repo,
      );
      await suggestionTap(tester, find.text('Gợi ý món ăn'));
      expect(find.text('Xem gợi ý món ăn'), findsOneWidget);
      await suggestionTap(tester, find.byType(BackButton));
      expect(plans.queries, hasLength(2));
      expect(plans.creates, isEmpty);
      expect(plans.patches, isEmpty);
      expect(plans.transitions, isEmpty);
    },
  );
  testWidgets(
    'group switch resets draft and ignores old group pending preview',
    (tester) async {
      final repo = TestMealSuggestionsRepository();
      final pending = Completer<MealSuggestionsPreview>();
      var reads = 0;
      repo.read = (_) =>
          reads++ == 0 ? pending.future : Future.value(repo.value);
      MealPlanAccess access = mealMember;
      late StateSetter update;
      await tester.pumpWidget(
        suggestionsApp(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MealSuggestionsPage(access: access);
            },
          ),
          meals: repo,
        ),
      );
      await tester.pump();
      await tester.enterText(
        suggestionField('Khẩu phần gợi ý (tùy chọn)'),
        '4',
      );
      update(
        () =>
            access = const MealPlanAccess(groupId: 'group-2', userId: 'user-1'),
      );
      await tester.pumpAndSettle();
      pending.completeError(const ApiException('old'));
      await tester.pumpAndSettle();
      expect(repo.queries, hasLength(2));
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: suggestionField('Khẩu phần gợi ý (tùy chọn)'),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(find.text('Canh rau'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets(
      'meal preview at $size fits keyboard, validation and long result quantities',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
        });
        await suggestionsHost(
          tester,
          const MealSuggestionsPage(access: mealMember),
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        await tester.enterText(suggestionField('Số món tối đa (1–50)'), '0');
        await suggestionTap(tester, find.text('Xem gợi ý món ăn'));
        final exception = tester.takeException();
        printOnFailure('Meal preview exception: $exception');
        expect(exception, isNull);
        expect(find.text('Nhập số nguyên từ 1 đến 50.'), findsOneWidget);
      },
    );
  }
}
