import 'dart:async';

import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/notifications/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notification_test_support.dart';

Finder _typeField() => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == 'Mã loại thông báo (tùy chọn)',
  ),
  matching: find.byType(TextFormField),
);
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Widget _app(TestNotificationsRepository repo, Widget home) =>
    RepositoryProvider<NotificationsRepository>.value(
      value: repo,
      child: MaterialApp(home: home),
    );
Future<void> _host(
  WidgetTester tester,
  TestNotificationsRepository repo, {
  String? userId = 'user-1',
  NotificationQuery query = const NotificationQuery(
    status: NotificationDeliveryStatus.SENT,
  ),
  VoidCallback? onOpenLogin,
}) async {
  await tester.pumpWidget(
    _app(
      repo,
      NotificationsPage(
        userId: userId,
        initialQuery: query,
        onOpenLogin: onOpenLogin,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'without authenticated identity no request is made; login callback is available',
    (tester) async {
      final repo = TestNotificationsRepository();
      var opened = false;
      await _host(tester, repo, userId: null, onOpenLogin: () => opened = true);
      expect(repo.queries, isEmpty);
      await _tap(tester, find.text('Đăng nhập'));
      expect(opened, isTrue);
    },
  );
  testWidgets('signed-in user sees received notifications with unread state', (
    tester,
  ) async {
    final repo = TestNotificationsRepository();
    await _host(tester, repo);
    expect(repo.queries, hasLength(1));
    expect(repo.queries.single.status, NotificationDeliveryStatus.SENT);
    expect(find.text('Thông báo đã nhận'), findsOneWidget);
    expect(find.text('Thực phẩm sắp hết hạn'), findsOneWidget);
    expect(find.text('Đã gửi'), findsNWidgets(2));
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.text('Gửi thử'), findsNothing);
  });
  testWidgets(
    'delivery/custom type filters apply explicitly and preserve exact type case',
    (tester) async {
      final repo = TestNotificationsRepository();
      await _host(tester, repo);
      await _tap(
        tester,
        find.byType(DropdownButton<NotificationDeliveryStatus>),
      );
      await _tap(tester, find.text('Gửi thất bại').last);
      await tester.enterText(_typeField(), ' customTypeV2 ');
      await tester.pumpAndSettle();
      expect(repo.queries, hasLength(1));
      await _tap(tester, find.text('Lọc thông báo'));
      expect(repo.queries.last.toQuery(), {
        'page': 1,
        'pageSize': 20,
        'status': 'FAILED',
        'notificationType': 'customTypeV2',
      });
      expect(find.textContaining('Đang xem: Gửi thất bại'), findsOneWidget);
    },
  );
  testWidgets(
    'clearing initially populated filters clears controls and resets request parameters',
    (tester) async {
      final repo = TestNotificationsRepository();
      await _host(
        tester,
        repo,
        query: const NotificationQuery(
          status: NotificationDeliveryStatus.PENDING,
          notificationType: 'FRIDGE_EXPIRY_DIGEST',
        ),
      );
      await _tap(tester, find.text('Bỏ bộ lọc'));
      expect(repo.queries.last.toQuery(), {
        'page': 1,
        'pageSize': 20,
        'status': 'SENT',
      });
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: _typeField(),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButton<NotificationDeliveryStatus>>(
              find.byType(DropdownButton<NotificationDeliveryStatus>),
            )
            .value,
        NotificationDeliveryStatus.SENT,
      );
    },
  );
  testWidgets(
    'quick type selection stays draft; refresh uses applied query until Filter is pressed',
    (tester) async {
      final repo = TestNotificationsRepository();
      await _host(tester, repo);
      await _tap(tester, find.widgetWithText(ActionChip, 'Phân công mua sắm'));
      expect(repo.queries, hasLength(1));
      expect(find.textContaining('Bộ lọc đã thay đổi'), findsOneWidget);
      await _tap(tester, find.byTooltip('Tải lại thông báo'));
      expect(repo.queries.last.typeFilter, isNull);
      await _tap(tester, find.text('Lọc thông báo'));
      expect(repo.queries.last.typeFilter, 'SHOPPING_LIST_ASSIGNED');
    },
  );
  testWidgets(
    'pagination preserves filters and applying a new filter returns to page one',
    (tester) async {
      final repo = TestNotificationsRepository()..total = 21;
      await _host(
        tester,
        repo,
        query: const NotificationQuery(
          status: NotificationDeliveryStatus.SENT,
          notificationType: 'TYPE',
        ),
      );
      await _tap(tester, find.byTooltip('Trang sau'));
      expect(repo.queries.last.page, 2);
      expect(repo.queries.last.typeFilter, 'TYPE');
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Trang sau',
              ),
            )
            .onPressed,
        isNull,
      );
      await _tap(tester, find.byTooltip('Trang trước'));
      expect(repo.queries.last.status, NotificationDeliveryStatus.SENT);
      await _tap(tester, find.byTooltip('Trang sau'));
      await tester.enterText(_typeField(), 'NEW_TYPE');
      await _tap(tester, find.text('Lọc thông báo'));
      expect(repo.queries.last.page, 1);
      expect(repo.queries.last.typeFilter, 'NEW_TYPE');
    },
  );
  testWidgets(
    'opening a received notification marks it read before showing full content',
    (tester) async {
      const body =
          '<script>alert(1)</script><img src="https://invalid.example/a">\nNội dung đầy đủ.';
      final repo = TestNotificationsRepository()
        ..records = [
          NotificationRecord.fromJson(
            notificationJson(groupId: 'previous-group', body: body),
          ),
        ];
      await _host(tester, repo);
      await _tap(tester, find.text('Thực phẩm sắp hết hạn'));
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        body,
      );
      expect(find.byType(Image), findsNothing);
      expect(find.text('Trạng thái gửi: Đã gửi'), findsOneWidget);
      expect(
        find.textContaining('Thông tin từ lần tải danh sách gần nhất'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Đóng'));
      expect(repo.queries, hasLength(2));
      expect(repo.records.single.status, NotificationDeliveryStatus.SENT);
      expect(repo.records.single.isRead, isTrue);
      expect(repo.unreadCount, 0);
    },
  );
  testWidgets('empty successful list is explicit and cannot page forward', (
    tester,
  ) async {
    final repo = TestNotificationsRepository()
      ..records = []
      ..total = 0;
    await _host(tester, repo);
    expect(find.text('Chưa có thông báo phù hợp.'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == 'Trang sau',
            ),
          )
          .onPressed,
      isNull,
    );
  });
  testWidgets(
    '403 is not empty success; explicit retry recovers and failed refresh retains labelled data',
    (tester) async {
      final repo = TestNotificationsRepository()
        ..failure = const ApiException('secret-id', statusCode: 403);
      await _host(tester, repo);
      expect(find.textContaining('không có quyền xem'), findsOneWidget);
      expect(find.textContaining('secret-id'), findsNothing);
      expect(find.text('Chưa có thông báo phù hợp.'), findsNothing);
      repo.failure = null;
      await _tap(tester, find.text('Tải lại thông báo'));
      expect(find.text('Thực phẩm sắp hết hạn'), findsOneWidget);
      repo.failure = const ApiException('offline');
      await _tap(tester, find.byTooltip('Tải lại thông báo'));
      expect(find.textContaining('dữ liệu cũ'), findsOneWidget);
      await _tap(tester, find.text('Thực phẩm sắp hết hạn'));
      await _tap(tester, find.text('Đóng'));
      expect(repo.queries, hasLength(3));
    },
  );
  testWidgets(
    'unknown types and absent sentAt remain visible without invented sent dates',
    (tester) async {
      final repo = TestNotificationsRepository()
        ..records = [
          NotificationRecord.fromJson(
            notificationJson(
              type: 'newTypeV2',
              title: '',
              body: '',
              sentAt: null,
            ),
          ),
        ];
      await _host(tester, repo);
      expect(find.text('Loại khác: newTypeV2'), findsOneWidget);
      await _tap(tester, find.widgetWithText(ListTile, 'Không có nội dung.'));
      expect(find.text('Chưa có thời điểm gửi.'), findsOneWidget);
      expect(find.text('Trạng thái gửi: Đã gửi'), findsOneWidget);
    },
  );
  testWidgets(
    'account change resets draft and ignores response belonging to the old session',
    (tester) async {
      final pending = Completer<PageResult<NotificationRecord>>();
      final repo = TestNotificationsRepository();
      var reads = 0;
      final userB = NotificationRecord.fromJson(
        notificationJson(title: 'Của tài khoản B'),
      );
      repo.read = (q) => reads++ == 0
          ? pending.future
          : Future.value(
              PageResult(items: [userB], page: 1, pageSize: 20, total: 1),
            );
      String? userId = 'user-a';
      late StateSetter update;
      await tester.pumpWidget(
        _app(
          repo,
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return NotificationsPage(userId: userId);
            },
          ),
        ),
      );
      await tester.pump();
      await tester.enterText(_typeField(), 'OLD_TYPE');
      update(() => userId = 'user-b');
      await tester.pumpAndSettle();
      pending.complete(
        PageResult(
          items: [
            NotificationRecord.fromJson(
              notificationJson(title: 'Của tài khoản A'),
            ),
          ],
          page: 1,
          pageSize: 20,
          total: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Của tài khoản B'), findsOneWidget);
      expect(find.text('Của tài khoản A'), findsNothing);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: _typeField(),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        isEmpty,
      );
      update(() => userId = null);
      await tester.pumpAndSettle();
      expect(find.text('Của tài khoản B'), findsNothing);
      expect(repo.queries, hasLength(2));
      expect(find.text('Đăng nhập để xem thông báo của bạn.'), findsOneWidget);
    },
  );
  testWidgets(
    'invalid response error remains visible until a successful retry',
    (tester) async {
      final repo = TestNotificationsRepository()
        ..failure = const FormatException('bad notification');
      await _host(tester, repo);
      expect(
        find.text('Dữ liệu thông báo không hợp lệ. Vui lòng tải lại.'),
        findsOneWidget,
      );
      repo.failure = null;
      await _tap(tester, find.text('Tải lại thông báo'));
      expect(find.text('Thực phẩm sắp hết hạn'), findsOneWidget);
    },
  );
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets(
      'full content at $size scrolls with long title/body and keyboard',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
        });
        final title = 'Thông báo dài ' * 10;
        final body = 'Nội dung nhiều dòng cần cuộn.\n' * 60;
        final repo = TestNotificationsRepository()
          ..records = [
            NotificationRecord.fromJson(
              notificationJson(
                title: title,
                body: body,
                status: 'FAILED',
                sentAt: null,
              ),
            ),
          ];
        await _host(tester, repo);
        await tester.enterText(_typeField(), 'NEW_TYPE');
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        await _tap(tester, find.text(title));
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          body,
        );
        await _tap(tester, find.text('Đóng'));
        final exception = tester.takeException();
        printOnFailure('Notification dialog exception: $exception');
        expect(exception, isNull);
        expect(repo.queries, hasLength(1));
      },
    );
  }
}
