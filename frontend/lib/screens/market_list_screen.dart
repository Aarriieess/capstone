import 'package:flutter/material.dart';

import '../models/plans.dart';
import '../services/plans_service.dart';
import '../services/recipe_service.dart';
import 'cooking_screen.dart';
import 'recipe_preview_sheet.dart';

class MarketListScreen extends StatefulWidget {
  const MarketListScreen({super.key});

  @override
  State<MarketListScreen> createState() => _MarketListScreenState();
}

class _MarketListScreenState extends State<MarketListScreen> {
  final _plansService = PlansService();
  final _recipeService = RecipeService();

  List<UserRecipePlanModel> _inProgressPlans = [];
  bool _isLoading = true;
  bool _mergedView = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final plans = await _plansService.listPlans(status: 'IN_PROGRESS');
      if (!mounted) return;
      setState(() {
        _inProgressPlans = plans;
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

  Future<void> _toggleItem(MarketListItemModel item) async {
    try {
      final updated = await _plansService.toggleMarketItem(
        item.marketItemId,
        !item.isChecked,
      );
      if (!mounted) return;
      setState(() {
        _inProgressPlans = _inProgressPlans.map((plan) {
          if (plan.planId != item.planId) return plan;
          return UserRecipePlanModel(
            planId: plan.planId,
            recipeId: plan.recipeId,
            recipeName: plan.recipeName,
            imageUrl: plan.imageUrl,
            status: plan.status,
            desiredServings: plan.desiredServings,
            selectedSubstitutions: plan.selectedSubstitutions,
            estimatedCost: plan.estimatedCost,
            createdAt: plan.createdAt,
            completedAt: plan.completedAt,
            marketItems: plan.marketItems
                .map((m) => m.marketItemId == updated.marketItemId ? updated : m)
                .toList(),
          );
        }).toList();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _cookNow(UserRecipePlanModel plan) async {
    try {
      final subs = <int, int>{};
      plan.selectedSubstitutions.forEach((k, v) {
        final parsed = int.tryParse(k);
        if (parsed != null) subs[parsed] = v;
      });

      final detail = await _recipeService.adaptRecipe(
        plan.recipeId,
        ingredientIds: const [],
        desiredServings: plan.desiredServings,
        substitutions: subs,
        finalLetsCook: true,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CookingScreen(recipe: detail, planId: plan.planId),
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openRecipePreview(UserRecipePlanModel plan) async {
    final detail = await RecipePreviewSheet.show(
      context,
      recipeId: plan.recipeId,
      confirmedIngredientIds: const [],
    );
    if (detail != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CookingScreen(recipe: detail, planId: plan.planId),
        ),
      );
      _load();
    }
  }

  Future<void> _deletePlan(UserRecipePlanModel plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Recipe?'),
        content: Text('Remove ${plan.recipeName} from your Market List?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _plansService.deletePlan(plan.planId);
      if (!mounted) return;
      setState(() {
        _inProgressPlans.removeWhere((p) => p.planId == plan.planId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed ${plan.recipeName} from Market List.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allItems = _inProgressPlans.expand((p) => p.marketItems).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Market List', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(_mergedView ? Icons.view_agenda_outlined : Icons.merge_type),
            tooltip: _mergedView ? 'Group by Recipe' : 'Merged List',
            onPressed: () => setState(() => _mergedView = !_mergedView),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _inProgressPlans.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.shopping_basket_outlined,
                                size: 64, color: theme.colorScheme.outline),
                            const SizedBox(height: 12),
                            Text(
                              'Your market list is empty',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Open any recipe and tap "Buy Missing" to collect missing ingredients with SJDM prices.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _mergedView
                          ? ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: allItems.length,
                              itemBuilder: (_, idx) => _buildItemTile(theme, allItems[idx], showRecipe: true),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _inProgressPlans.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 16),
                              itemBuilder: (_, idx) {
                                final plan = _inProgressPlans[idx];
                                final bought = plan.marketItems.where((m) => m.isChecked).length;
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: InkWell(
                                                borderRadius: BorderRadius.circular(8),
                                                onTap: () => _openRecipePreview(plan),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Flexible(
                                                            child: Text(
                                                              plan.recipeName,
                                                              style: theme.textTheme.titleMedium
                                                                  ?.copyWith(
                                                                fontWeight: FontWeight.bold,
                                                                color: theme.colorScheme.primary,
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(width: 4),
                                                          Icon(
                                                            Icons.open_in_new,
                                                            size: 14,
                                                            color: theme.colorScheme.primary,
                                                          ),
                                                        ],
                                                      ),
                                                      Text(
                                                        '${plan.desiredServings} servings • $bought/${plan.marketItems.length} bought'
                                                        '${plan.estimatedCost != null ? " • Est. ₱${plan.estimatedCost!.toStringAsFixed(2)}" : ""}',
                                                        style: theme.textTheme.bodySmall?.copyWith(
                                                          color: theme.colorScheme.onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            FilledButton.tonal(
                                              onPressed: () => _cookNow(plan),
                                              child: const Text('Cook Now'),
                                            ),
                                            IconButton(
                                              icon: Icon(
                                                Icons.delete_outline,
                                                color: theme.colorScheme.error,
                                              ),
                                              tooltip: 'Remove recipe',
                                              onPressed: () => _deletePlan(plan),
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 18),
                                        if (plan.marketItems.isEmpty)
                                          const Text('No missing core ingredients.')
                                        else
                                          ...plan.marketItems.map(
                                            (item) => _buildItemTile(theme, item),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
    );
  }

  Widget _buildItemTile(ThemeData theme, MarketListItemModel item, {bool showRecipe = false}) {
    final qty = item.neededQuantity != null ? '${item.neededQuantity} ${item.neededUnit ?? ""}'.trim() : '';
    final subParts = <String>[
      if (qty.isNotEmpty) 'Need $qty',
      if (item.packageSummary != null) 'Buy ${item.packageSummary}',
      if (item.estimatedCost != null) '₱${item.estimatedCost!.toStringAsFixed(2)}',
      if (showRecipe) item.recipeName,
    ];
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: item.isChecked,
      onChanged: (_) => _toggleItem(item),
      title: Text(
        item.ingredientName,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          decoration: item.isChecked ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: subParts.isNotEmpty
          ? Text(
              subParts.join(' • '),
              style: theme.textTheme.bodySmall,
            )
          : null,
    );
  }
}

