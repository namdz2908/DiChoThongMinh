import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shopping_test_support.dart';

void main() {
  test(
    'validation messages are localized without exposing raw technical text',
    () {
      expect(
        ShoppingFailure.fromError(
          const ApiException(
            'Assignee must be a member of the group',
            statusCode: 400,
          ),
        ).message,
        'Người mua phải là thành viên của nhóm.',
      );
      expect(
        ShoppingFailure.fromError(
          const ApiException('raw technical validation', statusCode: 400),
        ).message,
        isNot(contains('raw technical')),
      );
    },
  );
  test('older requests cannot overwrite a newer filter', () async {
    final old = Completer<PageResult<ShoppingList>>();
    final fresh = Completer<PageResult<ShoppingList>>();
    final repository = TestShoppingRepository()
      ..onLists = (query) => query.status == null ? old.future : fresh.future;
    final cubit = ShoppingListsCubit(repository);
    addTearDown(cubit.close);
    final first = cubit.load();
    final second = cubit.load(
      query: const ShoppingQuery(status: ShoppingListStatus.ARCHIVED),
    );
    fresh.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await second;
    old.complete(
      PageResult(items: [repository.list], page: 1, pageSize: 20, total: 1),
    );
    await first;
    expect(cubit.state.status, ShoppingStatus.empty);
    expect(cubit.state.query.status, ShoppingListStatus.ARCHIVED);
  });
  test('refresh retains data on errors, and explicit retry recovers', () async {
    final repository = TestShoppingRepository();
    final cubit = ShoppingListsCubit(repository);
    addTearDown(cubit.close);
    await cubit.load();
    repository.readError = const ApiException('offline');
    await cubit.load();
    expect(cubit.state.data!.items.single.id, 'list-1');
    expect(cubit.state.failure!.kind, ShoppingFailureKind.network);
    repository.readError = null;
    await cubit.load();
    expect(cubit.state.status, ShoppingStatus.success);
    expect(cubit.state.failure, isNull);
  });
  test(
    'non-leader cannot create with assignee or reassign through Cubit',
    () async {
      final repository = TestShoppingRepository();
      final cubit = ShoppingActionsCubit(repository, isLeader: false);
      addTearDown(cubit.close);
      expect(await cubit.assign('list-1', 'user-2'), isFalse);
      expect(
        await cubit.create(
          const CreateShoppingList(
            name: 'Test',
            plannedDate: '2026-12-20',
            assignedToUserId: 'user-2',
          ),
        ),
        isFalse,
      );
      expect(repository.calls, isEmpty);
      expect(cubit.state.failure!.kind, ShoppingFailureKind.forbidden);
    },
  );
  test(
    'duplicate submit is locked and success returns the actual server list',
    () async {
      final repository = TestShoppingRepository()
        ..createPending = Completer<ShoppingList>();
      final cubit = ShoppingActionsCubit(repository, isLeader: false);
      addTearDown(cubit.close);
      const draft = CreateShoppingList(name: 'Test', plannedDate: '2026-12-20');
      final first = cubit.create(draft);
      expect(cubit.state.isSubmitting, isTrue);
      expect(await cubit.create(draft), isFalse);
      expect(repository.calls, ['create']);
      final serverList = ShoppingList.fromJson({
        ...shoppingListJson(items: []),
        'name': 'Tên từ máy chủ',
      });
      repository.createPending!.complete(serverList);
      expect(await first, isTrue);
      expect(cubit.state.savedList!.name, 'Tên từ máy chủ');
    },
  );
  test('conflict never becomes success or an automatic retry', () async {
    final repository = TestShoppingRepository()
      ..writeError = const ApiException('Internal message', statusCode: 409);
    final cubit = ShoppingActionsCubit(repository, isLeader: true);
    addTearDown(cubit.close);
    expect(await cubit.assign('list-1', null), isFalse);
    expect(repository.calls, ['assign']);
    expect(cubit.state.completed, isFalse);
    expect(cubit.state.failure!.kind, ShoppingFailureKind.conflict);
    expect(cubit.state.failure!.message, isNot(contains('Internal message')));
    cubit.clearFailure();
    expect(cubit.state.failure, isNull);
  });
  test('a response after disposal is ignored', () async {
    final pending = Completer<PageResult<ShoppingList>>();
    final repository = TestShoppingRepository()
      ..onLists = (_) => pending.future;
    final cubit = ShoppingListsCubit(repository);
    final operation = cubit.load();
    await cubit.close();
    pending.complete(PageResult(items: [], page: 1, pageSize: 20, total: 0));
    await operation;
    expect(cubit.state.status, ShoppingStatus.loading);
  });
}
