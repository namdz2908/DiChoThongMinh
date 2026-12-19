import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_cubit.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

PageResult<String> _page(List<String> items, {int page = 1, int total = 1}) =>
    PageResult(items: items, page: page, pageSize: 20, total: total);

void main() {
  test('late results cannot overwrite a newer search', () async {
    final old = Completer<PageResult<String>>();
    final fresh = Completer<PageResult<String>>();
    final cubit = CatalogCubit<String>(
      (query) => query.search.isEmpty ? old.future : fresh.future,
    );
    addTearDown(cubit.close);
    final first = cubit.load();
    final second = cubit.search('rau');
    fresh.complete(_page(['Rau']));
    await second;
    old.complete(_page(['Cũ']));
    await first;
    expect(cubit.state.query.search, 'rau');
    expect(cubit.state.items, ['Rau']);
  });

  test(
    'refresh retains data while loading and on failure, then retry recovers',
    () async {
      var fail = false;
      final cubit = CatalogCubit<String>((_) async {
        if (fail) throw const ApiException('Failure', statusCode: 503);
        return _page(['Rau']);
      });
      addTearDown(cubit.close);
      await cubit.load();
      fail = true;
      final pending = cubit.load();
      expect(cubit.state.status, CatalogStatus.loading);
      expect(cubit.state.items, ['Rau']);
      await pending;
      expect(cubit.state.status, CatalogStatus.failure);
      expect(cubit.state.failure?.kind, CatalogFailureKind.server);
      expect(cubit.state.items, ['Rau']);
      fail = false;
      await cubit.load();
      expect(cubit.state.status, CatalogStatus.success);
      expect(cubit.state.failure, isNull);
    },
  );

  test('filters reset pagination while preserving scope and clearing category explicitly', () async {
    final queries = <CatalogQuery>[];
    final cubit = CatalogCubit<String>((query) async {
      queries.add(query);
      return _page(['Rau'], page: query.page, total: 45);
    }, query: const CatalogQuery(groupId: 'group-1'));
    addTearDown(cubit.close);
    await cubit.load();
    await cubit.nextPage();
    expect(cubit.state.query.page, 2);
    await cubit.filterCategory('category-1');
    expect(cubit.state.query.page, 1);
    await cubit.search(' rau ');
    expect(cubit.state.query.categoryId, 'category-1');
    expect(cubit.state.query.search, 'rau');
    expect(cubit.state.query.groupId, 'group-1');
    await cubit.filterCategory(null);
    expect(cubit.state.query.categoryId, isNull);
    expect(queries.length, 5);
  });

  test(
    'empty results are successful responses with an explicit empty status',
    () async {
      final cubit = CatalogCubit<String>((_) async => _page([], total: 0));
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.status, CatalogStatus.empty);
      expect(cubit.state.failure, isNull);
      await cubit.nextPage();
      expect(cubit.state.query.page, 1);
    },
  );

  test('completion after dispose does not emit or throw', () async {
    final pending = Completer<PageResult<String>>();
    final cubit = CatalogCubit<String>((_) => pending.future);
    final loading = cubit.load();
    await cubit.close();
    pending.complete(_page(['Late']));
    await loading;
    expect(cubit.state.status, CatalogStatus.loading);
  });

  test('permission and response errors map to safe user messages', () {
    expect(
      CatalogFailure.fromError(
        const ApiException('Admin only', statusCode: 403),
      ).kind,
      CatalogFailureKind.forbidden,
    );
    expect(
      CatalogFailure.fromError(const FormatException('private payload'))
          .message,
      isNot(contains('private payload')),
    );
    expect(
      CatalogFailure.fromError(const ApiException('expired', statusCode: 401))
          .kind,
      CatalogFailureKind.unauthorized,
    );
  });
}
