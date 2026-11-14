class SubstituteOption {
  final int substituteIngredientId;
  final String name;
  final double? quantity;
  final String? unit;

  const SubstituteOption({
    required this.substituteIngredientId,
    required this.name,
    this.quantity,
    this.unit,
  });

  factory SubstituteOption.fromJson(Map<String, dynamic> json) {
    return SubstituteOption(
      substituteIngredientId: json['substitute_ingredient_id'] as int,
      name: json['name'] as String,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
    );
  }

  String get displayQuantity {
    if (quantity == null) return '';
    final qtyStr = quantity! % 1 == 0
        ? quantity!.toInt().toString()
        : quantity!.toStringAsFixed(1);
    return unit != null && unit!.isNotEmpty ? '$qtyStr ${unit!.toLowerCase()}' : qtyStr;
  }
}

class AdaptedIngredientItem {
  final int recipeIngredientId;
  final int ingredientId;
  final String name;
  final double? quantity;
  final String? unit;
  final bool isCoreIngredient;
  final String status; // 'AVAILABLE', 'SUBSTITUTED', 'MISSING'
  final double? estimatedCost;
  final SubstituteOption? selectedSubstitute;
  final List<SubstituteOption> possibleSubstitutes;

  const AdaptedIngredientItem({
    required this.recipeIngredientId,
    required this.ingredientId,
    required this.name,
    this.quantity,
    this.unit,
    required this.isCoreIngredient,
    required this.status,
    this.estimatedCost,
    this.selectedSubstitute,
    this.possibleSubstitutes = const [],
  });

  factory AdaptedIngredientItem.fromJson(Map<String, dynamic> json) {
    final subData = json['selected_substitute'] as Map<String, dynamic>?;
    final possList = json['possible_substitutes'] as List<dynamic>? ?? [];

    return AdaptedIngredientItem(
      recipeIngredientId: json['recipe_ingredient_id'] as int,
      ingredientId: json['ingredient_id'] as int,
      name: json['name'] as String,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      isCoreIngredient: json['is_core_ingredient'] as bool? ?? true,
      status: json['status'] as String? ?? 'AVAILABLE',
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble(),
      selectedSubstitute: subData != null ? SubstituteOption.fromJson(subData) : null,
      possibleSubstitutes: possList
          .map((item) => SubstituteOption.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  String get displayQuantity {
    if (quantity == null) return '';
    final qtyStr = quantity! % 1 == 0
        ? quantity!.toInt().toString()
        : quantity!.toStringAsFixed(1);
    return unit != null && unit!.isNotEmpty ? '$qtyStr ${unit!.toLowerCase()}' : qtyStr;
  }
}

class RecipeVideo {
  final String videoUrl;
  final String youtubeVideoId;
  final String? channelName;
  final String? videoTitle;
  final String? thumbnailUrl;

  const RecipeVideo({
    required this.videoUrl,
    required this.youtubeVideoId,
    this.channelName,
    this.videoTitle,
    this.thumbnailUrl,
  });

  factory RecipeVideo.fromJson(Map<String, dynamic> json) {
    return RecipeVideo(
      videoUrl: json['video_url'] as String,
      youtubeVideoId: json['youtube_video_id'] as String,
      channelName: json['channel_name'] as String?,
      videoTitle: json['video_title'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
    );
  }
}

class RecipeDetail {
  final int recipeId;
  final String name;
  final String? description;
  final int baseServings;
  final int desiredServings;
  final int cookTimeMinutes;
  final String difficulty;
  final String mealType;
  final List<AdaptedIngredientItem> availableIngredients;
  final List<AdaptedIngredientItem> missingCoreIngredients;
  final List<AdaptedIngredientItem> missingOptionalIngredients;
  final List<String> allergens;
  final Map<String, List<String>> allergenSources;
  final bool isAllergenVerified;
  final List<String> dietaryPatterns;
  final double? calories;
  final double? proteinG;
  final double? fatG;
  final double? carbohydratesG;
  final List<String> nutritionTags;
  final double? missingCost;
  final double? totalDishCost;
  final List<String>? instructions;
  final RecipeVideo? video;

  const RecipeDetail({
    required this.recipeId,
    required this.name,
    this.description,
    required this.baseServings,
    required this.desiredServings,
    required this.cookTimeMinutes,
    required this.difficulty,
    required this.mealType,
    required this.availableIngredients,
    required this.missingCoreIngredients,
    required this.missingOptionalIngredients,
    this.allergens = const [],
    this.allergenSources = const {},
    this.isAllergenVerified = true,
    this.dietaryPatterns = const [],
    this.calories,
    this.proteinG,
    this.fatG,
    this.carbohydratesG,
    this.nutritionTags = const [],
    this.missingCost,
    this.totalDishCost,
    this.instructions,
    this.video,
  });

  factory RecipeDetail.fromJson(Map<String, dynamic> json) {
    final availList = json['available_ingredients'] as List<dynamic>? ?? [];
    final missCoreList = json['missing_core_ingredients'] as List<dynamic>? ?? [];
    final missOptList = json['missing_optional_ingredients'] as List<dynamic>? ?? [];

    final allergensList = (json['allergens'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    final rawSources = json['allergen_sources'] as Map<String, dynamic>? ?? {};
    final parsedSources = <String, List<String>>{};
    rawSources.forEach((key, value) {
      if (value is List) {
        parsedSources[key] = value.map((e) => e.toString()).toList();
      }
    });

    final isVerified = json['is_allergen_verified'] as bool? ?? true;

    final dietList = (json['dietary_patterns'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    final tagsList = (json['nutrition_tags'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    final instrList = (json['instructions'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList();

    final videoData = json['video'] as Map<String, dynamic>?;

    String parsedMeal = 'General';
    if (json['meal_type'] is List) {
      parsedMeal = (json['meal_type'] as List).join(', ');
    } else if (json['meal_type'] is String) {
      parsedMeal = json['meal_type'] as String;
    }

    return RecipeDetail(
      recipeId: json['recipe_id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      baseServings: json['base_servings'] as int? ?? 1,
      desiredServings: json['desired_servings'] as int? ?? 1,
      cookTimeMinutes: json['cook_time_minutes'] as int? ?? 0,
      difficulty: json['difficulty'] as String? ?? 'Easy',
      mealType: parsedMeal,
      availableIngredients: availList
          .map((item) => AdaptedIngredientItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      missingCoreIngredients: missCoreList
          .map((item) => AdaptedIngredientItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      missingOptionalIngredients: missOptList
          .map((item) => AdaptedIngredientItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      allergens: allergensList,
      allergenSources: parsedSources,
      isAllergenVerified: isVerified,
      dietaryPatterns: dietList,
      calories: (json['calories'] as num?)?.toDouble(),
      proteinG: (json['protein_g'] as num?)?.toDouble(),
      fatG: (json['fat_g'] as num?)?.toDouble(),
      carbohydratesG: (json['carbohydrates_g'] as num?)?.toDouble(),
      nutritionTags: tagsList,
      missingCost: (json['missing_cost'] as num?)?.toDouble(),
      totalDishCost: (json['total_dish_cost'] as num?)?.toDouble(),
      instructions: instrList,
      video: videoData != null ? RecipeVideo.fromJson(videoData) : null,
    );
  }
}
