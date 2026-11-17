class Ingredient {
  final int ingredientId;
  final String name;
  final String? category;

  const Ingredient({required this.ingredientId, required this.name, this.category});

  factory Ingredient.fromJson(Map<String, dynamic> json) {
    return Ingredient(
      ingredientId: json['ingredient_id'] as int,
      name: json['name'] as String,
      category: json['category'] as String?,
    );
  }
}