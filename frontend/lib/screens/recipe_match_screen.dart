import 'package:flutter/material.dart';

import '../models/recipe_match.dart';
import '../services/recipe_service.dart';
import 'recipe_preview_sheet.dart';

class RecipeMatchScreen extends StatefulWidget {
  final List<int> ingredientIds;
  final List<String> confirmedIngredientNames;
  final RecipeService? recipeService;

  const RecipeMatchScreen({
    super.key,
    required this.ingredientIds,
    this.confirmedIngredientNames = const [],
    this.recipeService,
  });

  @override
  State<RecipeMatchScreen> createState() => _RecipeMatchScreenState();
}

class _RecipeMatchScreenState extends State<RecipeMatchScreen> {
  late final RecipeService _recipeService;
  final TextEditingController _budgetController = TextEditingController();

  RecipeMatchResponse? _response;
  bool _isLoading = true;
  String? _errorMessage;

  // Filters
  String _selectedCategory = 'ALL';
  String _selectedMealType = 'ALL';
  String _selectedNutrition = 'ALL';
  double? _currentBudget;

  final List<String> _categories = [
    'ALL',
    'CHICKEN',
    'PORK',
    'BEEF',
    'SEAFOOD',
    'VEGETABLE',
    'NOODLES',
  ];

  final List<String> _mealTypes = [
    'ALL',
    'BREAKFAST',
    'LUNCH',
    'DINNER',
    'MERIENDA',
  ];

  final List<String> _nutritionGoals = [
    'ALL',
    'High Protein',
    'Low Sodium',
    'Low Fat',
    'Low Sugar',
    'Low Carb',
    'High Fiber',
    'Low Calorie',
  ];

  @override
  void initState() {
    super.initState();
    _recipeService = widget.recipeService ?? RecipeService();
    _loadMatches();
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _loadMatches({double? budget}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentBudget = budget;
    });

    try {
      final response = await _recipeService.matchRecipes(
        widget.ingredientIds,
        budget: budget,
      );
      if (mounted) {
        setState(() {
          _response = response;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _applyBudgetFilter() {
    final text = _budgetController.text.trim();
    if (text.isEmpty) {
      _loadMatches(budget: null);
    } else {
      final val = double.tryParse(text);
      if (val != null && val >= 0) {
        _loadMatches(budget: val);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid numeric budget amount.')),
        );
      }
    }
  }

  List<String> _getDisplayDietaryPatterns(List<String> patterns) {
    final hasVegan = patterns.any((p) => p.toUpperCase() == 'VEGAN');
    final hasVegetarian = patterns.any((p) => p.toUpperCase() == 'VEGETARIAN');
    if (hasVegan && hasVegetarian) {
      return patterns.where((p) => p.toUpperCase() != 'VEGETARIAN').toList();
    }
    return patterns;
  }

  void _showDietaryExplanation(String pattern) {
    final upper = pattern.toUpperCase();
    String explanation;
    if (upper == 'VEGETARIAN') {
      explanation =
          'No meat, poultry, fish, or shellfish in the listed ingredients or their substitutes. Check product labels, because brands vary.';
    } else if (upper == 'VEGAN') {
      explanation =
          'No animal products (meat, fish, egg, dairy, honey) in the listed ingredients or their substitutes. Check product labels, because brands vary.';
    } else if (upper == 'HALAL' || upper == 'HALAL-FRIENDLY') {
      explanation =
          'No pork or alcohol in the listed ingredients or their substitutes. This is based on the ingredients only. It is not a halal certification, and meat and other products must be sourced and certified as halal. Check product labels, because brands vary.';
    } else {
      explanation =
          'This recipe satisfies the $pattern dietary pattern based on listed ingredients and their substitutes. Check product labels, because brands vary.';
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.eco_outlined),
        title: Text(pattern),
        content: Text(explanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  List<RecipeMatchItem> get _filteredRecipes {
    if (_response == null) return [];

    return _response!.recipes.where((recipe) {
      // Category filter
      if (_selectedCategory != 'ALL') {
        if (recipe.category == null ||
            recipe.category!.toUpperCase() != _selectedCategory) {
          return false;
        }
      }

      // Meal type filter
      if (_selectedMealType != 'ALL') {
        if (!recipe.mealType.toUpperCase().contains(_selectedMealType)) {
          return false;
        }
      }

      // Nutrition filter
      if (_selectedNutrition != 'ALL') {
        if (!recipe.nutritionTags.any((t) => t.toLowerCase() == _selectedNutrition.toLowerCase())) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe Matches'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Pantry Ingredients summary bar
            if (widget.confirmedIngredientNames.isNotEmpty)
              _buildAvailableIngredientsBar(theme),

            // Budget input field
            _buildBudgetBar(theme),

            // Filter Chips (Category, Meal Type, Nutrition)
            _buildFilterChips(theme),

            const Divider(height: 1),

            // Recipe List
            Expanded(
              child: _buildBody(theme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableIngredientsBar(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Row(
        children: [
          Icon(Icons.inventory_2_outlined, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Your Pantry (${widget.confirmedIngredientNames.length}): ${widget.confirmedIngredientNames.join(", ")}',
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _budgetController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'Enter your budget (e.g. 150)',
                prefixText: '₱ ',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: _budgetController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _budgetController.clear();
                          _applyBudgetFilter();
                        },
                      )
                    : null,
              ),
              onSubmitted: (_) => _applyBudgetFilter(),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: _applyBudgetFilter,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(ThemeData theme) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          // Category Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedCategory,
            onSelected: (val) => setState(() => _selectedCategory = val),
            itemBuilder: (ctx) => _categories.map((c) => PopupMenuItem(value: c, child: Text(c))).toList(),
            child: Chip(
              avatar: const Icon(Icons.category_outlined, size: 14),
              label: Text(_selectedCategory == 'ALL' ? 'Category' : _selectedCategory),
              backgroundColor: _selectedCategory != 'ALL' ? theme.colorScheme.primaryContainer : null,
            ),
          ),
          const SizedBox(width: 8),

          // Meal Type Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedMealType,
            onSelected: (val) => setState(() => _selectedMealType = val),
            itemBuilder: (ctx) => _mealTypes.map((m) => PopupMenuItem(value: m, child: Text(m))).toList(),
            child: Chip(
              avatar: const Icon(Icons.restaurant_outlined, size: 14),
              label: Text(_selectedMealType == 'ALL' ? 'Meal' : _selectedMealType),
              backgroundColor: _selectedMealType != 'ALL' ? theme.colorScheme.primaryContainer : null,
            ),
          ),
          const SizedBox(width: 8),

          // Nutrition Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedNutrition,
            onSelected: (val) => setState(() => _selectedNutrition = val),
            itemBuilder: (ctx) => _nutritionGoals.map((g) => PopupMenuItem(value: g, child: Text(g))).toList(),
            child: Chip(
              avatar: const Icon(Icons.fitness_center_outlined, size: 14),
              label: Text(_selectedNutrition == 'ALL' ? 'Nutrition' : _selectedNutrition),
              backgroundColor: _selectedNutrition != 'ALL' ? theme.colorScheme.primaryContainer : null,
            ),
          ),

          if (_selectedCategory != 'ALL' || _selectedMealType != 'ALL' || _selectedNutrition != 'ALL') ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedCategory = 'ALL';
                  _selectedMealType = 'ALL';
                  _selectedNutrition = 'ALL';
                });
              },
              child: const Text('Reset Filters'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _loadMatches(budget: _currentBudget),
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    final recipes = _filteredRecipes;

    if (recipes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off_outlined, size: 48, color: theme.colorScheme.outline),
              const SizedBox(height: 12),
              Text(
                'No recipes match your criteria.',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Try adjusting your filters, increasing your budget, or adding more ingredients.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: recipes.length,
      itemBuilder: (context, index) {
        final recipe = recipes[index];
        return _buildRecipeCard(recipe, theme);
      },
    );
  }

  Widget _buildRecipeCard(RecipeMatchItem recipe, ThemeData theme) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          RecipePreviewSheet.show(
            context,
            recipeId: recipe.recipeId,
            confirmedIngredientIds: widget.ingredientIds,
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Recipe Title & Core Completeness Count
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          recipe.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${recipe.servings} base servings • ${recipe.cookTimeMinutes} mins • ${recipe.difficulty}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Core Completeness Badge (Spec: "4/7 core ingredients", NO match percentage)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: recipe.completeness == 1.0
                          ? Colors.green.shade50
                          : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: recipe.completeness == 1.0
                            ? Colors.green.shade300
                            : theme.colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          recipe.completeness == 1.0 ? Icons.check_circle : Icons.pie_chart_outline,
                          size: 14,
                          color: recipe.completeness == 1.0 ? Colors.green.shade800 : theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          recipe.formattedCompleteness,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: recipe.completeness == 1.0 ? Colors.green.shade800 : theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Estimated Base Servings Cost
              Text(
                recipe.formattedCost,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: recipe.missingCoreCost == 0.0
                      ? Colors.green.shade800
                      : theme.colorScheme.onSurface,
                ),
              ),

              // Recommendation Explanation string
              if (recipe.explanation.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  recipe.explanation,
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],

              const SizedBox(height: 10),

              // Dietary Patterns & Nutrition Tags chips
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ..._getDisplayDietaryPatterns(recipe.dietaryPatterns).map((diet) {
                    return ActionChip(
                      avatar: const Icon(Icons.eco_outlined, size: 12),
                      label: Text(diet),
                      onPressed: () => _showDietaryExplanation(diet),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      labelStyle: const TextStyle(fontSize: 11),
                    );
                  }),
                  ...recipe.nutritionTags.map((tag) {
                    return Chip(
                      label: Text(tag),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: theme.colorScheme.secondaryContainer.withValues(alpha: 0.4),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    );
                  }),
                ],
              ),

              const SizedBox(height: 8),

              // Bottom prompt
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Tap to preview & adapt',
                    style: TextStyle(fontSize: 11, color: theme.colorScheme.primary),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_ios, size: 11, color: theme.colorScheme.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
