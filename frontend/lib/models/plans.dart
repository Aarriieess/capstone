class MarketListItemModel {
  final int marketItemId;
  final int planId;
  final int recipeId;
  final String recipeName;
  final int ingredientId;
  final String ingredientName;
  final double? neededQuantity;
  final String? neededUnit;
  final String? packageSummary;
  final String? priceSource;
  final String? priceDate;
  final double? estimatedCost;
  final bool isChecked;

  const MarketListItemModel({
    required this.marketItemId,
    required this.planId,
    required this.recipeId,
    required this.recipeName,
    required this.ingredientId,
    required this.ingredientName,
    this.neededQuantity,
    this.neededUnit,
    this.packageSummary,
    this.priceSource,
    this.priceDate,
    this.estimatedCost,
    this.isChecked = false,
  });

  factory MarketListItemModel.fromJson(Map<String, dynamic> json) {
    return MarketListItemModel(
      marketItemId: json['market_item_id'] as int,
      planId: json['plan_id'] as int,
      recipeId: json['recipe_id'] as int,
      recipeName: json['recipe_name'] as String,
      ingredientId: json['ingredient_id'] as int,
      ingredientName: json['ingredient_name'] as String,
      neededQuantity: (json['needed_quantity'] as num?)?.toDouble(),
      neededUnit: json['needed_unit'] as String?,
      packageSummary: json['package_summary'] as String?,
      priceSource: json['price_source'] as String?,
      priceDate: json['price_date'] as String?,
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble(),
      isChecked: json['is_checked'] as bool? ?? false,
    );
  }

  MarketListItemModel copyWith({bool? isChecked}) {
    return MarketListItemModel(
      marketItemId: marketItemId,
      planId: planId,
      recipeId: recipeId,
      recipeName: recipeName,
      ingredientId: ingredientId,
      ingredientName: ingredientName,
      neededQuantity: neededQuantity,
      neededUnit: neededUnit,
      packageSummary: packageSummary,
      priceSource: priceSource,
      priceDate: priceDate,
      estimatedCost: estimatedCost,
      isChecked: isChecked ?? this.isChecked,
    );
  }
}

class UserRecipePlanModel {
  final int planId;
  final int recipeId;
  final String recipeName;
  final String? imageUrl;
  final String status; // 'SAVED', 'IN_PROGRESS', 'COMPLETED'
  final int desiredServings;
  final Map<String, int> selectedSubstitutions;
  final double? estimatedCost;
  final DateTime createdAt;
  final DateTime? completedAt;
  final List<MarketListItemModel> marketItems;

  const UserRecipePlanModel({
    required this.planId,
    required this.recipeId,
    required this.recipeName,
    this.imageUrl,
    required this.status,
    required this.desiredServings,
    this.selectedSubstitutions = const {},
    this.estimatedCost,
    required this.createdAt,
    this.completedAt,
    this.marketItems = const [],
  });

  factory UserRecipePlanModel.fromJson(Map<String, dynamic> json) {
    final rawSubs = json['selected_substitutions'] as Map<String, dynamic>? ?? {};
    final subs = <String, int>{};
    rawSubs.forEach((k, v) {
      subs[k] = (v as num).toInt();
    });
    final items = (json['market_items'] as List<dynamic>? ?? [])
        .map((e) => MarketListItemModel.fromJson(e as Map<String, dynamic>))
        .toList();

    return UserRecipePlanModel(
      planId: json['plan_id'] as int,
      recipeId: json['recipe_id'] as int,
      recipeName: json['recipe_name'] as String,
      imageUrl: json['image_url'] as String?,
      status: json['status'] as String,
      desiredServings: json['desired_servings'] as int? ?? 1,
      selectedSubstitutions: subs,
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      marketItems: items,
    );
  }
}

