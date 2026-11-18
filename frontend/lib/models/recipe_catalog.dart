class RecipeCatalogItem {
  final int recipeId;
  final String name;
  final String? description;
  final int servings;
  final int cookTimeMinutes;
  final List<String> mealType;
  final String category;
  final String difficulty;
  final List<String> dietaryPatterns;
  final List<String> nutritionTags;
  final double? calories;
  final double? estimatedCost;
  final String? imageUrl;
  final String? recommendationReason;

  const RecipeCatalogItem({
    required this.recipeId,
    required this.name,
    this.description,
    required this.servings,
    required this.cookTimeMinutes,
    this.mealType = const [],
    required this.category,
    required this.difficulty,
    this.dietaryPatterns = const [],
    this.nutritionTags = const [],
    this.calories,
    this.estimatedCost,
    this.imageUrl,
    this.recommendationReason,
  });

  factory RecipeCatalogItem.fromJson(Map<String, dynamic> json) {
    return RecipeCatalogItem(
      recipeId: json['recipe_id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      servings: json['servings'] as int? ?? 1,
      cookTimeMinutes: json['cook_time_minutes'] as int? ?? 0,
      mealType: (json['meal_type'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      category: json['category'] as String? ?? 'OTHER',
      difficulty: json['difficulty'] as String? ?? 'EASY',
      dietaryPatterns:
          (json['dietary_patterns'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      nutritionTags:
          (json['nutrition_tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      calories: (json['calories'] as num?)?.toDouble(),
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble(),
      imageUrl: json['image_url'] as String?,
      recommendationReason: json['recommendation_reason'] as String?,
    );
  }
}

class RecipeCatalogResponse {
  final List<RecipeCatalogItem> recipes;
  final int total;
  final int excludedSafetyCount;
  final List<String> excludedSafetyReasons;

  const RecipeCatalogResponse({
    required this.recipes,
    required this.total,
    this.excludedSafetyCount = 0,
    this.excludedSafetyReasons = const [],
  });

  factory RecipeCatalogResponse.fromJson(Map<String, dynamic> json) {
    final list = json['recipes'] as List<dynamic>? ?? [];
    return RecipeCatalogResponse(
      recipes: list
          .map((item) => RecipeCatalogItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: json['total'] as int? ?? list.length,
      excludedSafetyCount: json['excluded_safety_count'] as int? ?? 0,
      excludedSafetyReasons: (json['excluded_safety_reasons'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

