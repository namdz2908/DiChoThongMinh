import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/advanced/advanced_repository.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import 'shopping_test_support.dart';

Widget _app(
  TestShoppingRepository repository,
  Widget page, {
  bool route = false,
}) => MultiRepositoryProvider(
  providers: [
    RepositoryProvider<ShoppingRepository>.value(value: repository),
    RepositoryProvider<CatalogRepository>(
      create: (_) => TestCatalogRepository(),
    ),
  ],
  child: MaterialApp(
    home: route
        ? Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push<Object?>(
                  context,
                  MaterialPageRoute(builder: (_) => page),
                ),
                child: const Text('Mở'),
              ),
            ),
          )
        : page,
  ),
);
Finder _field(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);
Future<void> _tap(WidgetTester tester, Finder finder) async {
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

Future<void> _open(
  WidgetTester tester,
  TestShoppingRepository repository,
  Widget page,
) async {
  await tester.pumpWidget(_app(repository, page, route: true));
  await _tap(tester, find.text('Mở'));
}

Future<void> _pickFood(WidgetTester tester) async {
  await _tap(tester, find.byIcon(Icons.restaurant));
  await _tap(tester, find.text('Cà rốt').last);
}

void main() {
  testWidgets(
    'changing a packaged item food clears its incompatible product link',
    (tester) async {
      final repository = TestShoppingRepository()
        ..data = shoppingListJson(
          items: [
            {
              ...shoppingItemJson(),
              'foodId': 'food-old',
              'food': {
                'id': 'food-old',
                'name': 'Thực phẩm cũ',
                'isActive': true,
              },
              'productId': 'product-1',
              'product': {'id': 'product-1', 'brand': 'Nhãn thử'},
            },
          ],
        );
      await _open(
        tester,
        repository,
        ShoppingItemFormPage(
          membership: shoppingMember,
          list: repository.list,
          item: repository.list.items.single,
        ),
      );
      await _pickFood(tester);
      expect(
        find.textContaining('bỏ liên kết sản phẩm đóng gói'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(repository.lastItemUpdate!.toJson(), {
        'foodId': 'food-1',
        'productId': null,
      });
    },
  );
  testWidgets('no group shows guidance without making requests', (
    tester,
  ) async {
    final repository = TestShoppingRepository();
    await tester.pumpWidget(
      _app(repository, const ShoppingPage(membership: null)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Bạn cần tham gia'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });
  testWidgets(
    'list status filter uses the API and has an explicit empty state',
    (tester) async {
      final repository = TestShoppingRepository();
      await tester.pumpWidget(
        _app(repository, ShoppingPage(membership: shoppingMember)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Đi chợ cuối tuần'), findsOneWidget);
      await _tap(tester, find.text('Tất cả trạng thái'));
      await _tap(tester, find.text('Đã lưu trữ').last);
      expect(repository.queries.last.status, ShoppingListStatus.ARCHIVED);
      expect(find.text('Chưa có danh sách phù hợp.'), findsOneWidget);
    },
  );
  testWidgets('member cannot access the create-list action', (tester) async {
    final repository = TestShoppingRepository();
    await tester.pumpWidget(
      _app(repository, ShoppingPage(membership: shoppingMember)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Mua sắm cùng gia đình'), findsOneWidget);
    expect(repository.calls, ['lists']);
  });
  testWidgets('member cannot open the create-list form directly', (
    tester,
  ) async {
    final repository = TestShoppingRepository();
    await tester.pumpWidget(
      _app(repository, ShoppingListFormPage(membership: shoppingMember)),
    );
    expect(
      find.text('Chỉ trưởng nhóm được tạo danh sách mua sắm.'),
      findsOneWidget,
    );
    expect(find.text('Lưu danh sách'), findsNothing);
    expect(repository.calls, isEmpty);
  });
  testWidgets('leader can access the create-list action', (tester) async {
    final repository = TestShoppingRepository();
    await tester.pumpWidget(
      _app(repository, ShoppingPage(membership: shoppingLeader)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await _tap(tester, find.text('Tạo danh sách'));
    expect(find.text('Tên danh sách'), findsOneWidget);
    expect(find.text('Lưu danh sách'), findsOneWidget);
    expect(repository.calls, ['lists']);
  });
  testWidgets('budget optimizer entry opens with the selected list', (
    tester,
  ) async {
    final repository = TestShoppingRepository();
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ShoppingRepository>.value(value: repository),
          RepositoryProvider<AdvancedRepository>.value(
            value: AdvancedRepository(
              ApiClient(tokenStorage: const TokenStorage()),
            ),
          ),
          RepositoryProvider<CatalogRepository>(
            create: (_) => TestCatalogRepository(),
          ),
        ],
        child: MaterialApp(home: ShoppingPage(membership: shoppingMember)),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Tối ưu theo ngân sách'));
    expect(find.text('Tính năng thông minh'), findsOneWidget);
    expect(find.text('Danh sách mua sắm'), findsOneWidget);
    expect(find.text('Ngân sách bạn có (VND)'), findsOneWidget);
    expect(find.text('100000.25'), findsOneWidget);
    expect(find.text('Chế độ ăn'), findsNothing);
  });
  testWidgets('metadata edit clears budget/note and preserves items', (
    tester,
  ) async {
    final repository = TestShoppingRepository();
    repository.data['note'] = 'Ghi chú';
    await _open(
      tester,
      repository,
      ShoppingListFormPage(membership: shoppingMember, list: repository.list),
    );
    await tester.enterText(_field('Ngân sách'), '');
    await tester.enterText(_field('Ghi chú danh sách'), '');
    await _tap(tester, find.text('Lưu danh sách'));
    expect(repository.lastUpdate!.toJson(), {
      'note': null,
      'budgetAmount': null,
    });
    expect(repository.list.items, hasLength(1));
  });
  testWidgets(
    'leader can change an existing list assignment from its edit form',
    (tester) async {
      final repository = TestShoppingRepository()
        ..data['assignedToUserId'] = 'user-2';
      await _open(
        tester,
        repository,
        ShoppingListFormPage(membership: shoppingLeader, list: repository.list),
      );
      await _tap(tester, find.text('Minh').last);
      await _tap(tester, find.text('Tính').last);
      await _tap(tester, find.text('Lưu danh sách'));

      expect(repository.calls, ['assign']);
      expect(repository.lastAssignee, 'user-1');
      expect(repository.list.assignedToUserId, 'user-1');
    },
  );
  testWidgets(
    'Catalog supplies food/default unit and errors preserve the item form',
    (tester) async {
      final repository = TestShoppingRepository()
        ..writeError = const ApiException('offline');
      await _open(
        tester,
        repository,
        ShoppingItemFormPage(membership: shoppingMember, list: repository.list),
      );
      await _pickFood(tester);
      expect(
        tester.widget<TextFormField>(_field('Đơn vị đo')).controller!.text,
        'Kilôgam',
      );
      await tester.enterText(_field('Số lượng dự kiến'), '1.125');
      await tester.enterText(_field('Đơn giá dự kiến'), '25000.50');
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(repository.lastAdd!.foodId, 'food-1');
      expect(repository.lastAdd!.unitId, 'unit-1');
      expect(repository.lastAdd!.quantityPlanned, '1.125');
      expect(
        tester
            .widget<TextFormField>(_field('Đơn giá dự kiến'))
            .controller!
            .text,
        '25000.50',
      );
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
    },
  );
  testWidgets('invalid quantity and money are rejected before mutation', (
    tester,
  ) async {
    final repository = TestShoppingRepository();
    await _open(
      tester,
      repository,
      ShoppingItemFormPage(membership: shoppingMember, list: repository.list),
    );
    await _pickFood(tester);
    await tester.enterText(_field('Số lượng dự kiến'), '0');
    await tester.enterText(_field('Đơn giá dự kiến'), '-1');
    await _tap(tester, find.text('Lưu mặt hàng'));
    expect(repository.calls.where((call) => call == 'addItem'), isEmpty);
    expect(find.text('Số lượng phải lớn hơn 0.'), findsOneWidget);
  });
  testWidgets(
    'purchased status requires a positive actual quantity and accepts more than planned',
    (tester) async {
      final repository = TestShoppingRepository();
      await _open(
        tester,
        repository,
        ShoppingItemFormPage(
          membership: shoppingMember,
          list: repository.list,
          item: repository.list.items.single,
        ),
      );
      await _tap(tester, find.text('Chờ mua'));
      await _tap(tester, find.text('Đã mua').last);
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(find.text('Vui lòng nhập số lượng.'), findsOneWidget);
      expect(repository.calls.where((call) => call == 'updateItem'), isEmpty);
      await tester.enterText(_field('Số lượng đã mua'), '2');
      await tester.enterText(_field('Đơn giá thực tế'), '21000.25');
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(repository.lastItemUpdate!.toJson(), {
        'status': 'PURCHASED',
        'quantityPurchased': '2',
        'actualUnitPrice': '21000.25',
      });
    },
  );
  testWidgets(
    'resetting purchased status is confirmed and clears actual values on the server',
    (tester) async {
      final repository = TestShoppingRepository()
        ..data = shoppingListJson(
          items: [shoppingItemJson(status: 'PURCHASED')],
        );
      await _open(
        tester,
        repository,
        ShoppingItemFormPage(
          membership: shoppingMember,
          list: repository.list,
          item: repository.list.items.single,
        ),
      );
      await _tap(tester, find.text('Đã mua'));
      await _tap(tester, find.text('Đã hủy').last);
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(repository.calls.where((call) => call == 'updateItem'), isEmpty);
      await _tap(tester, find.text('Xác nhận đổi'));
      expect(repository.lastItemUpdate!.toJson(), {'status': 'CANCELLED'});
      expect(repository.list.items.single.quantityPurchased, isNull);
    },
  );
  testWidgets(
    'pending items block completion, while members can edit/delete open lists',
    (tester) async {
      final repository = TestShoppingRepository();
      await _open(
        tester,
        repository,
        ShoppingDetailPage(id: 'list-1', membership: shoppingMember),
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Hoàn tất mua sắm'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Phân công người mua'), findsNothing);
      expect(find.text('Xóa danh sách'), findsOneWidget);
    },
  );
  testWidgets('completion uses server status then locks mutation controls', (
    tester,
  ) async {
    final repository = TestShoppingRepository()
      ..data = shoppingListJson(items: [shoppingItemJson(status: 'PURCHASED')]);
    await _open(
      tester,
      repository,
      ShoppingDetailPage(id: 'list-1', membership: shoppingMember),
    );
    await _tap(tester, find.text('Hoàn tất mua sắm'));
    await _tap(tester, find.text('Xác nhận hoàn tất'));
    expect(
      repository.calls.where((call) => call == 'transition:COMPLETED').length,
      1,
    );
    expect(find.text('Sửa danh sách'), findsNothing);
    expect(find.text('Thêm mặt hàng'), findsNothing);
    expect(find.text('Lưu trữ'), findsOneWidget);
  });
  testWidgets(
    'leader assigns and clears the buyer using shared member options',
    (tester) async {
      final repository = TestShoppingRepository();
      await _open(
        tester,
        repository,
        ShoppingDetailPage(id: 'list-1', membership: shoppingLeader),
      );
      await _tap(tester, find.text('Phân công người mua'));
      await _tap(tester, find.text('Chưa phân công').last);
      await _tap(tester, find.text('Minh').last);
      await _tap(tester, find.text('Lưu phân công'));
      expect(repository.lastAssignee, 'user-2');
      expect(find.text('Người mua: Minh'), findsOneWidget);
      await _tap(tester, find.text('Phân công người mua'));
      await _tap(tester, find.text('Minh').last);
      await _tap(tester, find.text('Chưa phân công').last);
      await _tap(tester, find.text('Lưu phân công'));
      expect(repository.lastAssignee, isNull);
      expect(repository.calls.where((call) => call == 'assign').length, 2);
    },
  );
  testWidgets(
    'archive supports cancellation and terminal state without reopening',
    (tester) async {
      final repository = TestShoppingRepository();
      await _open(
        tester,
        repository,
        ShoppingDetailPage(id: 'list-1', membership: shoppingMember),
      );
      await _tap(tester, find.text('Lưu trữ'));
      await _tap(tester, find.text('Hủy'));
      expect(
        repository.calls.where((call) => call.startsWith('transition:')),
        isEmpty,
      );
      await _tap(tester, find.text('Lưu trữ'));
      await _tap(tester, find.text('Xác nhận lưu trữ'));
      expect(repository.list.status, ShoppingListStatus.ARCHIVED);
      expect(find.text('Sửa danh sách'), findsNothing);
      expect(find.text('Lưu trữ'), findsNothing);
    },
  );
  testWidgets(
    'list deletion is confirmed and returns to the refreshed list page',
    (tester) async {
      final repository = TestShoppingRepository();
      await tester.pumpWidget(
        _app(repository, ShoppingPage(membership: shoppingMember)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Đi chợ cuối tuần'));
      await _tap(tester, find.text('Xóa danh sách'));
      expect(repository.deleted, isFalse);
      await _tap(tester, find.text('Xác nhận xóa'));
      expect(repository.deleted, isTrue);
      expect(find.text('Chưa có danh sách phù hợp.'), findsOneWidget);
    },
  );
  testWidgets(
    'a conflicting item edit refreshes stale detail when the form is closed',
    (tester) async {
      final repository = TestShoppingRepository()
        ..writeError = const ApiException('conflict', statusCode: 409);
      await _open(
        tester,
        repository,
        ShoppingDetailPage(id: 'list-1', membership: shoppingMember),
      );
      await _tap(tester, find.text('Sửa mặt hàng'));
      await tester.enterText(_field('Số lượng dự kiến'), '2');
      await _tap(tester, find.text('Lưu mặt hàng'));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Lưu mặt hàng'),
            )
            .onPressed,
        isNull,
      );
      repository.data['status'] = 'ARCHIVED';
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(repository.calls.where((call) => call == 'detail').length, 2);
      expect(find.text('Thêm mặt hàng'), findsNothing);
    },
  );
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets(
      'assignee dialog fits $size with keyboard and network failure',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final repository = TestShoppingRepository()
          ..writeError = const ApiException('offline');
        await _open(
          tester,
          repository,
          ShoppingDetailPage(id: 'list-1', membership: shoppingLeader),
        );
        await _tap(tester, find.text('Phân công người mua'));
        await _tap(tester, find.text('Chưa phân công').last);
        await _tap(tester, find.text('Minh').last);
        await _tap(tester, find.text('Lưu phân công'));
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        final exception = tester.takeException();
        if (exception != null) {
          printOnFailure('Shopping layout error: $exception');
        }
        expect(exception, isNull);
        expect(find.text('Đóng').hitTestable(), findsOneWidget);
        expect(find.text('Lưu phân công').hitTestable(), findsOneWidget);
      },
    );
  }
}
