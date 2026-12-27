class AdvancedOption {
  const AdvancedOption({
    required this.id,
    required this.code,
    required this.name,
  });

  final String id;
  final String code;
  final String name;

  String get localizedName => switch (code.toLowerCase()) {
    'low_carb' || 'low-carb' => 'Ít tinh bột',
    'balanced' => 'Cân bằng',
    'high_protein' || 'high-protein' => 'Giàu protein',
    'vegan' => 'Thuần chay',
    'peanut' => 'Đậu phộng',
    'gluten' => 'Gluten',
    'dairy' || 'milk' => 'Sữa',
    'egg' || 'eggs' => 'Trứng',
    _ => name,
  };

  factory AdvancedOption.fromJson(Map<String, dynamic> json) => AdvancedOption(
    id: json['id'] as String,
    code: json['code'] as String,
    name: (json['displayName'] as String),
  );
}

class AdvancedShoppingListOption {
  const AdvancedShoppingListOption({required this.id, required this.name});

  final String id;
  final String name;
}

class BudgetPreview {
  const BudgetPreview({
    required this.budget,
    required this.currency,
    required this.estimatedCost,
    required this.remaining,
    required this.withinBudget,
    required this.included,
    required this.excluded,
  });

  final String budget;
  final String currency;
  final String estimatedCost;
  final String remaining;
  final bool withinBudget;
  final List<BudgetItem> included;
  final List<BudgetExcludedItem> excluded;

  factory BudgetPreview.fromJson(Map<String, dynamic> json) => BudgetPreview(
    budget: json['budget'] as String,
    currency: json['currency'] as String,
    estimatedCost: json['estimatedCost'] as String,
    remaining: json['remaining'] as String,
    withinBudget: json['withinBudget'] as bool,
    included: (json['included'] as List)
        .map((item) => BudgetItem.fromJson(Map<String, dynamic>.from(item)))
        .toList(),
    excluded: (json['excluded'] as List)
        .map(
          (item) =>
              BudgetExcludedItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(),
  );
}

class BudgetItem {
  const BudgetItem({
    required this.itemId,
    required this.foodName,
    required this.quantity,
    required this.unitName,
    required this.estimatedCost,
  });

  final String itemId;
  final String foodName;
  final String quantity;
  final String unitName;
  final String estimatedCost;

  factory BudgetItem.fromJson(Map<String, dynamic> json) => BudgetItem(
    itemId: json['itemId'] as String,
    foodName: json['foodName'] as String,
    quantity: json['quantity'] as String,
    unitName: json['unitName'] as String,
    estimatedCost: json['estimatedCost'] as String,
  );
}

class BudgetExcludedItem {
  const BudgetExcludedItem({
    required this.itemId,
    required this.foodName,
    required this.quantity,
    required this.reason,
  });

  final String itemId;
  final String foodName;
  final String quantity;
  final String reason;

  factory BudgetExcludedItem.fromJson(Map<String, dynamic> json) =>
      BudgetExcludedItem(
        itemId: json['itemId'] as String,
        foodName: json['foodName'] as String,
        quantity: json['quantity'] as String,
        reason: json['reason'] as String,
      );
}

class MealSuggestion {
  const MealSuggestion({
    required this.recipeId,
    required this.recipeName,
    required this.coveragePercent,
    required this.canCookNow,
  });

  final String recipeId;
  final String recipeName;
  final double coveragePercent;
  final bool canCookNow;

  factory MealSuggestion.fromJson(Map<String, dynamic> json) => MealSuggestion(
    recipeId: json['recipeId'] as String,
    recipeName: json['recipeName'] as String,
    coveragePercent: (json['coveragePercent'] as num).toDouble(),
    canCookNow: json['canCookNow'] as bool,
  );
}

class MealSuggestionPreview {
  const MealSuggestionPreview({
    required this.suggestions,
    required this.matchedRecipeCount,
  });

  final List<MealSuggestion> suggestions;
  final int matchedRecipeCount;

  factory MealSuggestionPreview.fromJson(Map<String, dynamic> json) {
    final dietary = json['dietary'] as Map?;
    return MealSuggestionPreview(
      suggestions: (json['suggestions'] as List)
          .map(
            (item) => MealSuggestion.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      matchedRecipeCount: dietary == null
          ? 0
          : (dietary['matchedRecipeCount'] as num).toInt(),
    );
  }
}

class BarcodeProduct {
  const BarcodeProduct({
    required this.id,
    required this.barcode,
    required this.brand,
    required this.foodId,
    required this.foodName,
  });

  final String id;
  final String barcode;
  final String? brand;
  final String foodId;
  final String foodName;

  factory BarcodeProduct.fromJson(Map<String, dynamic> json) {
    final food = json['food'] as Map;
    return BarcodeProduct(
      id: json['id'] as String,
      barcode: json['barcode'] as String,
      brand: json['brand'] as String?,
      foodId: food['id'] as String,
      foodName: food['name'] as String,
    );
  }
}
