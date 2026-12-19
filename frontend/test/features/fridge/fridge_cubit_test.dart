import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fridge_test_support.dart';

void main() {
  test('late list responses never replace newer search and filters', () async {
    final old = Completer<PageResult<FridgeItem>>();
    final fresh = Completer<PageResult<FridgeItem>>();
    final repository = TestFridgeRepository()
      ..onList = (q) => q.search.isEmpty ? old.future : fresh.future;
    final cubit = FridgeListCubit(repository);
    addTearDown(cubit.close);
    final first = cubit.load();
    final second = cubit.load(
      query: const FridgeQuery(search: 'mới', storageLocation: 'Ngăn đá'),
    );
    fresh.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await second;
    old.complete(
      PageResult(items: [repository.item], page: 1, pageSize: 20, total: 1),
    );
    await first;
    expect(cubit.state.status, FridgeStatus.empty);
    expect(cubit.state.query.search, 'mới');
    expect(cubit.state.data!.items, isEmpty);
  });
  test('refresh preserves loaded stock on network failure and explicit retry recovers', () async {
    final repository = TestFridgeRepository();
    final cubit = FridgeListCubit(repository);
    addTearDown(cubit.close);
    await cubit.load();
    repository.readFailure = const ApiException('timeout');
    await cubit.load();
    expect(cubit.state.status, FridgeStatus.failure);
    expect(cubit.state.data!.items.single.id, 'lot-1');
    expect(cubit.state.failure!.kind, FridgeFailureKind.network);
    repository.readFailure = null;
    await cubit.load();
    expect(cubit.state.status, FridgeStatus.success);
    expect(cubit.state.failure, isNull);
  });
  test('duplicate submit is locked while a mutation is pending', () async {
    final repository = TestFridgeRepository()
      ..createPending = Completer<FridgeItem>();
    final cubit = FridgeActionsCubit(repository);
    addTearDown(cubit.close);
    const draft = CreateFridgeItem(
      foodId: 'food-1',
      unitId: 'unit-1',
      quantity: '1',
    );
    final first = cubit.create(draft);
    expect(cubit.state.isSubmitting, isTrue);
    expect(await cubit.create(draft), isFalse);
    expect(repository.calls.where((c) => c == 'create').length, 1);
    repository.createPending!.complete(repository.item);
    expect(await first, isTrue);
    expect(cubit.state.completed, isTrue);
  });
  test('409 is a failure and mutation is not retried automatically', () async {
    final repository = TestFridgeRepository()
      ..writeFailure = const ApiException(
        'private technical details',
        statusCode: 409,
      );
    final cubit = FridgeActionsCubit(repository);
    addTearDown(cubit.close);
    expect(await cubit.consume('lot-1', '0.25'), isFalse);
    expect(cubit.state.completed, isFalse);
    expect(cubit.state.failure!.kind, FridgeFailureKind.conflict);
    expect(cubit.state.failure!.message, isNot(contains('private technical')));
    expect(repository.calls, ['consume']);
  });
  test('completion after Cubit disposal does not emit or throw', () async {
    final pending = Completer<PageResult<FridgeItem>>();
    final repository = TestFridgeRepository()..onList = (_) => pending.future;
    final cubit = FridgeListCubit(repository);
    final operation = cubit.load();
    await cubit.close();
    pending.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await operation;
    expect(cubit.state.status, FridgeStatus.loading);
  });
  test('history and overview load typed data independently', () async {
    final repository = TestFridgeRepository();
    final history = FridgeHistoryCubit(
      repository,
      query: const InventoryQuery(eventType: InventoryEventType.DISCARDED),
    );
    final overview = FridgeOverviewCubit(repository);
    addTearDown(history.close);
    addTearDown(overview.close);
    await Future.wait([history.load(), overview.load(query: 7)]);
    expect(
      repository.historyQueries.single.eventType,
      InventoryEventType.DISCARDED,
    );
    expect(overview.state.data!.days, 7);
  });
}
