import 'package:flutter/material.dart';

import '../models/recipe_detail.dart';
import '../services/plans_service.dart';
import '../services/recipe_service.dart';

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

  static Future<RecipeDetail?> show(
    BuildContext context, {
    required int recipeId,
    required List<int> confirmedIngredientIds,
    RecipeService? recipeService,
  }) {
    return showModalBottomSheet<RecipeDetail>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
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
  String? _toastMessage;
  bool _toastIsError = false;

  int _currentServings = 4;
  // Map of recipe_ingredient_id -> substitute_ingredient_id (or null if buying)
  final Map<int, int?> _chosenSubstitutions = {};
  // Set of ingredient_ids checked off as "in pantry" in this preview sheet
  final Set<int> _checkedIngredientIds = {};

  @override
  void initState() {
    super.initState();
    _recipeService = widget.recipeService ?? RecipeService();
    _checkedIngredientIds.addAll(widget.confirmedIngredientIds);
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
        ingredientIds: _checkedIngredientIds.toList(),
      );
      if (mounted) {
        setState(() {
          _detail = detail;
          _currentServings = detail.desiredServings;
          for (final item in detail.availableIngredients) {
            if (item.status == 'AVAILABLE') {
              _checkedIngredientIds.add(item.ingredientId);
            }
          }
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
        ingredientIds: _checkedIngredientIds.toList(),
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

  List<AdaptedIngredientItem> _getAllIngredients(RecipeDetail detail) {
    final all = <AdaptedIngredientItem>[
      ...detail.availableIngredients,
      ...detail.missingCoreIngredients,
      ...detail.missingOptionalIngredients,
    ];
    all.sort((a, b) {
      if (a.isCoreIngredient != b.isCoreIngredient) {
        return a.isCoreIngredient ? -1 : 1;
      }
      return a.recipeIngredientId.compareTo(b.recipeIngredientId);
    });
    return all;
  }

  bool _isItemSubstituted(AdaptedIngredientItem item) {
    return item.status == 'SUBSTITUTED' || _chosenSubstitutions[item.recipeIngredientId] != null;
  }

  bool _isItemChecked(AdaptedIngredientItem item) {
    return _checkedIngredientIds.contains(item.ingredientId) || _isItemSubstituted(item);
  }

  double? _computeRealtimeMissingCost(RecipeDetail detail) {
    if (detail.missingCost == null) return null;
    double cost = detail.missingCost!;

    // Deduct any originally missing core ingredient that the user checked off locally
    for (final item in detail.missingCoreIngredients) {
      if (_checkedIngredientIds.contains(item.ingredientId) && item.estimatedCost != null) {
        cost -= item.estimatedCost!;
      }
    }

    // Add any originally available core ingredient that the user unchecked locally
    for (final item in detail.availableIngredients) {
      if (item.isCoreIngredient &&
          item.status == 'AVAILABLE' &&
          !_checkedIngredientIds.contains(item.ingredientId) &&
          _chosenSubstitutions[item.recipeIngredientId] == null &&
          item.estimatedCost != null) {
        cost += item.estimatedCost!;
      }
    }

    return cost < 0.0 ? 0.0 : cost;
  }

  Future<void> _onLetsCookPressed() async {
    if (_detail == null) return;

    final allItems = _getAllIngredients(_detail!);
    final itemsToBuy = allItems
        .where((i) => i.isCoreIngredient && !_isItemChecked(i))
        .map((i) => i.name)
        .toList();

    final substitutedItems = <String>[];
    for (final ri in allItems) {
      final subId = _chosenSubstitutions[ri.recipeIngredientId] ??
          ri.selectedSubstitute?.substituteIngredientId;
      if (subId != null) {
        final subOpt = ri.selectedSubstitute ??
            ri.possibleSubstitutes
                .where((s) => s.substituteIngredientId == subId)
                .firstOrNull;
        if (subOpt != null) {
          substitutedItems.add('${subOpt.name} (replaces ${ri.name})');
        }
      }
    }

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
        ingredientIds: _checkedIngredientIds.toList(),
        desiredServings: _currentServings,
        substitutions: activeSubs,
        finalLetsCook: true,
      );

      if (mounted) {
        Navigator.of(context).pop(finalRecipe);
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

  String _formatLabel(String raw) {
    return raw
        .split(',')
        .map((part) {
          final trimmed = part.trim();
          if (trimmed.isEmpty) return '';
          return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
        })
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  void _showAllergenExplanation(String allergen) {
    final sources = _detail?.allergenSources[allergen] ?? const <String>[];
    final body = sources.isNotEmpty
        ? 'Contains $allergen from:\n• ${sources.join('\n• ')}\n\nCheck product labels, because brands and sauces vary.'
        : 'This recipe contains $allergen in its listed ingredients or substitutes. Check product labels, because brands vary.';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(ctx).colorScheme.error),
        title: Text('Allergen: $allergen'),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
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
                              const SizedBox(height: 12),
                              _buildDietaryAndAllergens(theme),
                              const SizedBox(height: 14),
                              _buildCostBanner(theme),
                              const SizedBox(height: 14),
                              _buildServingsStepper(theme),
                              const SizedBox(height: 20),
                              _buildIngredientsList(theme),
                              const SizedBox(height: 20),
                              _buildNutritionCard(theme),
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

          // Visible in-sheet toast (above bottom bar)
          if (_toastMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Material(
                color: _toastIsError ? theme.colorScheme.error : const Color(0xFF1B5E20),
                borderRadius: BorderRadius.circular(12),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        _toastIsError ? Icons.error_outline : Icons.check_circle_outline,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _toastMessage!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
    final formattedMeal = _formatLabel(detail.mealType);
    final formattedDifficulty = _formatLabel(detail.difficulty);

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
        Text(
          '$formattedMeal  •  $formattedDifficulty  •  ${detail.cookTimeMinutes} min',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCostBanner(ThemeData theme) {
    final detail = _detail!;
    final realtimeMissing = _computeRealtimeMissingCost(detail);
    final missingCostStr = realtimeMissing != null
        ? '₱${realtimeMissing.toStringAsFixed(2)}'
        : 'Unavailable';
    final totalCostStr = detail.totalDishCost != null
        ? '₱${detail.totalDishCost!.toStringAsFixed(2)}'
        : 'Unavailable';

    final allItems = _getAllIngredients(detail);
    final coreItems = allItems.where((i) => i.isCoreIngredient).toList();
    final matchedCoreCount = coreItems.where(_isItemChecked).length;
    final totalCoreCount = coreItems.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.primaryContainer),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Still to Buy',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  missingCostStr,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: realtimeMissing == 0.0
                        ? Colors.green.shade800
                        : theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 32, color: theme.colorScheme.outlineVariant),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Total Dish Cost',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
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
          ),
          Container(width: 1, height: 32, color: theme.colorScheme.outlineVariant),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Matched',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$matchedCoreCount / $totalCoreCount',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: matchedCoreCount == totalCoreCount
                        ? Colors.green.shade800
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServingsStepper(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Servings (Base: ${_detail!.baseServings})',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSquareStepperButton(
              icon: Icons.remove,
              theme: theme,
              onPressed: _currentServings > 1
                  ? () => _applyAdaptation(newServings: _currentServings - 1)
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                '$_currentServings',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _buildSquareStepperButton(
              icon: Icons.add,
              theme: theme,
              onPressed: _currentServings < 20
                  ? () => _applyAdaptation(newServings: _currentServings + 1)
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSquareStepperButton({
    required IconData icon,
    required ThemeData theme,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return SizedBox(
      width: 34,
      height: 34,
      child: Material(
        color: enabled
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? theme.colorScheme.onSecondaryContainer
                : theme.colorScheme.outline,
          ),
        ),
      ),
    );
  }

  Widget _buildIngredientsList(ThemeData theme) {
    final detail = _detail!;
    final allItems = _getAllIngredients(detail);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'INGREDIENTS',
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Check off what you already have',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              for (int i = 0; i < allItems.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                _buildUnifiedIngredientRow(allItems[i], theme),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUnifiedIngredientRow(AdaptedIngredientItem item, ThemeData theme) {
    final isSubstituted = _isItemSubstituted(item);
    final isChecked = _isItemChecked(item);
    final currentChoice = _chosenSubstitutions[item.recipeIngredientId];
    final hasSubs = item.possibleSubstitutes.isNotEmpty;

    final SubstituteOption? activeSub = item.selectedSubstitute ??
        (currentChoice != null
            ? item.possibleSubstitutes
                .where((s) => s.substituteIngredientId == currentChoice)
                .firstOrNull
            : null);

    // Determine right-hand status text/price
    Widget trailingWidget;
    if (isSubstituted && activeSub != null) {
      trailingWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.green.shade300),
        ),
        child: Text(
          'Replaced',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.green.shade800,
          ),
        ),
      );
    } else if (isChecked) {
      trailingWidget = Text(
        'Have it',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.green.shade800,
        ),
      );
    } else if (!item.isCoreIngredient) {
      trailingWidget = Text(
        'Optional',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.outline,
        ),
      );
    } else {
      final priceStr = item.estimatedCost != null
          ? '₱${item.estimatedCost!.toStringAsFixed(2)}'
          : 'To Buy';
      trailingWidget = Text(
        priceStr,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSurface,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: Checkbox(
                  value: isChecked,
                  activeColor: Colors.green.shade700,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _checkedIngredientIds.add(item.ingredientId);
                        if (_chosenSubstitutions[item.recipeIngredientId] != null) {
                          _chosenSubstitutions[item.recipeIngredientId] = null;
                          _applyAdaptation();
                        }
                      } else {
                        _checkedIngredientIds.remove(item.ingredientId);
                        if (_chosenSubstitutions[item.recipeIngredientId] != null ||
                            item.status == 'SUBSTITUTED') {
                          _chosenSubstitutions[item.recipeIngredientId] = null;
                          _applyAdaptation();
                        }
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSubstituted && activeSub != null
                          ? '${activeSub.name} (for ${item.name})'
                          : item.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isChecked
                            ? Colors.green.shade800
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isSubstituted && activeSub != null
                          ? activeSub.displayQuantity
                          : item.displayQuantity,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailingWidget,
            ],
          ),

          // If core item has substitutes and user hasn't checked the original ingredient in pantry
          if (item.isCoreIngredient &&
              hasSubs &&
              !_checkedIngredientIds.contains(item.ingredientId)) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alternative: ${item.possibleSubstitutes.map((s) => s.displayQuantity.isNotEmpty ? '${s.name} (${s.displayQuantity})' : s.name).join(', ')}',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Buy'),
                        selected: currentChoice == null && item.status != 'SUBSTITUTED',
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _chosenSubstitutions[item.recipeIngredientId] = null;
                            });
                            _applyAdaptation();
                          }
                        },
                      ),
                      ...item.possibleSubstitutes.map((sub) {
                        final isSelected = currentChoice == sub.substituteIngredientId ||
                            (currentChoice == null &&
                                item.status == 'SUBSTITUTED' &&
                                item.selectedSubstitute?.substituteIngredientId ==
                                    sub.substituteIngredientId);
                        final chipLabel = item.possibleSubstitutes.length == 1
                            ? 'Use Instead'
                            : 'Use ${sub.name}';
                        return ChoiceChip(
                          label: Text(chipLabel),
                          selected: isSelected,
                          visualDensity: VisualDensity.compact,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _chosenSubstitutions[item.recipeIngredientId] =
                                    sub.substituteIngredientId;
                              });
                              _applyAdaptation();
                            }
                          },
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ],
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
        borderRadius: BorderRadius.circular(14),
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
    final patterns = _getDisplayDietaryPatterns(detail.dietaryPatterns);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (patterns.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Dietary: ',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: patterns.map((pat) {
                    return ActionChip(
                      avatar: const Icon(Icons.info_outline, size: 14),
                      label: Text(pat),
                      onPressed: () => _showDietaryExplanation(pat),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (detail.allergens.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Allergens: ',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.error,
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: detail.allergens.map((allergen) {
                    return ActionChip(
                      avatar: Icon(
                        Icons.info_outline,
                        size: 14,
                        color: theme.colorScheme.error,
                      ),
                      label: Text(
                        allergen,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      side: BorderSide(
                        color: theme.colorScheme.error.withValues(alpha: 0.45),
                      ),
                      backgroundColor:
                          theme.colorScheme.errorContainer.withValues(alpha: 0.25),
                      onPressed: () => _showAllergenExplanation(allergen),
                      visualDensity: VisualDensity.compact,
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            Icon(
              detail.isAllergenVerified
                  ? Icons.verified_user_outlined
                  : Icons.help_outline,
              size: 14,
              color: detail.isAllergenVerified
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              detail.isAllergenVerified
                  ? 'Ingredient allergen sources verified'
                  : 'Allergen verification pending',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showSheetToast(String message, {bool isError = false}) {
    setState(() {
      _toastMessage = message;
      _toastIsError = isError;
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _toastMessage == message) {
        setState(() => _toastMessage = null);
      }
    });
  }

  Future<void> _onBuyMissingPressed() async {
    if (_detail == null) return;
    setState(() => _isAdapting = true);
    try {
      final activeSubs = <int, int>{};
      _chosenSubstitutions.forEach((riId, subId) {
        if (subId != null) activeSubs[riId] = subId;
      });

      await PlansService().createPlan(
        recipeId: widget.recipeId,
        status: 'IN_PROGRESS',
        desiredServings: _currentServings,
        selectedSubstitutions: activeSubs,
        availableIngredientIds: _checkedIngredientIds.toList(),
      );
      if (!mounted) return;
      setState(() => _isAdapting = false);
      _showSheetToast('Added missing ingredients for ${_detail!.name} to Market List!');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAdapting = false);
      _showSheetToast(
        'Failed to add to Market List: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    }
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
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isAdapting ? null : _onBuyMissingPressed,
                icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                label: const Text('Buy Missing'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _isAdapting ? null : _onLetsCookPressed,
                icon: const Icon(Icons.soup_kitchen_outlined),
                label: const Text("Let's Cook"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
