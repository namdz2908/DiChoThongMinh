import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/meal_plans/meal_plans.dart';
import 'package:flutter_test/flutter_test.dart';

import 'meal_plan_test_support.dart';

const _query = MealPlanQuery(from: '2026-12-01', to: '2026-12-31');
void main() {
  test(
    'stale request failure cannot overwrite newer date/filter result',
    () async {
      final first = Completer<PageResult<MealPlan>>();
      final second = Completer<PageResult<MealPlan>>();
      final repo = TestMealPlansRepository()
        ..listRead = (q) => q.status == null ? first.future : second.future;
      final cubit = MealPlansCubit(repo, query: _query);
      final a = cubit.load();
      final b = cubit.load(
        query: const MealPlanQuery(
          from: '2026-12-01',
          to: '2026-12-31',
          status: MealPlanStatus.CANCELLED,
        ),
      );
      second.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
      await b;
      first.completeError(const ApiException('old', statusCode: 500));
      await a;
      expect(cubit.state.status, MealLoadStatus.empty);
      expect(cubit.state.query.status, MealPlanStatus.CANCELLED);
      await cubit.close();
    },
  );
  test(
    'refresh keeps data on network failure and explicit retry recovers',
    () async {
      final repo = TestMealPlansRepository();
      final cubit = MealPlansCubit(repo, query: _query);
      await cubit.load();
      repo.readFailure = const ApiException('offline');
      await cubit.load();
      expect(cubit.state.failure?.kind, MealFailureKind.network);
      expect(cubit.state.data?.items.single.id, 'plan-1');
      repo.readFailure = null;
      await cubit.load();
      expect(cubit.state.status, MealLoadStatus.success);
      await cubit.close();
    },
  );
  test(
    'changing range clears previous data; exhausted list cannot page forward',
    () async {
      final repo = TestMealPlansRepository();
      final cubit = MealPlansCubit(repo, query: _query);
      await cubit.load();
      await cubit.goToPage(2);
      expect(repo.queries, hasLength(1));
      repo.readFailure = const ApiException('Forbidden', statusCode: 403);
      await cubit.load(
        query: const MealPlanQuery(from: '2027-01-01', to: '2027-01-31'),
      );
      expect(cubit.state.data, isNull);
      expect(cubit.state.failure?.kind, MealFailureKind.forbidden);
      await cubit.close();
    },
  );
  test(
    'late detail response after reload/close does not replace newer data',
    () async {
      final a = Completer<MealPlan>();
      final b = Completer<MealPlan>();
      var reads = 0;
      final repo = TestMealPlansRepository()
        ..detailRead = () => reads++ == 0 ? a.future : b.future;
      final cubit = MealPlanDetailCubit(repo, 'plan-1');
      final old = cubit.load();
      final next = cubit.load();
      b.complete(planWithStatus(repo.value, MealPlanStatus.COMPLETED));
      await next;
      await cubit.close();
      a.completeError(const FormatException());
      await old;
      expect(cubit.state.data?.status, MealPlanStatus.COMPLETED);
    },
  );
  test('foreign group and terminal meals blocked before writes', () async {
    final repo = TestMealPlansRepository();
    final cubit = MealPlanActionsCubit(repo, access: mealMember);
    expect(
      await cubit.update(
        MealPlan.fromJson(mealPlanJson(groupId: 'other')),
        UpdateMealPlan(note: const MealPlanChange.set('X')),
      ),
      isFalse,
    );
    expect(cubit.state.failure?.kind, MealFailureKind.forbidden);
    for (final status in [MealPlanStatus.COMPLETED, MealPlanStatus.CANCELLED]) {
      expect(
        await cubit.transition(
          planWithStatus(repo.value, status),
          MealPlanStatus.COMPLETED,
        ),
        isFalse,
      );
      expect(cubit.state.failure?.requiresReload, isTrue);
    }
    expect(repo.patches, isEmpty);
    expect(repo.transitions, isEmpty);
    await cubit.close();
  });
  test(
    'member may edit another creator plan and complete using server response',
    () async {
      final repo = TestMealPlansRepository();
      final cubit = MealPlanActionsCubit(repo, access: mealMember);
      expect(
        await cubit.update(
          repo.value,
          UpdateMealPlan(note: const MealPlanChange.set(null)),
        ),
        isTrue,
      );
      expect(
        await cubit.transition(repo.value, MealPlanStatus.COMPLETED),
        isTrue,
      );
      expect(cubit.state.savedPlan?.status, MealPlanStatus.COMPLETED);
      await cubit.close();
    },
  );
  test('pending create locks duplicate create, edit and completion', () async {
    final pending = Completer<MealPlan>();
    final repo = TestMealPlansRepository()..write = () => pending.future;
    final cubit = MealPlanActionsCubit(repo, access: mealMember);
    final first = cubit.create(
      CreateMealPlan(
        plannedDate: '2026-12-20',
        mealPeriod: MealPeriod.DINNER,
        items: [],
      ),
    );
    expect(
      await cubit.create(
        CreateMealPlan(
          plannedDate: '2026-12-20',
          mealPeriod: MealPeriod.DINNER,
          items: [],
        ),
      ),
      isFalse,
    );
    expect(
      await cubit.transition(repo.value, MealPlanStatus.COMPLETED),
      isFalse,
    );
    pending.complete(repo.value);
    expect(await first, isTrue);
    expect(repo.creates, hasLength(1));
    expect(repo.transitions, isEmpty);
    await cubit.close();
  });
  test(
    'completion failure never retries mutation or claims completed',
    () async {
      final repo = TestMealPlansRepository()
        ..writeFailure = const ApiException(
          'Insufficient usable inventory for food private-id in unit private-unit',
          statusCode: 409,
        );
      final cubit = MealPlanActionsCubit(repo, access: mealMember);
      expect(
        await cubit.transition(repo.value, MealPlanStatus.COMPLETED),
        isFalse,
      );
      expect(repo.transitions, [MealPlanStatus.COMPLETED]);
      expect(cubit.state.completed, isFalse);
      expect(cubit.state.failure?.message, isNot(contains('private-id')));
      expect(cubit.state.failure?.requiresReload, isTrue);
      await cubit.close();
    },
  );
  test('failure mapping distinguishes occupied slot from stale state and missing base servings', () {
    expect(
      MealFailure.fromError(
        const ApiException(
          'A meal plan already exists for this date and meal period',
          statusCode: 409,
        ),
      ).requiresReload,
      isFalse,
    );
    expect(
      MealFailure.fromError(
        const ApiException(
          'Recipe secret needs base servings before it can be scaled',
          statusCode: 409,
        ),
      ).message,
      contains('khẩu phần gốc'),
    );
    for (final pair in {
      400: MealFailureKind.validation,
      401: MealFailureKind.unauthorized,
      403: MealFailureKind.forbidden,
      404: MealFailureKind.notFound,
      409: MealFailureKind.conflict,
      500: MealFailureKind.server,
    }.entries) {
      expect(
        MealFailure.fromError(ApiException('error', statusCode: pair.key)).kind,
        pair.value,
      );
    }
    expect(
      MealFailure.fromError(const FormatException()).kind,
      MealFailureKind.invalidResponse,
    );
  });
}
