import 'package:di_cho_thong_minh/features/fridge/fridge.dart';
import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fridge_test_support.dart';

void main() {
  test(
    'decimal validation and comparisons are exact at three fractional places',
    () {
      expect(
        quantityThousandths('999999999.999'),
        BigInt.parse('999999999999'),
      );
      expect(
        quantityThousandths('0.1') + quantityThousandths('0.2'),
        quantityThousandths('0.3'),
      );
      expect(validateFridgeQuantity('1.251', maximum: '1.25'), isNotNull);
      expect(validateFridgeQuantity('0'), isNotNull);
      expect(validateFridgeQuantity('0', allowZero: true), isNull);
      for (final value in [
        '-1',
        '1,5',
        '1e2',
        '0.0001',
        '1000000000',
        '',
        'NaN',
      ]) {
        expect(validateFridgeQuantity(value), isNotNull, reason: value);
      }
    },
  );
  test('date-only values keep calendar dates from Prisma UTC midnight', () {
    expect(fridgeDateOnly('2026-12-20T00:00:00.000Z'), '2026-12-20');
    expect(fridgeDateOnly('2026-12-20'), '2026-12-20');
    expect(fridgeDateOnly(null), isNull);
    expect(isDateOnly('2028-02-29'), isTrue);
    expect(isDateOnly('2026-02-29'), isFalse);
    expect(
      () => fridgeDateOnly('2026-02-30T00:00:00.000Z'),
      throwsFormatException,
    );
  });
  test(
    'parses partial food relation and rejects wrong decimal and unknown enums',
    () {
      final item = FridgeItem.fromJson(fridgeItemJson());
      expect(item.food.category.name, 'Rau củ');
      expect(item.expiryDate, '2026-12-20');
      expect(item.quantity, '1.25');
      expect(
        () => FridgeItem.fromJson({...fridgeItemJson(), 'quantity': 1.25}),
        throwsFormatException,
      );
      expect(
        () => FridgeItem.fromJson({...fridgeItemJson(), 'expiryStatus': 'NEW'}),
        throwsFormatException,
      );
      expect(
        () => InventoryEvent.fromJson({
          ...inventoryEventJson(),
          'eventType': 'NEW',
        }),
        throwsFormatException,
      );
    },
  );
  test('custom units round-trip on fridge lots and requests', () {
    final item = FridgeItem.fromJson({
      ...fridgeItemJson(),
      'unit': null,
      'customUnit': 'bó',
    });
    expect(item.unit.id, isNull);
    expect(item.unit.abbreviation, 'bó');
    expect(
      const CreateFridgeItem(
        foodId: 'food-1',
        unitId: null,
        customUnit: 'bó',
        quantity: '2',
      ).toJson(),
      {'foodId': 'food-1', 'customUnit': 'bó', 'quantity': '2'},
    );
    expect(
      const UpdateFridgeItem(
        unit: UnitMeasure(
          id: null,
          name: 'bó',
          abbreviation: 'bó',
          customUnit: 'bó',
        ),
      ).toJson(),
      {'unitId': null, 'customUnit': 'bó'},
    );
  });
  test('domain pagination uses pageSize and is immutable', () {
    final page = fridgePage(
      fridgePageJson([fridgeItemJson()], total: 25),
      FridgeItem.fromJson,
    );
    expect(page.pageSize, 20);
    expect(page.hasNextPage, isTrue);
    expect(() => page.items.clear(), throwsUnsupportedError);
    expect(
      () => fridgePage({
        'data': [],
        'meta': {'page': 1, 'limit': 20, 'total': 0},
      }, FridgeItem.fromJson),
      throwsFormatException,
    );
  });
  test('PATCH distinguishes omitted, cleared and edited values', () {
    expect(
      const UpdateFridgeItem(expiryDate: FridgeChange.set(null)).toJson(),
      {'expiryDate': null},
    );
    expect(
      const UpdateFridgeItem(
        quantity: '0',
        note: FridgeChange.set('Kiểm kê'),
      ).toJson(),
      {'quantity': '0', 'note': 'Kiểm kê'},
    );
    expect(() => const UpdateFridgeItem().toJson(), throwsFormatException);
    expect(
      () => const CreateFridgeItem(
        foodId: 'f',
        unitId: 'u',
        quantity: '0',
      ).toJson(),
      throwsFormatException,
    );
  });
  test('history survives deleted lot without inventing a unit', () {
    final event = InventoryEvent.fromJson({
      ...inventoryEventJson(),
      'fridgeItem': null,
      'fridgeItemId': null,
      'actor': null,
    });
    expect(event.unit, isNull);
    expect(event.actorName, isNull);
    expect(event.quantityDelta, '-0.25');
  });
  test('delete permission is creator or leader only', () {
    final item = FridgeItem.fromJson(fridgeItemJson());
    expect(testMembership.canDelete(item), isTrue);
    expect(
      const FridgeMembership(
        groupId: 'group-1',
        userId: 'other',
        isLeader: false,
      ).canDelete(item),
      isFalse,
    );
    expect(
      const FridgeMembership(
        groupId: 'group-1',
        userId: 'other',
        isLeader: true,
      ).canDelete(item),
      isTrue,
    );
  });
}
