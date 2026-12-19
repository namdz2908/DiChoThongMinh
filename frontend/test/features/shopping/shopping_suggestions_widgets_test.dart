import 'package:di_cho_thong_minh/core/api_client.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../meal_plans/suggestions_test_support.dart';
import '../meal_plans/suggestions_widget_support.dart';
import 'shopping_test_support.dart';

void main() {
  testWidgets('no group does not read suggestions or write shopping data', (
    tester,
  ) async {
    final repo = TestShoppingSuggestionsRepository();
    final lists = TestShoppingRepository();
    await suggestionsHost(
      tester,
      const ShoppingSuggestionsPage(membership: null),
      shopping: repo,
      lists: lists,
    );
    expect(repo.queries, isEmpty);
    expect(lists.calls, isEmpty);
  });
  testWidgets(
    'shopping result distinguishes allocated stock and rounded missing amount',
    (tester) async {
      final repo = TestShoppingSuggestionsRepository();
      await suggestionsHost(
        tester,
        ShoppingSuggestionsPage(
          membership: shoppingMember,
          initialQuery: suggestionPeriod,
        ),
        shopping: repo,
      );
      expect(
        find.text('Khoảng ngày đã áp dụng: 2026-12-20 → 2026-12-26'),
        findsOneWidget,
      );
      expect(find.text('Từ tồn kho đã phân bổ: 3.000 kg'), findsOneWidget);
      expect(find.text('Cần mua thêm (làm tròn): 2.000 kg'), findsOneWidget);
      expect(find.textContaining('Tạo danh sách'), findsNothing);
      expect(find.textContaining('Áp dụng gợi ý'), findsNothing);
    },
  );
  testWidgets(
    'invalid calendar and reversed range cannot submit another request',
    (tester) async {
      final repo = TestShoppingSuggestionsRepository();
      await suggestionsHost(
        tester,
        ShoppingSuggestionsPage(
          membership: shoppingMember,
          initialQuery: suggestionPeriod,
        ),
        shopping: repo,
      );
      await tester.enterText(suggestionField('Từ ngày'), '2026-02-29');
      await suggestionTap(tester, find.text('Xem gợi ý mua sắm'));
      expect(repo.queries, hasLength(1));
      await tester.enterText(suggestionField('Từ ngày'), '2026-12-27');
      await suggestionTap(tester, find.text('Xem gợi ý mua sắm'));
      expect(
        find.text('Ngày kết thúc phải từ ngày bắt đầu trở đi.'),
        findsOneWidget,
      );
      expect(repo.queries, hasLength(1));
    },
  );
  testWidgets(
    'empty result still shows skipped-recipe warning and incomplete calculation',
    (tester) async {
      final repo = TestShoppingSuggestionsRepository()
        ..suggestions = []
        ..warnings = [
          'Recipe Canh rau has no base servings; its ingredients were not included',
        ];
      await suggestionsHost(
        tester,
        ShoppingSuggestionsPage(
          membership: shoppingMember,
          initialQuery: suggestionPeriod,
        ),
        shopping: repo,
      );
      expect(
        find.textContaining('“Canh rau” chưa có khẩu phần gốc'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Kết quả có thể chưa đầy đủ vì một phần nguyên liệu chưa được tính.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Không có gợi ý mua sắm'), findsOneWidget);
    },
  );
  testWidgets(
    'editing dates marks old applied period; refresh does not submit unsaved dates',
    (tester) async {
      final repo = TestShoppingSuggestionsRepository();
      await suggestionsHost(
        tester,
        ShoppingSuggestionsPage(
          membership: shoppingMember,
          initialQuery: suggestionPeriod,
        ),
        shopping: repo,
      );
      await tester.enterText(suggestionField('Đến ngày'), '2026-12-31');
      await tester.pumpAndSettle();
      expect(repo.queries, hasLength(1));
      expect(
        find.textContaining('kết quả bên dưới vẫn theo yêu cầu trước'),
        findsOneWidget,
      );
      await suggestionTap(tester, find.byTooltip('Tải lại gợi ý'));
      expect(repo.queries.last.to, '2026-12-26');
      await suggestionTap(tester, find.text('Xem gợi ý mua sắm'));
      expect(repo.queries.last.to, '2026-12-31');
      expect(
        find.text('Khoảng ngày đã áp dụng: 2026-12-20 → 2026-12-31'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'failed refresh keeps old results with error and explicit retry',
    (tester) async {
      final repo = TestShoppingSuggestionsRepository();
      await suggestionsHost(
        tester,
        ShoppingSuggestionsPage(
          membership: shoppingMember,
          initialQuery: suggestionPeriod,
        ),
        shopping: repo,
      );
      repo.failure = const ApiException('secret-id', statusCode: 403);
      await suggestionTap(tester, find.byTooltip('Tải lại gợi ý'));
      expect(find.textContaining('không có quyền xem gợi ý'), findsOneWidget);
      expect(find.textContaining('secret-id'), findsNothing);
      expect(find.textContaining('kết quả xem trước cũ'), findsOneWidget);
      repo.failure = null;
      await suggestionTap(tester, find.text('Tải lại gợi ý'));
      expect(find.textContaining('kết quả xem trước cũ'), findsNothing);
    },
  );
  testWidgets(
    'existing shopping page opens preview and never writes list or items',
    (tester) async {
      final lists = TestShoppingRepository();
      final repo = TestShoppingSuggestionsRepository();
      await suggestionsHost(
        tester,
        ShoppingPage(membership: shoppingMember),
        lists: lists,
        shopping: repo,
      );
      await suggestionTap(tester, find.text('Gợi ý mua sắm'));
      expect(find.text('Xem gợi ý mua sắm'), findsOneWidget);
      await suggestionTap(tester, find.byType(BackButton));
      expect(lists.calls, ['lists', 'lists']);
      expect(repo.queries, hasLength(1));
    },
  );
  testWidgets('date picker cancel leaves draft and applied query unchanged', (
    tester,
  ) async {
    final repo = TestShoppingSuggestionsRepository();
    await suggestionsHost(
      tester,
      ShoppingSuggestionsPage(
        membership: shoppingMember,
        initialQuery: suggestionPeriod,
      ),
      shopping: repo,
    );
    await suggestionTap(tester, find.text('Chọn khoảng ngày'));
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await suggestionTap(tester, find.byType(CloseButton));
    expect(find.byType(DateRangePickerDialog), findsNothing);
    expect(repo.queries, hasLength(1));
    expect(
      find.text('Khoảng ngày đã áp dụng: 2026-12-20 → 2026-12-26'),
      findsOneWidget,
    );
  });
  testWidgets('same food in different units stays as separate shortage rows', (
    tester,
  ) async {
    final repo = TestShoppingSuggestionsRepository()
      ..suggestions = [
        suggestedShoppingJson(),
        suggestedShoppingJson()
          ..['unitId'] = 'unit-2'
          ..['unit'] = 'g'
          ..['missing'] = '0.000',
      ];
    await suggestionsHost(
      tester,
      ShoppingSuggestionsPage(
        membership: shoppingMember,
        initialQuery: suggestionPeriod,
      ),
      shopping: repo,
    );
    expect(find.text('Cà rốt (kg)'), findsOneWidget);
    expect(find.text('Cà rốt (g)'), findsOneWidget);
    expect(find.text('Cần mua thêm (làm tròn): 0.000 g'), findsOneWidget);
  });
  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets(
      'shopping preview at $size fits keyboard and range validation',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
        });
        await suggestionsHost(
          tester,
          ShoppingSuggestionsPage(
            membership: shoppingLeader,
            initialQuery: suggestionPeriod,
          ),
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        await tester.enterText(suggestionField('Từ ngày'), 'bad-date');
        await suggestionTap(tester, find.text('Xem gợi ý mua sắm'));
        final exception = tester.takeException();
        printOnFailure('Shopping preview exception: $exception');
        expect(exception, isNull);
        expect(find.text('Nhập ngày hợp lệ theo YYYY-MM-DD.'), findsOneWidget);
      },
    );
  }
}
