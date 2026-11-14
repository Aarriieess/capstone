class MatchedSubstitute {
  final int? substituteIngredientId;
  final String? substituteName;
  final double? substituteQuantity;
  final String? substituteUnit;

  const MatchedSubstitute({
    this.substituteIngredientId,
    this.substituteName,
    this.substituteQuantity,
    this.substituteUnit,
  });

  factory MatchedSubstitute.fromJson(Map<String, dynamic> json) {
    return MatchedSubstitute(
      substituteIngredientId: json['substitute_ingredient_id'] as int?,
      substituteName: json['substitute_name'] as String?,
      substituteQuantity: (json['substitute_quantity'] as num?)?.toDouble(),
      substituteUnit: json['substitute_unit'] as String?,
    );
  }
}

class MatchedIngredient {
  final int ingredientId;
  final String name;
  final double? quantity;
  final String? unit;
  final bool isCoreIngredient;
  final MatchedSubstitute? substituteIngredient;
  final String status; // 'AVAILABLE', 'SUBSTITUTED', 'MISSING'

  const MatchedIngredient({
    required this.ingredientId,
    required this.name,
    this.quantity,
    this.unit,
    this.isCoreIngredient = true,
    this.substituteIngredient,
    this.status = 'AVAILABLE',
  });

  factory MatchedIngredient.fromJson(Map<String, dynamic> json) {
    final subData = json['substitute_ingredient'] as Map<String, dynamic>?;
    return MatchedIngredient(
      ingredientId: json['ingredient_id'] as int,
      name: json['name'] as String,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      isCoreIngredient: json['is_core_ingredient'] as bool? ?? true,
      substituteIngredient: subData != null ? MatchedSubstitute.fromJson(subData) : null,
      status: json['status'] as String? ?? 'AVAILABLE',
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
  final String? category;
  final List<String> dietaryPatterns;
  final double completeness;
  final int totalCoreCount;
  final int matchedCoreCount;
  final List<MatchedIngredient> matchedIngredients;
  final List<MatchedIngredient> missingIngredients;
  final double score;
  final double? nutritionScore;
  final double? budgetScore;
  final double? missingCoreCost;
  final List<String> nutritionTags;
  final String explanation;

  const RecipeMatchItem({
    required this.recipeId,
    required this.name,
    required this.servings,
    required this.cookTimeMinutes,
    required this.mealType,
    required this.difficulty,
    this.category,
    this.dietaryPatterns = const [],
    required this.completeness,
    required this.totalCoreCount,
    required this.matchedCoreCount,
    required this.matchedIngredients,
    required this.missingIngredients,
    required this.score,
    this.nutritionScore,
    this.budgetScore,
    this.missingCoreCost,
    this.nutritionTags = const [],
    this.explanation = '',
  });

  factory RecipeMatchItem.fromJson(Map<String, dynamic> json) {
    final matchedList = json['matched_ingredients'] as List<dynamic>? ?? [];
    final missingList = json['missing_ingredients'] as List<dynamic>? ?? [];

    // Parse mealType which might be a List or a String
    String parsedMealType = 'General';
    if (json['meal_type'] is List) {
      final list = json['meal_type'] as List;
      parsedMealType = list.join(', ');
    } else if (json['meal_type'] is String) {
      parsedMealType = json['meal_type'] as String;
    }

    final dietaryList = (json['dietary_patterns'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    final tagsList = (json['nutrition_tags'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return RecipeMatchItem(
      recipeId: json['recipe_id'] as int,
      name: json['name'] as String,
      servings: json['servings'] as int? ?? 1,
      cookTimeMinutes: json['cook_time_minutes'] as int? ?? 0,
      mealType: parsedMealType,
      difficulty: json['difficulty'] as String? ?? 'Easy',
      category: json['category'] as String?,
      dietaryPatterns: dietaryList,
      completeness: (json['completeness'] as num?)?.toDouble() ?? 0.0,
      totalCoreCount: json['total_core_count'] as int? ?? 0,
      matchedCoreCount: json['matched_core_count'] as int? ?? 0,
      matchedIngredients: matchedList
          .map((item) => MatchedIngredient.fromJson(item as Map<String, dynamic>))
          .toList(),
      missingIngredients: missingList
          .map((item) => MatchedIngredient.fromJson(item as Map<String, dynamic>))
          .toList(),
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      nutritionScore: (json['nutrition_score'] as num?)?.toDouble(),
      budgetScore: (json['budget_score'] as num?)?.toDouble(),
      missingCoreCost: (json['missing_core_cost'] as num?)?.toDouble(),
      nutritionTags: tagsList,
      explanation: json['explanation'] as String? ?? '',
    );
  }

  String get formattedCompleteness => '$matchedCoreCount/$totalCoreCount core ingredients';

  String get formattedCost {
    if (missingCoreCost == null) return 'Cost: Unavailable';
    if (missingCoreCost == 0.0) return 'All core ingredients in pantry';
    return 'Still need to buy: ₱${missingCoreCost!.toStringAsFixed(2)}';
  }
}

class RecipeMatchResponse {
  final List<RecipeMatchItem> recipes;
  final int totalMatches;
  final int excludedSafetyCount;
  final List<String> excludedSafetyReasons;

  const RecipeMatchResponse({
    required this.recipes,
    required this.totalMatches,
    this.excludedSafetyCount = 0,
    this.excludedSafetyReasons = const [],
  });

  factory RecipeMatchResponse.fromJson(Map<String, dynamic> json) {
    final list = json['recipes'] as List<dynamic>? ?? [];
    final reasonsList = (json['excluded_safety_reasons'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    return RecipeMatchResponse(
      recipes: list
          .map((item) => RecipeMatchItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalMatches: json['total_matches'] as int? ?? list.length,
      excludedSafetyCount: json['excluded_safety_count'] as int? ?? 0,
      excludedSafetyReasons: reasonsList,
    );
  }
}
