import 'package:di_cho_thong_minh/features/shopping/shopping.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shopping_test_support.dart';

void main() {
  test('money and quantities stay exact on Web without double arithmetic', () {
    expect(
      shoppingScaledDecimal('9999999999.99', 2),
      BigInt.parse('999999999999'),
    );
    expect(
      shoppingScaledDecimal('999999999.999', 3),
      BigInt.parse('999999999999'),
    );
    expect(
      shoppingScaledDecimal('0.1', 2) + shoppingScaledDecimal('0.2', 2),
      shoppingScaledDecimal('0.3', 2),
    );
    for (final value in ['-1', '1e3', '1,5', '0.0001', '1000000000']) {
      expect(
        validateShoppingDecimal(
          value,
          money: false,
          required: true,
          positive: true,
        ),
        isNotNull,
      );
    }
    expect(
      validateShoppingDecimal('0', money: false, positive: true),
      isNotNull,
    );
    expect(validateShoppingDecimal('0', money: true), isNull);
    expect(validateShoppingDecimal('1.001', money: true), isNotNull);
  });
  test('date-only handles Prisma midnight without timezone conversion', () {
    expect(shoppingDate('2026-12-20T00:00:00.000Z'), '2026-12-20');
    expect(shoppingValidDate('2028-02-29'), isTrue);
    expect(shoppingValidDate('2026-02-29'), isFalse);
    expect(() => shoppingDate('2026-02-30'), throwsFormatException);
    expect(
      () => const ShoppingQuery(from: '2026-12-20', to: '2026-12-19').toQuery(),
      throwsFormatException,
    );
  });
  test(
    'parses actual flat food include, nullable prices and immutable lists',
    () {
      final list = ShoppingList.fromJson({
        ...shoppingListJson(),
        'budgetAmount': null,
      });
      expect(list.items.single.food.name, 'Cà rốt');
      expect(list.items.single.unit.abbreviation, 'kg');
      expect(list.budgetAmount, isNull);
      expect(list.items.single.quantityPurchased, isNull);
      expect(() => list.items.clear(), throwsUnsupportedError);
    },
  );
  test('rejects unknown status, numeric decimals, cross-list items and missing purchased quantity', () {
    expect(
      () => ShoppingList.fromJson({...shoppingListJson(), 'status': 'NEW'}),
      throwsFormatException,
    );
    expect(
      () => ShoppingItem.fromJson({
        ...shoppingItemJson(),
        'quantityPlanned': 1.25,
      }),
      throwsFormatException,
    );
    expect(
      () => ShoppingList.fromJson(
        shoppingListJson(
          items: [
            {...shoppingItemJson(), 'listId': 'other'},
          ],
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => ShoppingItem.fromJson({
        ...shoppingItemJson(status: 'PURCHASED'),
        'quantityPurchased': null,
      }),
      throwsFormatException,
    );
  });
  test('state capabilities follow pending-item and terminal-list rules', () {
    expect(ShoppingList.fromJson(shoppingListJson()).canComplete, isFalse);
    expect(
      ShoppingList.fromJson(
        shoppingListJson(items: [shoppingItemJson(status: 'CANCELLED')]),
      ).canComplete,
      isTrue,
    );
    final completed = ShoppingList.fromJson(
      shoppingListJson(status: 'COMPLETED', items: []),
    );
    expect(completed.isOpen, isFalse);
    expect(completed.canArchive, isTrue);
    expect(
      ShoppingList.fromJson(shoppingListJson(status: 'ARCHIVED', items: []))
          .canArchive,
      isFalse,
    );
  });
  test(
    'PATCH metadata clears values without replacing items or assignment',
    () {
      expect(
        const UpdateShoppingList(
          note: ShoppingChange.set(null),
          budgetAmount: ShoppingChange.set(null),
        ).toJson(),
        {'note': null, 'budgetAmount': null},
      );
      expect(
        const UpdateShoppingItem(
          status: ShoppingItemStatus.CANCELLED,
          quantityPurchased: ShoppingChange.set('2'),
          actualUnitPrice: ShoppingChange.set('100'),
        ).toJson(),
        {'status': 'CANCELLED'},
      );
      expect(
        const UpdateShoppingItem(productId: ShoppingChange.set(null)).toJson(),
        {'productId': null},
      );
      expect(() => const UpdateShoppingList().toJson(), throwsFormatException);
    },
  );
  test(
    'write models validate quantity, budget and required calendar fields',
    () {
      expect(
        () => const CreateShoppingList(
          name: '',
          plannedDate: '2026-12-20',
        ).toJson(),
        throwsFormatException,
      );
      expect(
        () => const CreateShoppingList(
          name: 'Test',
          plannedDate: '2026-02-30',
        ).toJson(),
        throwsFormatException,
      );
      expect(
        () => const CreateShoppingList(
          name: 'Test',
          plannedDate: '2026-12-20',
          budgetAmount: '-1',
        ).toJson(),
        throwsFormatException,
      );
      expect(
        () => const CreateShoppingItem(
          foodId: 'f',
          unitId: 'u',
          quantityPlanned: '0',
        ).toJson(),
        throwsFormatException,
      );
    },
  );
  test('custom shopping units serialize and can replace catalog units', () {
    expect(
      const CreateShoppingItem(
        foodId: 'food-1',
        unitId: null,
        customUnit: 'nắm',
        quantityPlanned: '2',
      ).toJson(),
      {'foodId': 'food-1', 'customUnit': 'nắm', 'quantityPlanned': '2'},
    );
    expect(
      const UpdateShoppingItem(
        unitChanged: true,
        unitId: null,
        customUnit: ShoppingChange.set('nắm'),
      ).toJson(),
      {'unitId': null, 'customUnit': 'nắm'},
    );
  });
  test('pagination uses pageSize while normalizing to Catalog PageResult', () {
    final page = shoppingPage(
      shoppingPageJson([shoppingListJson()], total: 25),
    );
    expect(page.hasNextPage, isTrue);
    expect(page.pageSize, 20);
    expect(
      () => shoppingPage({
        'data': [],
        'meta': {'page': 1, 'limit': 20, 'total': 0},
      }),
      throwsFormatException,
    );
  });
}
