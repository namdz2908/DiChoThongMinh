import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/recipes/recipes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recipe_test_support.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _host(
  WidgetTester tester,
  TestRecipesRepository repo, {
  ValueChanged<Recipe?>? selected,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    RepositoryProvider<RecipesRepository>.value(
      value: repo,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final recipe = await showRecipePicker(context);
                selected?.call(recipe);
              },
              child: const Text('Chọn món'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Chọn món'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  testWidgets('picker returns existing typed Recipe without any mutation', (
    tester,
  ) async {
    final repo = TestRecipesRepository();
    Recipe? selected;
    await _host(tester, repo, selected: (value) => selected = value);
    await _tap(tester, find.text('Canh rau'));
    expect(selected?.id, 'recipe-1');
    expect(selected?.ingredients.single.quantity, '1.250');
    expect(repo.creates, isEmpty);
    expect(repo.patches, isEmpty);
    expect(repo.removed, isEmpty);
  });
  testWidgets(
    'picker paginates, filters uppercase scope and searches using RecipesCubit',
    (tester) async {
      final repo = TestRecipesRepository();
      repo.listRead = (q) async => PageResult(
        items: q.search.isEmpty ? [repo.value] : [],
        page: q.page,
        pageSize: q.pageSize,
        total: q.search.isEmpty ? 41 : 0,
      );
      await _host(tester, repo);
      await _tap(tester, find.byTooltip('Trang sau'));
      expect(repo.queries.last.page, 2);
      await _tap(tester, find.byType(DropdownButton<RecipeScope>));
      await _tap(tester, find.text('Dùng chung').last);
      expect(repo.queries.last.scope, RecipeScope.COMMON);
      expect(repo.queries.last.page, 1);
      await tester.enterText(find.byType(TextField), 'Không có');
      await _tap(tester, find.byTooltip('Tìm kiếm'));
      expect(repo.queries.last.search, 'Không có');
      expect(find.text('Chưa có công thức phù hợp.'), findsOneWidget);
    },
  );
  testWidgets('closing loading picker ignores a late response without errors', (
    tester,
  ) async {
    final pending = Completer<PageResult<Recipe>>();
    final repo = TestRecipesRepository()..listRead = (_) => pending.future;
    await _host(tester, repo, settle: false);
    await _tap(tester, find.byTooltip('Đóng'));
    pending.completeError(const ApiException('late'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets('picker error/retry fits $size with keyboard', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });
      final repo = TestRecipesRepository()
        ..failure = const ApiException('offline');
      await _host(tester, repo);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      repo.failure = null;
      await _tap(tester, find.widgetWithText(TextButton, 'Tải lại'));
      await tester.scrollUntilVisible(
        find.text('Canh rau'),
        80,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final exception = tester.takeException();
      printOnFailure('Picker exception: $exception');
      expect(exception, isNull);
      await _tap(tester, find.text('Canh rau'));
      expect(find.text('Chọn món'), findsOneWidget);
    });
  }
}
