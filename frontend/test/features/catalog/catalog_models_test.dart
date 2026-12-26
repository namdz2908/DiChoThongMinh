import 'package:di_cho_thong_minh/features/catalog/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_test_support.dart';

void main() {
  test('food retains typed category and default unit for downstream forms', () {
    final food = CatalogFood.fromJson(foodJson());
    expect(food.categoryId, 'category-1');
    expect(food.defaultUnitId, 'unit-1');
    expect(food.defaultUnit.abbreviation, 'kg');
    expect(food.hasImages, isFalse);
    expect(food.description, isNull);
    expect(food.groupId, isNull);
  });

  test(
    'food default unit supports per-food custom labels without catalog rows',
    () {
      final food = CatalogFood.fromJson({
        ...foodJson(),
        'defaultUnit': null,
        'defaultCustomUnit': 'nắm',
      });
      expect(food.defaultUnitId, isNull);
      expect(food.defaultUnit.customUnit, 'nắm');
      expect(food.defaultUnit.abbreviation, 'nắm');
    },
  );

  test('missing relations and wrong field types fail instead of fabricated defaults', () {
    expect(
      () => CatalogFood.fromJson({...foodJson(), 'defaultUnit': null}),
      throwsFormatException,
    );
    expect(
      () => CatalogFood.fromJson({...foodJson(), 'isActive': 'true'}),
      throwsFormatException,
    );
    expect(
      () => CatalogCategory.fromJson({...categoryJson(), 'description': 123}),
      throwsFormatException,
    );
    expect(
      () => CatalogUnit.fromJson({...unitJson(), 'abbreviation': ''}),
      throwsFormatException,
    );
  });

  test('normalizes pagination and protects the returned item list', () {
    final result = PageResult.fromJson(
      pageJson([foodJson()], page: 2, total: 45),
      CatalogFood.fromJson,
    );
    expect(result.page, 2);
    expect(result.pageSize, 20);
    expect(result.total, 45);
    expect(result.totalPages, 3);
    expect(result.hasNextPage, isTrue);
    expect(result.hasPreviousPage, isTrue);
    expect(() => result.items.clear(), throwsUnsupportedError);
  });

  test('empty success is distinct from malformed pagination', () {
    final empty = PageResult.fromJson(pageJson([]), CatalogFood.fromJson);
    expect(empty.items, isEmpty);
    expect(empty.totalPages, 0);
    expect(empty.hasNextPage, isFalse);
    for (final bad in [
      {
        'data': [],
        'meta': {'total': 0},
      },
      {
        'data': [],
        'meta': {'page': 1, 'limit': 0, 'total': 0, 'totalPages': 0},
      },
      {
        'data': [],
        'meta': {'page': 1, 'limit': 20, 'total': 21, 'totalPages': 1},
      },
      {
        'data': 'wrong',
        'meta': {'page': 1, 'limit': 20, 'total': 0, 'totalPages': 0},
      },
    ]) {
      expect(
        () => PageResult.fromJson(bad, CatalogFood.fromJson),
        throwsFormatException,
      );
    }
  });
}
