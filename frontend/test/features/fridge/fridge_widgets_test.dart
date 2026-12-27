import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/core/token_storage.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';
import 'package:di_cho_thong_minh/features/fridge/widgets/fridge_amount_dialog.dart';
import 'package:di_cho_thong_minh/features/groups/group_cubit.dart';
import 'package:di_cho_thong_minh/features/groups/group_models.dart';
import 'package:di_cho_thong_minh/features/groups/group_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/catalog_test_support.dart';
import 'fridge_test_support.dart';

Widget _app(
  TestFridgeRepository repository,
  Widget page, {
  bool route = false,
}) => MultiRepositoryProvider(
  providers: [
    RepositoryProvider<FridgeRepository>.value(value: repository),
    RepositoryProvider<CatalogRepository>(
      create: (_) => TestCatalogRepository(),
    ),
  ],
  child: Builder(
    builder: (context) {
      final groupRepository = GroupRepository(
        ApiClient(tokenStorage: const TokenStorage()),
      );
      final groupCubit =
          GroupCubit(groupRepository, currentUserId: testMembership.userId)
            ..emit(
              const MembershipState(
                status: MembershipStatus.success,
                groupId: 'group-1',
                groupName: 'Gia đình kiểm thử',
                currentUserRole: GroupRole.member,
                groups: [
                  FamilyGroupSummary(
                    id: 'group-1',
                    name: 'Gia đình kiểm thử',
                    role: GroupRole.member,
                  ),
                  FamilyGroupSummary(
                    id: 'group-2',
                    name: 'Nhóm phòng trọ',
                    role: GroupRole.leader,
                  ),
                ],
              ),
            );
      return RepositoryProvider<GroupRepository>.value(
        value: groupRepository,
        child: BlocProvider<GroupCubit>.value(
          value: groupCubit,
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
        ),
      );
    },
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
  TestFridgeRepository repository,
  Widget page,
) async {
  await tester.pumpWidget(_app(repository, page, route: true));
  await _tap(tester, find.text('Mở'));
}

Future<void> _selectFood(WidgetTester tester) async {
  await _tap(tester, find.text('Chọn thực phẩm'));
  await _tap(tester, find.text('Cà rốt'));
}

void main() {
  testWidgets(
    'returning from a conflicting edit refreshes stale detail before another action',
    (tester) async {
      final repository = TestFridgeRepository()
        ..writeFailure = const ApiException('conflict', statusCode: 409);
      await _open(
        tester,
        repository,
        const FridgeDetailPage(id: 'lot-1', membership: testMembership),
      );
      await _tap(tester, find.text('Sửa'));
      await tester.enterText(_field('Số lượng'), '2');
      await _tap(tester, find.text('Lưu'));
      expect(find.textContaining('Tồn kho vừa thay đổi'), findsOneWidget);
      repository.item = FridgeItem.fromJson(fridgeItemJson(quantity: '0.5'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(repository.calls.where((call) => call == 'detail').length, 2);
      expect(find.text('0.5 Kilôgam (kg)'), findsOneWidget);
    },
  );

  testWidgets('no membership shows guidance and makes no API calls', (
    tester,
  ) async {
    final repository = TestFridgeRepository();
    await tester.pumpWidget(
      _app(repository, const FridgePage(membership: null)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Bạn cần tham gia'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });
  testWidgets('list search and expiry filters query the repository', (
    tester,
  ) async {
    final repository = TestFridgeRepository();
    await tester.pumpWidget(
      _app(repository, const FridgePage(membership: testMembership)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Cà rốt · 1.25'), findsOneWidget);
    await _tap(tester, find.text('Bộ lọc và sắp xếp'));
    await tester.enterText(_field('Vị trí bảo quản'), 'Ngăn đá');
    await _tap(tester, find.text('Áp dụng'));
    expect(repository.queries.last.storageLocation, 'Ngăn đá');
    await tester.enterText(find.byType(TextField).first, 'không có');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(repository.queries.last.search, 'không có');
    expect(find.text('Chưa có dữ liệu phù hợp.'), findsOneWidget);
  });
  testWidgets(
    'create reuses Catalog and keeps entered values after network failure',
    (tester) async {
      final repository = TestFridgeRepository()
        ..writeFailure = const ApiException('timeout');
      await _open(
        tester,
        repository,
        const FridgeItemFormPage(membership: testMembership),
      );
      await _selectFood(tester);
      expect(
        tester.widget<TextFormField>(_field('Đơn vị đo')).controller!.text,
        'Kilôgam',
      );
      await tester.enterText(_field('Số lượng'), '1.125');
      await tester.enterText(_field('Hạn dùng (YYYY-MM-DD)'), '2026-12-25');
      await _tap(tester, find.text('Lưu'));
      expect(repository.lastCreate!.foodId, 'food-1');
      expect(repository.lastCreate!.unitId, 'unit-1');
      expect(repository.lastCreate!.quantity, '1.125');
      expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(_field('Số lượng')).controller!.text,
        '1.125',
      );
    },
  );
  testWidgets('edit clearing expiry sends only explicit null', (tester) async {
    final repository = TestFridgeRepository();
    await _open(
      tester,
      repository,
      FridgeItemFormPage(membership: testMembership, item: repository.item),
    );
    await tester.enterText(_field('Hạn dùng (YYYY-MM-DD)'), '');
    await _tap(tester, find.text('Lưu'));
    expect(repository.lastUpdate!.toJson(), {'expiryDate': null});
    expect(find.text('Mở'), findsOneWidget);
  });
  testWidgets('form validation rejects invalid decimal before API mutation', (
    tester,
  ) async {
    final repository = TestFridgeRepository();
    await _open(
      tester,
      repository,
      const FridgeItemFormPage(membership: testMembership),
    );
    await _selectFood(tester);
    await tester.enterText(_field('Số lượng'), '0.0001');
    await _tap(tester, find.text('Lưu'));
    expect(repository.calls.where((c) => c == 'create'), isEmpty);
    expect(find.textContaining('tối đa 9 chữ số'), findsOneWidget);
  });
  testWidgets(
    'consume prevents excess quantity and reloads server detail after success',
    (tester) async {
      final repository = TestFridgeRepository();
      await _open(
        tester,
        repository,
        const FridgeDetailPage(id: 'lot-1', membership: testMembership),
      );
      await _tap(tester, find.text('Tiêu thụ'));
      await tester.enterText(_field('Số lượng (kg)'), '2');
      await _tap(tester, find.text('Xác nhận dùng'));
      expect(find.textContaining('vượt quá tồn kho'), findsOneWidget);
      expect(repository.calls.where((c) => c == 'consume'), isEmpty);
      await tester.enterText(_field('Số lượng (kg)'), '0.25');
      await _tap(tester, find.text('Xác nhận dùng'));
      expect(repository.calls.where((c) => c == 'consume').length, 1);
      expect(repository.calls.where((c) => c == 'detail').length, 2);
      expect(find.text('1 Kilôgam (kg)'), findsOneWidget);
    },
  );
  testWidgets('discard all requires confirmation and omits quantity', (
    tester,
  ) async {
    final repository = TestFridgeRepository();
    await _open(
      tester,
      repository,
      const FridgeDetailPage(id: 'lot-1', membership: testMembership),
    );
    await _tap(tester, find.text('Bỏ thực phẩm'));
    expect(repository.calls.where((c) => c == 'discard'), isEmpty);
    await _tap(tester, find.text('Bỏ toàn bộ lô'));
    await _tap(tester, find.text('Xác nhận bỏ'));
    expect(repository.calls.where((c) => c == 'discard').length, 1);
    expect(repository.lastQuantity, isNull);
  });
  testWidgets(
    'conflict keeps quantity and blocks resubmit until reloading stock',
    (tester) async {
      final repository = TestFridgeRepository()
        ..writeFailure = const ApiException('conflict', statusCode: 409);
      await _open(
        tester,
        repository,
        const FridgeDetailPage(id: 'lot-1', membership: testMembership),
      );
      await _tap(tester, find.text('Tiêu thụ'));
      await tester.enterText(_field('Số lượng (kg)'), '0.25');
      await _tap(tester, find.text('Xác nhận dùng'));
      expect(
        tester.widget<TextFormField>(_field('Số lượng (kg)')).controller!.text,
        '0.25',
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Xác nhận dùng'),
            )
            .onPressed,
        isNull,
      );
      await _tap(tester, find.text('Đóng'));
      expect(repository.calls.where((c) => c == 'detail').length, 2);
    },
  );
  testWidgets(
    'other member cannot see delete, while creator can cancel without writing',
    (tester) async {
      final repository = TestFridgeRepository();
      await tester.pumpWidget(
        _app(
          repository,
          const FridgeDetailPage(
            id: 'lot-1',
            membership: FridgeMembership(
              groupId: 'group-1',
              userId: 'other',
              isLeader: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Xóa lô'), findsNothing);
      await tester.pumpWidget(
        _app(
          repository,
          const FridgeDetailPage(
            key: ValueKey('creator'),
            id: 'lot-1',
            membership: testMembership,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Xóa lô'));
      await _tap(tester, find.text('Hủy'));
      expect(repository.calls.where((c) => c == 'remove'), isEmpty);
    },
  );
  testWidgets(
    'bulk stores drafts without writing until the whole import is submitted',
    (tester) async {
      final repository = TestFridgeRepository();
      await _open(
        tester,
        repository,
        const FridgeBulkPage(membership: testMembership),
      );
      await _tap(tester, find.text('Thêm lô'));
      await _selectFood(tester);
      await tester.enterText(_field('Số lượng'), '1');
      await _tap(tester, find.text('Thêm vào phiếu'));
      expect(repository.calls, isEmpty);
      await _tap(tester, find.text('Nhập 1 lô'));
      expect(repository.lastBulk!.single.quantity, '1');
      expect(repository.calls, ['bulk']);
    },
  );
  testWidgets(
    'history shows missing units clearly and allows event filtering',
    (tester) async {
      final repository = TestFridgeRepository();
      await tester.pumpWidget(
        _app(repository, const FridgeHistoryPage(membership: testMembership)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('-0.25 kg'), findsOneWidget);
      await _tap(tester, find.text('Tất cả sự kiện'));
      await _tap(tester, find.text('Đã bỏ').last);
      expect(
        repository.historyQueries.last.eventType,
        InventoryEventType.DISCARDED,
      );
    },
  );
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets('amount dialog fits $size with keyboard and API failure', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final repository = TestFridgeRepository()
        ..writeFailure = const ApiException('offline');
      await tester.pumpWidget(
        _app(
          repository,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFridgeAmountDialog(
                  context,
                  action: FridgeAmountAction.consume,
                  item: repository.item,
                ),
                child: const Text('Dùng'),
              ),
            ),
          ),
        ),
      );
      await _tap(tester, find.text('Dùng'));
      await tester.enterText(_field('Số lượng (kg)'), '0.25');
      await _tap(tester, find.text('Xác nhận dùng'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final layoutError = tester.takeException();
      if (layoutError != null) {
        printOnFailure('Dialog layout error: $layoutError');
      }
      expect(layoutError, isNull);
      expect(find.text('Đóng').hitTestable(), findsOneWidget);
      expect(find.text('Xác nhận dùng').hitTestable(), findsOneWidget);
    });
  }
}
