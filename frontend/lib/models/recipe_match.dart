class MatchedIngredient {
  final int ingredientId;
  final String name;
  final double? quantity;
  final String? unit;
  final bool isRequired;

  const MatchedIngredient({
    required this.ingredientId,
    required this.name,
    this.quantity,
    this.unit,
    this.isRequired = true,
  });

  factory MatchedIngredient.fromJson(Map<String, dynamic> json) {
    return MatchedIngredient(
      ingredientId: json['ingredient_id'] as int,
      name: json['name'] as String,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      isRequired: json['is_required'] as bool? ?? true,
    );
  }

  String get displayQuantity {
    if (quantity == null) return '';
    final qtyStr = quantity! % 1 == 0
        ? quantity!.toInt().toString()
        : quantity!.toStringAsFixed(1);
    return unit != null && unit!.isNotEmpty ? '$qtyStr $unit' : qtyStr;
  }
}

class RecipeMatchItem {
  final int recipeId;
  final String name;
  final int servings;
  final int cookTimeMinutes;
  final String mealType;
  final String difficulty;
  final List<MatchedIngredient> matchedIngredients;
  final List<MatchedIngredient> missingIngredients;
  final int matchedIngredientsCount;
  final double matchPercentage;

  const RecipeMatchItem({
    required this.recipeId,
    required this.name,
    required this.servings,
    required this.cookTimeMinutes,
    required this.mealType,
    required this.difficulty,
    required this.matchedIngredients,
    required this.missingIngredients,
    required this.matchedIngredientsCount,
    required this.matchPercentage,
  });

  factory RecipeMatchItem.fromJson(Map<String, dynamic> json) {
    final matchedList = json['matched_ingredients'] as List<dynamic>? ?? [];
    final missingList = json['missing_ingredients'] as List<dynamic>? ?? [];

    return RecipeMatchItem(
      recipeId: json['recipe_id'] as int,
      name: json['name'] as String,
      servings: json['servings'] as int? ?? 1,
      cookTimeMinutes: json['cook_time_minutes'] as int? ?? 0,
      mealType: json['meal_type'] as String? ?? 'General',
      difficulty: json['difficulty'] as String? ?? 'Easy',
      matchedIngredients: matchedList
          .map((item) => MatchedIngredient.fromJson(item as Map<String, dynamic>))
          .toList(),
      missingIngredients: missingList
          .map((item) => MatchedIngredient.fromJson(item as Map<String, dynamic>))
          .toList(),
      matchedIngredientsCount: json['matched_ingredients_count'] as int? ?? 0,
      matchPercentage: (json['match_percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }

  String get formattedMatchPercentage => '${matchPercentage.toStringAsFixed(0)}%';

  bool get isFullMatch => matchPercentage >= 100.0;
}

class RecipeMatchResponse {
  final List<RecipeMatchItem> recipes;
  final int totalMatches;

  const RecipeMatchResponse({
    required this.recipes,
    required this.totalMatches,
  });

  factory RecipeMatchResponse.fromJson(Map<String, dynamic> json) {
    final list = json['recipes'] as List<dynamic>? ?? [];
    return RecipeMatchResponse(
      recipes: list
          .map((item) => RecipeMatchItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalMatches: json['total_matches'] as int? ?? 0,
    );
  }
}