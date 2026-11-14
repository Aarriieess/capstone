import 'package:flutter/material.dart';

import '../models/recipe_match.dart';
import '../services/recipe_service.dart';
import 'cooking_screen.dart';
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
      if (_response == null) {
        _errorMessage = null;
      }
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
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        final errorText = e.toString().replaceFirst('Exception: ', '');
        setState(() {
          _isLoading = false;
          if (_response == null) {
            _errorMessage = errorText;
          }
        });
        if (_response != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorText)),
          );
        }
      }
    }
  }

  void _applyBudgetFilter() {
    final text = _budgetController.text.trim();
    if (text.isEmpty) {
      _loadMatches(budget: null);
    } else {
      final val = double.tryParse(text);
      if (val != null && val > 0) {
        _loadMatches(budget: val);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              val != null && val <= 0
                  ? 'Budget must be greater than 0.'
                  : 'Please enter a valid numeric budget amount.',
            ),
          ),
        );
      }
    }
  }

  String _formatTitleCase(String input) {
    if (input.trim().isEmpty) return input;
    return input
        .split(',')
        .map((part) {
          final w = part.trim();
          if (w.isEmpty) return '';
          return w[0].toUpperCase() + w.substring(1).toLowerCase();
        })
        .where((s) => s.isNotEmpty)
        .join(', ');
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pantry Ingredients summary bar
            if (widget.confirmedIngredientNames.isNotEmpty) ...[
              _buildAvailableIngredientsBar(theme),
              const Divider(height: 1),
            ],

            // Budget input field
            _buildBudgetBar(theme),

            // Filter Chips (Reset, Category, Meal Type, Nutrition)
            _buildFilterChips(theme),

            const Divider(height: 1),

            if (_response != null && _response!.excludedSafetyCount > 0)
              _buildSafetyShieldBanner(theme),

            // Section Header: RECIPE MATCHES
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'RECIPE MATCHES',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),

            // Recipe List
            Expanded(
              child: _buildBody(theme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSafetyShieldBanner(ThemeData theme) {
    final count = _response!.excludedSafetyCount;
    final reasons = _response!.excludedSafetyReasons;
    final label = count == 1 ? '1 recipe hidden' : '$count recipes hidden';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          leading: Icon(
            Icons.verified_user_outlined,
            size: 20,
            color: theme.colorScheme.primary,
          ),
          title: Text(
            'Safety Shield Active • $label',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
          children: reasons.map((reason) {
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      reason,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildAvailableIngredientsBar(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'YOUR PANTRY (${widget.confirmedIngredientNames.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: theme.colorScheme.primary,
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Edit Pantry'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.confirmedIngredientNames.join('   •   '),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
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
              minimumSize: const Size(64, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(ThemeData theme) {
    final hasActiveFilter =
        _selectedCategory != 'ALL' || _selectedMealType != 'ALL' || _selectedNutrition != 'ALL';

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          if (hasActiveFilter) ...[
            ActionChip(
              avatar: Icon(Icons.refresh, size: 15, color: theme.colorScheme.error),
              label: Text(
                'Reset',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.error,
                ),
              ),
              onPressed: () {
                setState(() {
                  _selectedCategory = 'ALL';
                  _selectedMealType = 'ALL';
                  _selectedNutrition = 'ALL';
                });
              },
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 8),
          ],

          // Category Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedCategory,
            onSelected: (val) => setState(() => _selectedCategory = val),
            itemBuilder: (ctx) => _categories.map((c) => PopupMenuItem(value: c, child: Text(c))).toList(),
            child: Chip(
              label: Text(_selectedCategory == 'ALL' ? 'Category ▼' : '$_selectedCategory ▼'),
              backgroundColor: _selectedCategory != 'ALL' ? theme.colorScheme.primaryContainer : null,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 8),

          // Meal Type Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedMealType,
            onSelected: (val) => setState(() => _selectedMealType = val),
            itemBuilder: (ctx) => _mealTypes.map((m) => PopupMenuItem(value: m, child: Text(m))).toList(),
            child: Chip(
              label: Text(_selectedMealType == 'ALL' ? 'Meal ▼' : '$_selectedMealType ▼'),
              backgroundColor: _selectedMealType != 'ALL' ? theme.colorScheme.primaryContainer : null,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 8),

          // Nutrition Dropdown Filter
          PopupMenuButton<String>(
            initialValue: _selectedNutrition,
            onSelected: (val) => setState(() => _selectedNutrition = val),
            itemBuilder: (ctx) => _nutritionGoals.map((g) => PopupMenuItem(value: g, child: Text(g))).toList(),
            child: Chip(
              label: Text(_selectedNutrition == 'ALL' ? 'Nutrition ▼' : '$_selectedNutrition ▼'),
              backgroundColor: _selectedNutrition != 'ALL' ? theme.colorScheme.primaryContainer : null,
              visualDensity: VisualDensity.compact,
            ),
          ),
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: recipes.length,
      itemBuilder: (context, index) {
        final recipe = recipes[index];
        return _buildRecipeCard(recipe, theme);
      },
    );
  }

  Widget _buildRecipeCard(RecipeMatchItem recipe, ThemeData theme) {
    final formattedMeal = _formatTitleCase(recipe.mealType);
    final formattedDifficulty = _formatTitleCase(recipe.difficulty);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          final finalRecipe = await RecipePreviewSheet.show(
            context,
            recipeId: recipe.recipeId,
            confirmedIngredientIds: widget.ingredientIds,
            recipeService: _recipeService,
          );
          if (finalRecipe != null && mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => CookingScreen(recipe: finalRecipe),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Recipe Title & Compact Core Count Badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      recipe.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: recipe.completeness == 1.0
                          ? Colors.green.shade50
                          : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: recipe.completeness == 1.0
                            ? Colors.green.shade300
                            : theme.colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      recipe.formattedCompleteness,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: recipe.completeness == 1.0
                            ? Colors.green.shade800
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Row 2: Full-Width Metadata Line (Meal Type • Difficulty • Cook Time • Base Servings)
              Text(
                '$formattedMeal  •  $formattedDifficulty  •  ${recipe.cookTimeMinutes} min  •  ${recipe.servings} servings',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 12),

              // Estimated Base Servings Cost ("Still need to buy: ₱15.00" or "All core ingredients in pantry")
              Text(
                recipe.formattedCost,
                style: theme.textTheme.bodyMedium?.copyWith(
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
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Bottom Row: Dietary Patterns, Nutrition Tags & "Preview >"
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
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
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.primary),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
