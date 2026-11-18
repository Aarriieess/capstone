import 'package:flutter/material.dart';

import '../models/plans.dart';
import '../models/recipe_catalog.dart';
import '../services/plans_service.dart';
import '../services/recipe_service.dart';
import 'cooking_screen.dart';
import 'recipe_preview_sheet.dart';

class RecipesCatalogScreen extends StatefulWidget {
  final String? initialQuery;
  final String? initialMealType;
  final String? initialCategory;
  final String initialSort;
  final void Function(RecipeCatalogItem)? onRecipeOpened;

  const RecipesCatalogScreen({
    super.key,
    this.initialQuery,
    this.initialMealType,
    this.initialCategory,
    this.initialSort = 'default',
    this.onRecipeOpened,
  });

  @override
  State<RecipesCatalogScreen> createState() => _RecipesCatalogScreenState();
}

class _RecipesCatalogScreenState extends State<RecipesCatalogScreen> {
  final _recipeService = RecipeService();
  final _plansService = PlansService();
  final _searchController = TextEditingController();
  final _budgetController = TextEditingController();

  RecipeCatalogResponse? _catalog;
  Map<int, int> _savedPlanIdByRecipe = {};
  bool _isLoading = true;
  String? _error;

  String? _selectedMealType;
  String? _selectedCategory;
  String? _selectedDifficulty;
  String? _selectedNutritionTag;
  double? _maxBudget;
  String _sort = 'default';

  static const _mealChips = [
    ('ALL', 'All'),
    ('BREAKFAST', 'Breakfast'),
    ('LUNCH', 'Lunch'),
    ('DINNER', 'Dinner'),
    ('MERIENDA', 'Snacks'),
  ];

  static const _categoryChips = [
    ('ALL', 'All Dishes'),
    ('CHICKEN', 'Chicken'),
    ('PORK', 'Pork'),
    ('BEEF', 'Beef'),
    ('SEAFOOD', 'Seafood'),
    ('VEGETABLE', 'Vegetable'),
    ('NOODLES', 'Noodles'),
  ];

  static const _difficultyChips = [
    ('ALL', 'Any'),
    ('EASY', 'Easy'),
    ('MEDIUM', 'Medium'),
    ('HARD', 'Hard'),
  ];

  static const _nutritionChips = [
    'ALL',
    'High Protein',
    'Low Calorie',
    'Low Sodium',
    'Low Carb',
    'Low Fat',
    'High Fiber',
    'Low Sugar',
  ];

  static const _sortOptions = [
    ('default', 'Default'),
    ('best_for_me', 'Best for Me'),
    ('quickest', 'Quickest'),
    ('price_asc', 'Price: Low to High'),
    ('price_desc', 'Price: High to Low'),
  ];

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery ?? '';
    _selectedMealType = widget.initialMealType;
    _selectedCategory = widget.initialCategory;
    _sort = widget.initialSort;
    _loadData();
  }

  @override
  void didUpdateWidget(covariant RecipesCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery ||
        widget.initialMealType != oldWidget.initialMealType ||
        widget.initialCategory != oldWidget.initialCategory ||
        widget.initialSort != oldWidget.initialSort) {
      if (widget.initialQuery != null) {
        _searchController.text = widget.initialQuery!;
      }
      _selectedMealType = widget.initialMealType;
      _selectedCategory = widget.initialCategory;
      _sort = widget.initialSort;
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    var count = 0;
    if (_selectedMealType != null) count++;
    if (_selectedCategory != null) count++;
    if (_selectedDifficulty != null) count++;
    if (_selectedNutritionTag != null) count++;
    if (_maxBudget != null) count++;
    return count;
  }

  String get _currentSortLabel {
    for (final opt in _sortOptions) {
      if (opt.$1 == _sort) return opt.$2;
    }
    return 'Default';
  }

  void _clearAllFilters() {
    setState(() {
      _selectedMealType = null;
      _selectedCategory = null;
      _selectedDifficulty = null;
      _selectedNutritionTag = null;
      _maxBudget = null;
      _budgetController.clear();
    });
    _loadData();
  }

  Future<void> _openFilterSheet() async {
    var draftMeal = _selectedMealType;
    var draftCategory = _selectedCategory;
    var draftDifficulty = _selectedDifficulty;
    var draftNutrition = _selectedNutritionTag;
    final budgetCtrl = TextEditingController(
      text: _maxBudget != null ? _maxBudget!.toStringAsFixed(0) : '',
    );

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Filter Recipes',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              draftMeal = null;
                              draftCategory = null;
                              draftDifficulty = null;
                              draftNutrition = null;
                              budgetCtrl.clear();
                            });
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('Meal Time',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _mealChips.map((chip) {
                        final val = chip.$1 == 'ALL' ? null : chip.$1;
                        return ChoiceChip(
                          label: Text(chip.$2),
                          selected: draftMeal == val,
                          onSelected: (_) => setSheetState(() => draftMeal = val),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Dish Category',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categoryChips.map((chip) {
                        final val = chip.$1 == 'ALL' ? null : chip.$1;
                        return ChoiceChip(
                          label: Text(chip.$2),
                          selected: draftCategory == val,
                          onSelected: (_) => setSheetState(() => draftCategory = val),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Difficulty',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _difficultyChips.map((chip) {
                        final val = chip.$1 == 'ALL' ? null : chip.$1;
                        return ChoiceChip(
                          label: Text(chip.$2),
                          selected: draftDifficulty == val,
                          onSelected: (_) => setSheetState(() => draftDifficulty = val),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Nutrition Focus',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _nutritionChips.map((tag) {
                        final val = tag == 'ALL' ? null : tag;
                        return ChoiceChip(
                          label: Text(tag == 'ALL' ? 'All Nutrition' : tag),
                          selected: draftNutrition == val,
                          onSelected: (_) => setSheetState(() => draftNutrition = val),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Max Budget (₱)',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [100, 200, 350, 500].map((preset) {
                        final isSelected = budgetCtrl.text.trim() == '$preset';
                        return ChoiceChip(
                          label: Text('Under ₱$preset'),
                          selected: isSelected,
                          onSelected: (selected) {
                            setSheetState(() {
                              budgetCtrl.text = selected ? '$preset' : '';
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: budgetCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: 'Or enter custom max budget in ₱',
                        prefixIcon: const Icon(Icons.payments_outlined),
                        suffixIcon: budgetCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () => setSheetState(() => budgetCtrl.clear()),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (applied == true && mounted) {
      final rawBudget = budgetCtrl.text.trim();
      final parsedBudget = rawBudget.isEmpty ? null : double.tryParse(rawBudget);
      setState(() {
        _selectedMealType = draftMeal;
        _selectedCategory = draftCategory;
        _selectedDifficulty = draftDifficulty;
        _selectedNutritionTag = draftNutrition;
        _maxBudget = (parsedBudget != null && parsedBudget > 0) ? parsedBudget : null;
        _budgetController.text = _maxBudget != null ? _maxBudget!.toStringAsFixed(0) : '';
      });
      _loadData();
    }
    budgetCtrl.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _recipeService.getCatalog(
          q: _searchController.text,
          mealType: _selectedMealType,
          category: _selectedCategory,
          difficulty: _selectedDifficulty,
          nutritionTag: _selectedNutritionTag,
          maxBudget: _maxBudget,
          sort: _sort,
        ),
        _plansService.listPlans(status: 'SAVED').catchError((_) => <UserRecipePlanModel>[]),
      ]);

      final catalog = results[0] as RecipeCatalogResponse;
      final saved = results[1] as List<UserRecipePlanModel>;
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _savedPlanIdByRecipe = {for (final p in saved) p.recipeId: p.planId};
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFavorite(RecipeCatalogItem item) async {
    final existingPlanId = _savedPlanIdByRecipe[item.recipeId];
    try {
      if (existingPlanId != null) {
        await _plansService.deletePlan(existingPlanId);
        if (!mounted) return;
        setState(() => _savedPlanIdByRecipe.remove(item.recipeId));
      } else {
        final created = await _plansService.createPlan(
          recipeId: item.recipeId,
          status: 'SAVED',
        );
        if (!mounted) return;
        setState(() => _savedPlanIdByRecipe[item.recipeId] = created.planId);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openRecipe(RecipeCatalogItem item) async {
    widget.onRecipeOpened?.call(item);
    final finalRecipe = await RecipePreviewSheet.show(
      context,
      recipeId: item.recipeId,
      confirmedIngredientIds: const [],
    );
    if (finalRecipe != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CookingScreen(recipe: finalRecipe),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeCount = _activeFilterCount;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Recipes Catalog', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search recipe or ingredient...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadData();
                        },
                      )
                    : null,
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _loadData(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openFilterSheet,
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(
                      activeCount > 0 ? 'Filters ($activeCount)' : 'Filters',
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: activeCount > 0
                          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PopupMenuButton<String>(
                    initialValue: _sort,
                    onSelected: (val) {
                      setState(() => _sort = val);
                      _loadData();
                    },
                    itemBuilder: (_) => _sortOptions
                        .map((opt) => PopupMenuItem<String>(
                              value: opt.$1,
                              child: Row(
                                children: [
                                  if (_sort == opt.$1)
                                    Icon(Icons.check, size: 16, color: theme.colorScheme.primary)
                                  else
                                    const SizedBox(width: 16),
                                  const SizedBox(width: 8),
                                  Text(opt.$2),
                                ],
                              ),
                            ))
                        .toList(),
                    child: IgnorePointer(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.swap_vert, size: 18),
                        label: Text(
                          _currentSortLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (activeCount > 0)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (_selectedMealType != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(_mealChips
                            .firstWhere((c) => c.$1 == _selectedMealType,
                                orElse: () => (_selectedMealType!, _selectedMealType!))
                            .$2),
                        onDeleted: () {
                          setState(() => _selectedMealType = null);
                          _loadData();
                        },
                      ),
                    ),
                  if (_selectedCategory != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(_categoryChips
                            .firstWhere((c) => c.$1 == _selectedCategory,
                                orElse: () => (_selectedCategory!, _selectedCategory!))
                            .$2),
                        onDeleted: () {
                          setState(() => _selectedCategory = null);
                          _loadData();
                        },
                      ),
                    ),
                  if (_selectedDifficulty != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(_difficultyChips
                            .firstWhere((c) => c.$1 == _selectedDifficulty,
                                orElse: () => (_selectedDifficulty!, _selectedDifficulty!))
                            .$2),
                        onDeleted: () {
                          setState(() => _selectedDifficulty = null);
                          _loadData();
                        },
                      ),
                    ),
                  if (_selectedNutritionTag != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text(_selectedNutritionTag!),
                        onDeleted: () {
                          setState(() => _selectedNutritionTag = null);
                          _loadData();
                        },
                      ),
                    ),
                  if (_maxBudget != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text('Max ₱${_maxBudget!.toStringAsFixed(0)}'),
                        onDeleted: () {
                          setState(() {
                            _maxBudget = null;
                            _budgetController.clear();
                          });
                          _loadData();
                        },
                      ),
                    ),
                  TextButton(
                    onPressed: _clearAllFilters,
                    child: const Text('Clear all'),
                  ),
                ],
              ),
            ),
          if (_sort == 'best_for_me')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Best for Me ranks safe recipes by your Nutrition Goal and dietary profile.',
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_catalog != null && _catalog!.excludedSafetyCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_user_outlined, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Safety Shield Active • ${_catalog!.excludedSafetyCount} unsafe recipe(s) hidden',
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _isLoading
                  ? const Center(key: ValueKey('loading'), child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          key: const ValueKey('error'),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!),
                              const SizedBox(height: 12),
                              FilledButton(onPressed: _loadData, child: const Text('Retry')),
                            ],
                          ),
                        )
                      : _catalog == null || _catalog!.recipes.isEmpty
                          ? const Center(
                              key: ValueKey('empty'),
                              child: Text('No matching safe recipes found.'),
                            )
                          : RefreshIndicator(
                              key: const ValueKey('list'),
                              onRefresh: _loadData,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _catalog!.recipes.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final item = _catalog!.recipes[index];
                                final isFav = _savedPlanIdByRecipe.containsKey(item.recipeId);
                                return Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => _openRecipe(item),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 100,
                                          height: 100,
                                          child: item.imageUrl != null
                                              ? Image.network(
                                                  item.imageUrl!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, _, _) => Container(
                                                    color: theme.colorScheme.surfaceContainerHighest,
                                                    child: const Icon(Icons.restaurant, size: 32),
                                                  ),
                                                )
                                              : Container(
                                                  color: theme.colorScheme.surfaceContainerHighest,
                                                  child: const Icon(Icons.restaurant, size: 32),
                                                ),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.name,
                                                  style: theme.textTheme.titleMedium?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${item.cookTimeMinutes} min • ${item.difficulty} • ${item.calories != null ? "${item.calories!.round()} kcal" : "Nutrition N/A"}',
                                                  style: theme.textTheme.bodySmall?.copyWith(
                                                    color: theme.colorScheme.onSurfaceVariant,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  item.estimatedCost != null
                                                      ? 'Est. ₱${item.estimatedCost!.toStringAsFixed(0)}'
                                                      : 'Price unavailable',
                                                  style: theme.textTheme.labelMedium?.copyWith(
                                                    color: theme.colorScheme.primary,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                if (item.recommendationReason != null) ...[
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.auto_awesome,
                                                        size: 13,
                                                        color: theme.colorScheme.primary,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Expanded(
                                                        child: Text(
                                                          item.recommendationReason!,
                                                          style: theme.textTheme.labelSmall?.copyWith(
                                                            color: theme.colorScheme.primary,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            isFav ? Icons.favorite : Icons.favorite_border,
                                            color: isFav ? Colors.red : theme.colorScheme.outline,
                                          ),
                                          tooltip: isFav ? 'Remove Favorite' : 'Save Favorite',
                                          onPressed: () => _toggleFavorite(item),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
            ),
          ),
        ],
      ),
    );
  }
}

