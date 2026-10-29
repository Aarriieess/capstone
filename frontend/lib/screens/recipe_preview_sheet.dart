import 'package:flutter/material.dart';

import '../models/recipe_detail.dart';
import '../services/recipe_service.dart';
import 'cooking_screen.dart';

class RecipePreviewSheet extends StatefulWidget {
  final int recipeId;
  final List<int> confirmedIngredientIds;
  final RecipeService? recipeService;

  const RecipePreviewSheet({
    super.key,
    required this.recipeId,
    required this.confirmedIngredientIds,
    this.recipeService,
  });

  static Future<void> show(
    BuildContext context, {
    required int recipeId,
    required List<int> confirmedIngredientIds,
    RecipeService? recipeService,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.85,
        child: RecipePreviewSheet(
          recipeId: recipeId,
          confirmedIngredientIds: confirmedIngredientIds,
          recipeService: recipeService,
        ),
      ),
    );
  }

  @override
  State<RecipePreviewSheet> createState() => _RecipePreviewSheetState();
}

class _RecipePreviewSheetState extends State<RecipePreviewSheet> {
  late final RecipeService _recipeService;
  RecipeDetail? _detail;
  bool _isLoading = true;
  bool _isAdapting = false;
  String? _errorMessage;

  int _currentServings = 4;
  // Map of recipe_ingredient_id -> substitute_ingredient_id (or null if buying)
  final Map<int, int?> _chosenSubstitutions = {};

  @override
  void initState() {
    super.initState();
    _recipeService = widget.recipeService ?? RecipeService();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await _recipeService.getRecipeDetails(
        widget.recipeId,
        ingredientIds: widget.confirmedIngredientIds,
      );
      if (mounted) {
        setState(() {
          _detail = detail;
          _currentServings = detail.desiredServings;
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

  Future<void> _applyAdaptation({int? newServings}) async {
    final targetServings = newServings ?? _currentServings;
    if (targetServings < 1 || targetServings > 30) return;

    setState(() {
      _isAdapting = true;
      _currentServings = targetServings;
    });

    // Build map of actual chosen substitutions
    final Map<int, int> activeSubs = {};
    _chosenSubstitutions.forEach((riId, subId) {
      if (subId != null) {
        activeSubs[riId] = subId;
      }
    });

    try {
      final updated = await _recipeService.adaptRecipe(
        widget.recipeId,
        ingredientIds: widget.confirmedIngredientIds,
        desiredServings: targetServings,
        substitutions: activeSubs,
        finalLetsCook: false,
      );

      if (mounted) {
        setState(() {
          _detail = updated;
          _isAdapting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAdapting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update: ${e.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _onLetsCookPressed() async {
    if (_detail == null) return;

    final itemsToBuy = _detail!.missingCoreIngredients
        .where((i) => _chosenSubstitutions[i.recipeIngredientId] == null)
        .map((i) => i.name)
        .toList();

    final substitutedItems = <String>[];
    _chosenSubstitutions.forEach((riId, subId) {
      if (subId != null) {
        final ri = _detail!.missingCoreIngredients.firstWhere(
          (i) => i.recipeIngredientId == riId,
          orElse: () => _detail!.availableIngredients.firstWhere((i) => i.recipeIngredientId == riId),
        );
        final subName = ri.possibleSubstitutes.firstWhere((s) => s.substituteIngredientId == subId).name;
        substitutedItems.add('$subName (replaces ${ri.name})');
      }
    });

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Let's Cook ${_detail!.name}!"),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Summary of your choices:',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text('• Servings: $_currentServings'),
              if (itemsToBuy.isNotEmpty)
                Text('• Items to buy (${itemsToBuy.length}): ${itemsToBuy.join(', ')}')
              else
                const Text('• Items to buy: None (all available or substituted)'),
              if (substitutedItems.isNotEmpty)
                Text('• Substitutions: ${substitutedItems.join(', ')}'),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.errorContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(ctx).colorScheme.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 20, color: Theme.of(ctx).colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Once you start cooking, you cannot return to the recommendations list.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(ctx).colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Go Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm & Cook'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Trigger final let's cook endpoint call
    setState(() => _isAdapting = true);
    try {
      final Map<int, int> activeSubs = {};
      _chosenSubstitutions.forEach((riId, subId) {
        if (subId != null) activeSubs[riId] = subId;
      });

      final finalRecipe = await _recipeService.adaptRecipe(
        widget.recipeId,
        ingredientIds: widget.confirmedIngredientIds,
        desiredServings: _currentServings,
        substitutions: activeSubs,
        finalLetsCook: true,
      );

      if (mounted) {
        // Pop the modal sheet first
        Navigator.of(context).pop();

        // Push CookingScreen and replace the navigation stack to prevent going back to recommendations
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (ctx) => CookingScreen(recipe: finalRecipe),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAdapting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start cooking: ${e.toString().replaceFirst('Exception: ', '')}')),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, -2)),
        ],
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Main Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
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
                                onPressed: _fetchDetails,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Stack(
                        children: [
                          ListView(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 90),
                            children: [
                              _buildHeader(theme),
                              const SizedBox(height: 16),
                              _buildServingsStepper(theme),
                              const SizedBox(height: 16),
                              _buildCostBanner(theme),
                              const SizedBox(height: 16),
                              _buildNutritionCard(theme),
                              const SizedBox(height: 16),
                              _buildDietaryAndAllergens(theme),
                              const SizedBox(height: 20),
                              _buildIngredientsList(theme),
                            ],
                          ),
                          if (_isAdapting)
                            Container(
                              color: Colors.black12,
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                        ],
                      ),
          ),

          // Bottom Action Bar
          if (_detail != null) _buildBottomBar(theme),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final detail = _detail!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    detail.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (detail.description != null && detail.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      detail.description!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            Chip(
              avatar: const Icon(Icons.timer_outlined, size: 16),
              label: Text('${detail.cookTimeMinutes} mins'),
              visualDensity: VisualDensity.compact,
            ),
            Chip(
              avatar: const Icon(Icons.speed_outlined, size: 16),
              label: Text(detail.difficulty),
              visualDensity: VisualDensity.compact,
            ),
            Chip(
              avatar: const Icon(Icons.restaurant_outlined, size: 16),
              label: Text(detail.mealType),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildServingsStepper(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Servings',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                'Base: ${_detail!.baseServings} servings',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          Row(
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.remove),
                onPressed: _currentServings > 1 ? () => _applyAdaptation(newServings: _currentServings - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '$_currentServings',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add),
                onPressed: _currentServings < 20 ? () => _applyAdaptation(newServings: _currentServings + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCostBanner(ThemeData theme) {
    final detail = _detail!;
    final missingCostStr = detail.missingCost != null ? '₱${detail.missingCost!.toStringAsFixed(2)}' : 'Unavailable';
    final totalCostStr = detail.totalDishCost != null ? '₱${detail.totalDishCost!.toStringAsFixed(2)}' : 'Unavailable';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.primaryContainer),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(
            children: [
              Text(
                'Missing Core Cost',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                missingCostStr,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: detail.missingCost == 0.0 ? Colors.green.shade800 : theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          Container(width: 1, height: 32, color: theme.colorScheme.outlineVariant),
          Column(
            children: [
              Text(
                'Total Dish Cost',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                totalCostStr,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionCard(ThemeData theme) {
    final detail = _detail!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Nutrition (per serving)',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (detail.calories != null)
                Text(
                  '${detail.calories!.toStringAsFixed(0)} kcal',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMacroItem('Protein', detail.proteinG != null ? '${detail.proteinG!.toStringAsFixed(1)}g' : '--', theme),
              _buildMacroItem('Carbs', detail.carbohydratesG != null ? '${detail.carbohydratesG!.toStringAsFixed(1)}g' : '--', theme),
              _buildMacroItem('Fat', detail.fatG != null ? '${detail.fatG!.toStringAsFixed(1)}g' : '--', theme),
            ],
          ),
          if (detail.nutritionTags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: detail.nutritionTags.map((tag) {
                return Chip(
                  label: Text(tag),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: theme.colorScheme.secondaryContainer.withValues(alpha: 0.4),
                  labelStyle: TextStyle(fontSize: 11, color: theme.colorScheme.onSecondaryContainer),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMacroItem(String label, String value, ThemeData theme) {
    return Column(
      children: [
        Text(value, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }

  Widget _buildDietaryAndAllergens(ThemeData theme) {
    final detail = _detail!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail.dietaryPatterns.isNotEmpty) ...[
          Text('Dietary Patterns', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: _getDisplayDietaryPatterns(detail.dietaryPatterns).map((pat) {
              return ActionChip(
                avatar: const Icon(Icons.info_outline, size: 14),
                label: Text(pat),
                onPressed: () => _showDietaryExplanation(pat),
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
          const SizedBox(height: 4),
          Text(
            'Based on listed ingredients.',
            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 12),
        ],
        if (detail.allergens.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: theme.colorScheme.error),
              const SizedBox(width: 4),
              Text(
                'Allergens Detected: ${detail.allergens.join(", ")}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ),
          Text(
            'Always check commercial product labels for cross-contamination.',
            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant, fontStyle: FontStyle.italic),
          ),
        ],
      ],
    );
  }

  Widget _buildIngredientsList(ThemeData theme) {
    final detail = _detail!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Missing Core Ingredients Group (with Buy or Substitute picker)
        Text(
          'Missing Core Ingredients (${detail.missingCoreIngredients.length})',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.orange.shade800),
        ),
        const SizedBox(height: 6),
        if (detail.missingCoreIngredients.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text('All core ingredients available or substituted!'),
          )
        else
          ...detail.missingCoreIngredients.map((item) => _buildMissingCoreRow(item, theme)),

        const SizedBox(height: 16),

        // 2. Missing Optional Ingredients Group (Missing Non-Core)
        if (detail.missingOptionalIngredients.isNotEmpty) ...[
          Text(
            'Optional Ingredients (${detail.missingOptionalIngredients.length})',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 6),
          ...detail.missingOptionalIngredients.map((item) => _buildIngredientRow(item, theme, isAvailable: false)),
          const SizedBox(height: 16),
        ],

        // 3. Available in Pantry Group
        Text(
          'Available in Pantry (${detail.availableIngredients.length})',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: Colors.green.shade800),
        ),
        const SizedBox(height: 6),
        ...detail.availableIngredients.map(
          (item) => item.status == 'SUBSTITUTED'
              ? _buildMissingCoreRow(item, theme)
              : _buildIngredientRow(item, theme, isAvailable: true),
        ),
      ],
    );
  }

  Widget _buildIngredientRow(AdaptedIngredientItem item, ThemeData theme, {required bool isAvailable}) {
    final showOptionalTag = !item.isCoreIngredient;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isAvailable ? Icons.check_circle : (showOptionalTag ? Icons.help_outline : Icons.remove_circle_outline),
            size: 16,
            color: isAvailable ? Colors.green : (showOptionalTag ? theme.colorScheme.outline : Colors.orange),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.status == 'SUBSTITUTED' && item.selectedSubstitute != null
                  ? '${item.selectedSubstitute!.name} (substituting ${item.name})'
                  : item.name,
              style: TextStyle(fontWeight: isAvailable ? FontWeight.w500 : FontWeight.normal),
            ),
          ),
          if (showOptionalTag)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text('Optional', style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant)),
            ),
          Text(
            item.status == 'SUBSTITUTED' && item.selectedSubstitute != null
                ? item.selectedSubstitute!.displayQuantity
                : item.displayQuantity,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMissingCoreRow(AdaptedIngredientItem item, ThemeData theme) {
    final currentChoice = _chosenSubstitutions[item.recipeIngredientId];
    final hasSubs = item.possibleSubstitutes.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  item.status == 'SUBSTITUTED' && item.selectedSubstitute != null
                      ? '${item.selectedSubstitute!.name} (substituting ${item.name})'
                      : item.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                item.status == 'SUBSTITUTED' && item.selectedSubstitute != null
                    ? item.selectedSubstitute!.displayQuantity
                    : item.displayQuantity,
                style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Buy Option
              ChoiceChip(
                label: const Text('Buy'),
                selected: currentChoice == null,
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _chosenSubstitutions[item.recipeIngredientId] = null;
                    });
                    _applyAdaptation();
                  }
                },
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 8),

              // Substitute Options Dropdown/Chips
              if (hasSubs)
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    key: ValueKey('sub_${item.recipeIngredientId}_$currentChoice'),
                    initialValue: currentChoice,
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    hint: const Text('Or Substitute with...'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Buy Original'),
                      ),
                      ...item.possibleSubstitutes.map((sub) {
                        return DropdownMenuItem<int?>(
                          value: sub.substituteIngredientId,
                          child: Text('${sub.name} (${sub.displayQuantity})'),
                        );
                      }),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _chosenSubstitutions[item.recipeIngredientId] = val;
                      });
                      _applyAdaptation();
                    },
                  ),
                )
              else
                Text(
                  'No substitutes available',
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.outline, fontStyle: FontStyle.italic),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: _onLetsCookPressed,
            icon: const Icon(Icons.soup_kitchen_outlined),
            label: const Text("Let's Cook"),
          ),
        ),
      ),
    );
  }
}
