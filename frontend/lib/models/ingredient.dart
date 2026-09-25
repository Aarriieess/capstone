class Ingredient {
  final int ingredientId;
  final String name;

  const Ingredient({required this.ingredientId, required this.name});

  factory Ingredient.fromJson(Map<String, dynamic> json) {
    return Ingredient(
      ingredientId: json['ingredient_id'] as int,
      name: json['name'] as String
    );
  }
}