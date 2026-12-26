// Wire enum values match the backend.
// ignore_for_file: constant_identifier_names
import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';
import '../recipes/recipe_models.dart';

enum MealPeriod { BREAKFAST, LUNCH, DINNER }

enum MealPlanStatus { PLANNED, COMPLETED, CANCELLED }

String mealPeriodLabel(MealPeriod value) => switch (value) {
  MealPeriod.BREAKFAST => 'Bữa sáng',
  MealPeriod.LUNCH => 'Bữa trưa',
  MealPeriod.DINNER => 'Bữa tối',
};
String mealPlanStatusLabel(MealPlanStatus value) => switch (value) {
  MealPlanStatus.PLANNED => 'Đã lên kế hoạch',
  MealPlanStatus.COMPLETED => 'Đã hoàn tất',
  MealPlanStatus.CANCELLED => 'Đã hủy',
};

@immutable
class MealPlanAccess {
  const MealPlanAccess({required this.groupId, required this.userId});
  final String groupId;
  final String userId;
  bool canChange(MealPlan plan) =>
      plan.groupId == groupId && plan.status == MealPlanStatus.PLANNED;
}

bool mealValidDate(String text) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return false;
  final parts = text.split('-').map(int.parse).toList();
  final date = DateTime.utc(parts[0], parts[1], parts[2]);
  return parts[0] >= 1 &&
      date.year == parts[0] &&
      date.month == parts[1] &&
      date.day == parts[2];
}

String mealDate(Object? value) {
  if (value is! String ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}(T00:00:00(\.0{1,6})?Z)?$').hasMatch(value) ||
      !mealValidDate(value.substring(0, 10))) {
    throw const FormatException('Invalid meal date');
  }
  return value.substring(0, 10);
}

String mealDateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

@immutable
class MealPlanItemInput {
  const MealPlanItemInput({
    this.foodId,
    this.recipeId,
    this.quantity,
    this.unitId,
    this.customUnit,
    this.servings,
    this.note,
    required this.sortOrder,
  });
  final String? foodId;
  final String? recipeId;
  final String? quantity;
  final String? unitId;
  final String? customUnit;
  final String? servings;
  final String? note;
  final int sortOrder;
  Map<String, Object?> toJson() {
    if ((foodId == null) == (recipeId == null) ||
        sortOrder < 0 ||
        (note?.length ?? 0) > 1000) {
      throw const FormatException('Invalid meal item');
    }
    if (foodId != null) {
      if (foodId!.isEmpty ||
          ((unitId == null) == (customUnit == null)) ||
          (unitId?.trim().isEmpty ?? false) ||
          (customUnit?.trim().isEmpty ?? false) ||
          (customUnit?.trim().length ?? 0) > 40 ||
          servings != null) {
        throw const FormatException('Invalid direct food item');
      }
      recipeDecimal(quantity);
    } else {
      if (recipeId!.isEmpty ||
          quantity != null ||
          unitId != null ||
          customUnit != null) {
        throw const FormatException('Invalid recipe item');
      }
      if (servings != null) recipeDecimal(servings, servings: true);
    }
    return {
      'foodId': ?foodId,
      'recipeId': ?recipeId,
      'quantity': ?quantity,
      'unitId': ?unitId,
      'customUnit': ?customUnit,
      'servings': ?servings,
      'note': ?note,
      'sortOrder': sortOrder,
    };
  }
}

@immutable
class MealPlanItemDraft {
  const MealPlanItemDraft.food({
    required RecipeFood this.food,
    required UnitMeasure this.unit,
    required String this.quantity,
    this.note,
  }) : recipe = null,
       servings = null;
  const MealPlanItemDraft.recipe({
    required Recipe this.recipe,
    this.servings,
    this.note,
  }) : food = null,
       unit = null,
       quantity = null;
  final RecipeFood? food;
  final UnitMeasure? unit;
  final String? quantity;
  final Recipe? recipe;
  final String? servings;
  final String? note;
  String get name => food?.name ?? recipe!.name;
  MealPlanItemInput toInput(int order) => MealPlanItemInput(
    foodId: food?.id,
    recipeId: recipe?.id,
    quantity: quantity,
    unitId: unit?.id,
    customUnit: unit?.customUnit,
    servings: servings,
    note: note,
    sortOrder: order,
  );
}

@immutable
class MealPlanItem {
  const MealPlanItem({
    required this.id,
    required this.mealPlanId,
    required this.draft,
    required this.sortOrder,
  });
  final String id;
  final String mealPlanId;
  final MealPlanItemDraft draft;
  final int sortOrder;
  factory MealPlanItem.fromJson(Map<String, dynamic> json) {
    final foodId = recipeOptionalString(json['foodId']);
    final recipeId = recipeOptionalString(json['recipeId']);
    final sort = json['sortOrder'];
    if ((foodId == null) == (recipeId == null) || sort is! int || sort < 0) {
      throw const FormatException('Invalid meal item target');
    }
    final note = recipeOptionalString(json['note']);
    MealPlanItemDraft draft;
    if (foodId != null) {
      final food = RecipeFood.fromJson(catalogJsonObject(json['food']));
      final unit = UnitMeasure.fromJson(json['unit'], json['customUnit']);
      if (food.id != foodId ||
          unit.id != json['unitId'] ||
          json['recipe'] != null ||
          json['servings'] != null) {
        throw const FormatException('Invalid meal food relation');
      }
      draft = MealPlanItemDraft.food(
        food: food,
        unit: unit,
        quantity: recipeDecimal(json['quantity']),
        note: note,
      );
    } else {
      final recipe = Recipe.fromJson(catalogJsonObject(json['recipe']));
      if (recipe.id != recipeId ||
          json['food'] != null ||
          json['quantity'] != null ||
          json['unitId'] != null ||
          json['customUnit'] != null ||
          json['unit'] != null) {
        throw const FormatException('Invalid meal recipe relation');
      }
      draft = MealPlanItemDraft.recipe(
        recipe: recipe,
        servings: json['servings'] == null
            ? null
            : recipeDecimal(json['servings'], servings: true),
        note: note,
      );
    }
    return MealPlanItem(
      id: recipeString(json, 'id'),
      mealPlanId: recipeString(json, 'mealPlanId'),
      draft: draft,
      sortOrder: sort,
    );
  }
}

bool sameMealItems(List<MealPlanItemDraft> a, List<MealPlanItemDraft> b) {
  if (a.length != b.length) return false;
  bool sameDecimal(String? x, String? y, int places) => x == null || y == null
      ? x == y
      : recipeScaledDecimal(x, places) == recipeScaledDecimal(y, places);
  for (var i = 0; i < a.length; i++) {
    if (a[i].food?.id != b[i].food?.id ||
        a[i].recipe?.id != b[i].recipe?.id ||
        a[i].unit?.id != b[i].unit?.id ||
        a[i].unit?.customUnit != b[i].unit?.customUnit ||
        a[i].note != b[i].note ||
        !sameDecimal(a[i].quantity, b[i].quantity, 3) ||
        !sameDecimal(a[i].servings, b[i].servings, 2)) {
      return false;
    }
  }
  return true;
}

@immutable
class MealPlan {
  MealPlan({
    required this.id,
    required this.groupId,
    required this.createdByUserId,
    required this.plannedDate,
    required this.mealPeriod,
    required this.status,
    required List<MealPlanItem> items,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
    this.note,
  }) : items = List.unmodifiable(items);
  final String id;
  final String groupId;
  final String createdByUserId;
  final String plannedDate;
  final MealPeriod mealPeriod;
  final MealPlanStatus status;
  final List<MealPlanItem> items;
  final String? note;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  factory MealPlan.fromJson(Map<String, dynamic> json) {
    final id = recipeString(json, 'id');
    final values = json['items'];
    final period = MealPeriod.values
        .where((item) => item.name == json['mealPeriod'])
        .firstOrNull;
    final status = MealPlanStatus.values
        .where((item) => item.name == json['status'])
        .firstOrNull;
    if (period == null || status == null || values is! List) {
      throw const FormatException('Invalid meal plan');
    }
    final items = values
        .map((item) => MealPlanItem.fromJson(catalogJsonObject(item)))
        .toList();
    if (items.any((item) => item.mealPlanId != id) ||
        items.map((item) => item.id).toSet().length != items.length) {
      throw const FormatException('Invalid meal item parent');
    }
    return MealPlan(
      id: id,
      groupId: recipeString(json, 'groupId'),
      createdByUserId: recipeString(json, 'createdByUserId'),
      plannedDate: mealDate(json['plannedDate']),
      mealPeriod: period,
      status: status,
      items: items,
      note: recipeOptionalString(json['note']),
      completedAt: json['completedAt'] == null
          ? null
          : recipeTimestamp(json['completedAt']),
      createdAt: recipeTimestamp(json['createdAt']),
      updatedAt: recipeTimestamp(json['updatedAt']),
    );
  }
}

@immutable
class MealPlanQuery {
  const MealPlanQuery({
    required this.from,
    required this.to,
    this.status,
    this.page = 1,
    this.pageSize = 20,
  });
  factory MealPlanQuery.thisWeek(DateTime today) {
    // Calendar arithmetic from the caller's date fields, unaffected by DST.
    final day = DateTime.utc(today.year, today.month, today.day);
    final monday = day.subtract(Duration(days: day.weekday - 1));
    return MealPlanQuery(
      from: mealDateText(monday),
      to: mealDateText(monday.add(const Duration(days: 6))),
    );
  }
  final String from;
  final String to;
  final MealPlanStatus? status;
  final int page;
  final int pageSize;
  MealPlanQuery atPage(int value) => MealPlanQuery(
    from: from,
    to: to,
    status: status,
    page: value,
    pageSize: pageSize,
  );
  Map<String, Object> toQuery() {
    if (!mealValidDate(from) ||
        !mealValidDate(to) ||
        from.compareTo(to) > 0 ||
        page < 1 ||
        pageSize < 1 ||
        pageSize > 100) {
      throw const FormatException('Invalid meal query');
    }
    return {
      'from': from,
      'to': to,
      'page': page,
      'pageSize': pageSize,
      if (status != null) 'status': status!.name,
    };
  }
}

@immutable
class MealPlanChange<T> {
  const MealPlanChange.unchanged() : changed = false, value = null;
  const MealPlanChange.set(this.value) : changed = true;
  final bool changed;
  final T? value;
}

@immutable
class CreateMealPlan {
  CreateMealPlan({
    required this.plannedDate,
    required this.mealPeriod,
    required List<MealPlanItemInput> items,
    this.note,
  }) : items = List.unmodifiable(items);
  final String plannedDate;
  final MealPeriod mealPeriod;
  final List<MealPlanItemInput> items;
  final String? note;
  Map<String, Object> toJson() {
    validateMealFields(plannedDate, note);
    return {
      'plannedDate': plannedDate,
      'mealPeriod': mealPeriod.name,
      'note': ?note,
      'items': items.map((item) => item.toJson()).toList(),
    };
  }
}

@immutable
class UpdateMealPlan {
  UpdateMealPlan({
    this.plannedDate,
    this.mealPeriod,
    this.note = const MealPlanChange.unchanged(),
    List<MealPlanItemInput>? items,
  }) : items = items == null ? null : List.unmodifiable(items);
  final String? plannedDate;
  final MealPeriod? mealPeriod;
  final MealPlanChange<String> note;
  final List<MealPlanItemInput>? items;
  Map<String, Object?> toJson() {
    validateMealFields(plannedDate, note.value);
    final json = <String, Object?>{
      'plannedDate': ?plannedDate,
      if (mealPeriod != null) 'mealPeriod': mealPeriod!.name,
      if (note.changed) 'note': note.value,
      if (items != null) 'items': items!.map((item) => item.toJson()).toList(),
    };
    if (json.isEmpty) throw const FormatException('Empty meal patch');
    return json;
  }
}

void validateMealFields(String? date, String? note) {
  if ((date != null && !mealValidDate(date)) || (note?.length ?? 0) > 2000) {
    throw const FormatException('Invalid meal fields');
  }
}

PageResult<MealPlan> mealPlanPage(Object? value) {
  final json = catalogJsonObject(value);
  final meta = catalogJsonObject(json['meta']);
  final page = meta['page'];
  final size = meta['pageSize'];
  final total = meta['total'];
  final data = json['data'];
  if (page is! int ||
      page < 1 ||
      size is! int ||
      size < 1 ||
      size > 100 ||
      total is! int ||
      total < 0 ||
      data is! List ||
      data.length > size ||
      data.length > total) {
    throw const FormatException('Invalid meal pagination');
  }
  return PageResult(
    items: data
        .map((item) => MealPlan.fromJson(catalogJsonObject(item)))
        .toList(),
    page: page,
    pageSize: size,
    total: total,
  );
}
