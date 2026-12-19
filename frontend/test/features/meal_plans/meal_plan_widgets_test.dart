import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../recipes/recipe_test_support.dart';
import 'meal_plan_test_support.dart';
import 'meal_plan_widget_support.dart';

const _query = MealPlanQuery(from: '2026-12-01', to: '2026-12-31');
void main() {
  testWidgets('no membership guides user to groups without any requests', (
    tester,
  ) async {
    final repo = TestMealPlansRepository();
    var opened = false;
    await mealHost(
      tester,
      repo,
      MealPlansPage(access: null, onOpenGroups: () => opened = true),
    );
    expect(repo.queries, isEmpty);
    await mealTap(tester, find.text('Mở nhóm gia đình'));
    expect(opened, isTrue);
  });
  testWidgets(
    'list range/status/pagination use typed query with empty and error states',
    (tester) async {
      final repo = TestMealPlansRepository();
      repo.listRead = (q) async => PageResult(
        items: q.status == null ? [repo.value] : [],
        page: q.page,
        pageSize: 20,
        total: q.status == null ? 41 : 0,
      );
      await mealHost(
        tester,
        repo,
        const MealPlansPage(access: mealMember, initialQuery: _query),
      );
      expect(repo.queries.single.from, '2026-12-01');
      await mealTap(tester, find.byTooltip('Trang sau'));
      expect(repo.queries.last.page, 2);
      await mealTap(tester, find.byType(DropdownButton<MealPlanStatus>));
      await mealTap(tester, find.text('Đã hủy').last);
      expect(repo.queries.last.status, MealPlanStatus.CANCELLED);
      expect(repo.queries.last.page, 1);
      expect(
        find.text('Chưa có kế hoạch trong khoảng ngày này.'),
        findsOneWidget,
      );
      repo.listRead = null;
      repo.readFailure = const ApiException('offline');
      await mealTap(tester, find.byTooltip('Tải lại'));
      expect(
        find.textContaining('Không kết nối được máy chủ.'),
        findsOneWidget,
      );
      repo.readFailure = null;
      await mealTap(tester, find.widgetWithText(TextButton, 'Tải lại'));
      expect(find.text('Bữa tối · 2026-12-20'), findsOneWidget);
    },
  );
  testWidgets('range picker cancellation leaves query untouched', (
    tester,
  ) async {
    final repo = TestMealPlansRepository();
    await mealHost(
      tester,
      repo,
      const MealPlansPage(access: mealMember, initialQuery: _query),
    );
    await mealTap(tester, find.text('2026-12-01 → 2026-12-31'));
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await mealTap(tester, find.byType(CloseButton));
    expect(find.byType(DateRangePickerDialog), findsNothing);
    expect(repo.queries, hasLength(1));
  });
  testWidgets(
    'switching group builds fresh loader and removes previous filter state',
    (tester) async {
      final repo = TestMealPlansRepository();
      MealPlanAccess access = mealMember;
      late StateSetter change;
      await tester.pumpWidget(
        RepositoryProvider<MealPlansRepository>.value(
          value: repo,
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return MealPlansPage(access: access, initialQuery: _query);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await mealTap(tester, find.byType(DropdownButton<MealPlanStatus>));
      await mealTap(tester, find.text('Đã hủy').last);
      change(
        () =>
            access = const MealPlanAccess(groupId: 'group-2', userId: 'user-1'),
      );
      await tester.pumpAndSettle();
      expect(repo.queries.last.status, isNull);
      expect(repo.queries.last.page, 1);
    },
  );
  for (final status in ['COMPLETED', 'CANCELLED']) {
    testWidgets(
      'terminal $status plan is read-only in detail and direct form route',
      (tester) async {
        final repo = TestMealPlansRepository()
          ..value = MealPlan.fromJson(mealPlanJson(status: status));
        await mealHost(
          tester,
          repo,
          const MealPlanDetailPage(id: 'plan-1', access: mealMember),
        );
        expect(find.text('Sửa kế hoạch'), findsNothing);
        expect(find.text('Hoàn tất bữa ăn'), findsNothing);
        expect(find.text('Hủy kế hoạch'), findsNothing);
        await mealHost(
          tester,
          repo,
          MealPlanFormPage(access: mealMember, initial: repo.value),
        );
        expect(find.text('Lưu kế hoạch'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'completion needs confirmation; pending request locks controls and triggers inventory refresh once',
    (tester) async {
      final repo = TestMealPlansRepository();
      final pending = Completer<MealPlan>();
      var invalidations = 0;
      repo.statusWrite = (next) => pending.future;
      await mealHost(
        tester,
        repo,
        MealPlanDetailPage(
          id: 'plan-1',
          access: mealMember,
          onInventoryChanged: () => invalidations++,
        ),
      );
      await mealTap(tester, find.text('Hoàn tất bữa ăn'));
      expect(find.textContaining('trừ nguyên liệu'), findsOneWidget);
      await mealTap(tester, find.text('Quay lại'));
      expect(repo.transitions, isEmpty);
      expect(invalidations, 0);
      await mealTap(tester, find.text('Hoàn tất bữa ăn'));
      await tester.tap(find.text('Xác nhận hoàn tất'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.transitions, [MealPlanStatus.COMPLETED]);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Hoàn tất bữa ăn'),
            )
            .onPressed,
        isNull,
      );
      repo.value = planWithStatus(repo.value, MealPlanStatus.COMPLETED);
      pending.complete(repo.value);
      await tester.pumpAndSettle();
      expect(find.text('Đã hoàn tất'), findsOneWidget);
      expect(find.text('Hoàn tất bữa ăn'), findsNothing);
      expect(invalidations, 1);
    },
  );
  testWidgets(
    'cancellation confirms terminal state without inventory invalidation',
    (tester) async {
      final repo = TestMealPlansRepository();
      var invalidations = 0;
      await mealHost(
        tester,
        repo,
        MealPlanDetailPage(
          id: 'plan-1',
          access: mealMember,
          onInventoryChanged: () => invalidations++,
        ),
      );
      await mealTap(tester, find.text('Hủy kế hoạch'));
      expect(repo.transitions, isEmpty);
      await mealTap(tester, find.text('Xác nhận hủy'));
      expect(repo.transitions, [MealPlanStatus.CANCELLED]);
      expect(invalidations, 0);
      expect(find.text('Đã hủy'), findsOneWidget);
    },
  );
  testWidgets(
    'inventory shortage shows localized conflict and reloads without retry',
    (tester) async {
      final repo = TestMealPlansRepository()
        ..writeFailure = const ApiException(
          'Insufficient usable inventory for food secret-id in unit secret-unit',
          statusCode: 409,
        );
      await mealHost(
        tester,
        repo,
        const MealPlanDetailPage(id: 'plan-1', access: mealMember),
      );
      await mealTap(tester, find.text('Hoàn tất bữa ăn'));
      await mealTap(tester, find.text('Xác nhận hoàn tất'));
      expect(repo.transitions, hasLength(1));
      expect(repo.detailReads, 2);
      expect(
        find.textContaining('Tủ lạnh không đủ nguyên liệu'),
        findsOneWidget,
      );
      expect(find.textContaining('secret-id'), findsNothing);
    },
  );
  testWidgets(
    'ambiguous completion timeout reads server state and does not offer a second completion',
    (tester) async {
      final repo = TestMealPlansRepository();
      var invalidations = 0;
      repo.statusWrite = (next) async {
        repo.value = planWithStatus(repo.value, MealPlanStatus.COMPLETED);
        throw const ApiException('offline');
      };
      await mealHost(
        tester,
        repo,
        MealPlanDetailPage(
          id: 'plan-1',
          access: mealMember,
          onInventoryChanged: () => invalidations++,
        ),
      );
      await mealTap(tester, find.text('Hoàn tất bữa ăn'));
      await mealTap(tester, find.text('Xác nhận hoàn tất'));
      expect(repo.transitions, hasLength(1));
      expect(find.text('Đã hoàn tất'), findsOneWidget);
      expect(find.text('Hoàn tất bữa ăn'), findsNothing);
      expect(invalidations, 1);
    },
  );
  testWidgets('return from conflicting edit reloads terminal server state', (
    tester,
  ) async {
    final repo = TestMealPlansRepository()
      ..writeFailure = const ApiException(
        'Meal plan changed concurrently; retry the request',
        statusCode: 409,
      );
    await mealHost(
      tester,
      repo,
      const MealPlanDetailPage(id: 'plan-1', access: mealMember),
    );
    await mealTap(tester, find.text('Sửa kế hoạch'));
    await tester.enterText(mealField('Ghi chú kế hoạch'), 'Bản nháp');
    await mealTap(tester, find.text('Lưu kế hoạch'));
    repo.value = planWithStatus(repo.value, MealPlanStatus.CANCELLED);
    await mealTap(tester, find.text('Quay lại để tải dữ liệu mới'));
    expect(repo.detailReads, 2);
    expect(find.text('Sửa kế hoạch'), findsNothing);
    expect(find.text('Đã hủy'), findsOneWidget);
  });
  testWidgets('opens existing Recipe detail and reloads meal when returning', (
    tester,
  ) async {
    final repo = TestMealPlansRepository();
    final recipes = TestRecipesRepository();
    await mealHost(
      tester,
      repo,
      const MealPlanDetailPage(id: 'plan-1', access: mealMember),
      recipes: recipes,
    );
    await mealTap(tester, find.text('Xem công thức'));
    expect(find.text('Chi tiết công thức'), findsOneWidget);
    expect(recipes.detailReads, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repo.detailReads, 2);
  });
}
