import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_test_support.dart';

void main() {
  testWidgets('food thumbnail renders its signed image URL', (tester) async {
    const imageUrl = 'https://example.test/food.jpg';
    final repository = TestCatalogRepository()
      ..foodImageUrls['food-1'] = imageUrl;
    final food = CatalogFood.fromJson({
      ...foodJson(),
      'images': [
        {'id': 'image-1'},
      ],
    });
    await tester.pumpWidget(
      RepositoryProvider<CatalogRepository>.value(
        value: repository,
        child: MaterialApp(
          home: Scaffold(body: CatalogFoodThumbnail(food: food)),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is NetworkImage &&
            (widget.image as NetworkImage).url == imageUrl,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('unit input accepts a typed label or catalog selection', (
    tester,
  ) async {
    final repository = TestCatalogRepository();
    UnitMeasure? selected;
    await tester.pumpWidget(
      RepositoryProvider<CatalogRepository>.value(
        value: repository,
        child: MaterialApp(
          home: Scaffold(
            body: UnitInputField(
              value: null,
              onChanged: (unit) => selected = unit,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'nắm');
    expect(selected?.customUnit, 'nắm');
    await tester.tap(find.byTooltip('Chọn từ danh sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kilôgam'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'unit-1');
    expect(selected?.customUnit, isNull);
  });

  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets('picker fits $size with keyboard and error state', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final repository = TestCatalogRepository()
        ..failure = const ApiException('offline');
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: repository,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showCatalogFoodPicker(context),
                  child: const Text('Mở bộ chọn'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở bộ chọn'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  }

  testWidgets(
    'page reads API data, filters by category and supports empty search',
    (tester) async {
      final repository = TestCatalogRepository();
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: repository,
          child: const MaterialApp(home: CatalogPage(groupId: 'group-1')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cà rốt'), findsOneWidget);
      expect(repository.foodQueries.last.groupId, 'group-1');
      expect(find.byIcon(Icons.add), findsNothing);

      await tester.tap(find.text('Lọc theo danh mục'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rau củ').last);
      await tester.pumpAndSettle();
      expect(repository.foodQueries.last.categoryId, 'category-1');
      await tester.enterText(find.byType(TextField).first, 'không có');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy thực phẩm phù hợp.'), findsOneWidget);
      expect(repository.foodQueries.last.search, 'không có');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('forbidden is visible and retry loads real data', (tester) async {
    final repository = TestCatalogRepository()
      ..failure = const ApiException('Forbidden', statusCode: 403);
    await tester.pumpWidget(
      RepositoryProvider<CatalogRepository>.value(
        value: repository,
        child: const MaterialApp(home: CatalogPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bạn không có quyền xem danh mục này.'), findsOneWidget);
    expect(find.text('Cà rốt'), findsNothing);
    repository.failure = null;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Cà rốt'), findsOneWidget);
    expect(find.text('Thử lại'), findsNothing);
  });

  testWidgets(
    'food picker returns typed selection and cancellation returns null',
    (tester) async {
      final repository = TestCatalogRepository();
      CatalogFood? selected;
      var completed = false;
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: repository,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    selected = await showCatalogFoodPicker(
                      context,
                      groupId: 'group-1',
                    );
                    completed = true;
                  },
                  child: const Text('Chọn'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Chọn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cà rốt'));
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(selected?.defaultUnitId, 'unit-1');
      expect(repository.foodQueries.last.groupId, 'group-1');
      await tester.tap(find.text('Chọn'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'scope change reloads catalog instead of retaining previous family data',
    (tester) async {
      final repository = TestCatalogRepository();
      Widget app(String groupId) => RepositoryProvider<CatalogRepository>.value(
        value: repository,
        child: MaterialApp(home: CatalogPage(groupId: groupId)),
      );
      await tester.pumpWidget(app('group-1'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app('group-2'));
      await tester.pumpAndSettle();
      expect(repository.foodQueries.map((q) => q.groupId), [
        'group-1',
        'group-2',
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
