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

  void _applyBudgetFilter() {
    final text = _budgetController.text.trim();
    if (text.isEmpty) {
      setState(() => _maxBudget = null);
      _loadData();
      return;
    }
    final parsed = double.tryParse(text);
    if (parsed != null && parsed > 0) {
      setState(() => _maxBudget = parsed);
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid positive budget.')),
      );
    }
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Recipes Catalog', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort recipes',
            initialValue: _sort,
            onSelected: (val) {
              setState(() => _sort = val);
              _loadData();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'default', child: Text('Default Order')),
              PopupMenuItem(value: 'best_for_me', child: Text('Best for Me')),
              PopupMenuItem(value: 'quickest', child: Text('Quickest First')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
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
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: TextField(
                    controller: _budgetController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Max ₱',
                      prefixIcon: Icon(Icons.payments_outlined, size: 18),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _applyBudgetFilter(),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _mealChips.map((chip) {
                final val = chip.$1 == 'ALL' ? null : chip.$1;
                final selected = _selectedMealType == val;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(chip.$2),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedMealType = val);
                      _loadData();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _categoryChips.map((chip) {
                final val = chip.$1 == 'ALL' ? null : chip.$1;
                final selected = _selectedCategory == val;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(chip.$2),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedCategory = val);
                      _loadData();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _nutritionChips.map((tag) {
                final val = tag == 'ALL' ? null : tag;
                final selected = _selectedNutritionTag == val;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(tag == 'ALL' ? 'All Nutrition' : tag),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedNutritionTag = val);
                      _loadData();
                    },
                  ),
                );
              }).toList(),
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
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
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
                        ? const Center(child: Text('No matching safe recipes found.'))
                        : RefreshIndicator(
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
        ],
      ),
    );
  }
}

