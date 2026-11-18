import 'package:flutter/material.dart';

import '../models/plans.dart';
import '../services/auth_service.dart';
import '../services/plans_service.dart';
import 'cooking_screen.dart';
import 'recipe_preview_sheet.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _plansService = PlansService();

  String? _displayName;
  List<UserRecipePlanModel> _favorites = [];
  List<UserRecipePlanModel> _history = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _authService.getDisplayName(),
        _plansService.listPlans(status: 'SAVED').catchError((_) => <UserRecipePlanModel>[]),
        _plansService.listPlans(status: 'COMPLETED').catchError((_) => <UserRecipePlanModel>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _displayName = results[0] as String?;
        _favorites = results[1] as List<UserRecipePlanModel>;
        _history = results[2] as List<UserRecipePlanModel>;
      });
    } catch (_) {
      // Keep cached/default empty counts when offline.
    }
  }

  void _showFavoritesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    const Icon(Icons.favorite, color: Colors.red),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Favorites (${_favorites.length})',
                        style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _favorites.isEmpty
                    ? const Center(child: Text('No saved favorites yet. Tap the heart icon on any recipe.'))
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _favorites.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final plan = _favorites[idx];
                          return Card(
                            child: ListTile(
                              title: Text(plan.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await _plansService.deletePlan(plan.planId);
                                  setState(() => _favorites.removeAt(idx));
                                  setSheetState(() {});
                                },
                              ),
                              onTap: () async {
                                Navigator.of(ctx).pop();
                                final detail = await RecipePreviewSheet.show(
                                  context,
                                  recipeId: plan.recipeId,
                                  confirmedIngredientIds: const [],
                                );
                                if (detail != null && mounted) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => CookingScreen(recipe: detail)),
                                  );
                                }
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistorySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  const Icon(Icons.history, color: Colors.green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Cooking History (${_history.length})',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _history.isEmpty
                  ? const Center(child: Text('No completed dishes yet.'))
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: _history.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final plan = _history[idx];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.check_circle_outline, color: Colors.green),
                            title: Text(plan.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '${plan.desiredServings} servings'
                              '${plan.estimatedCost != null ? " • Est. ₱${plan.estimatedCost!.toStringAsFixed(2)}" : ""}',
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account & Data?'),
        content: const Text(
          'Under RA 10173, this permanently erases your account, encrypted preferences, favorites, market list, and cooking history. This cannot be undone.',
        ),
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
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _authService.deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: theme.colorScheme.primaryContainer,
                            child: Icon(
                              Icons.person,
                              size: 30,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _displayName ?? 'SangkApp User',
                                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Safety & privacy settings active',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.tune, color: theme.colorScheme.primary),
                          title: const Text('Food & Safety Preferences',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Allergies, diets, goals & foods you avoid'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).pushNamed('/preferences'),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.favorite_outline, color: Colors.red),
                          title: const Text('Favorites', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${_favorites.length} saved recipe(s)'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _showFavoritesSheet,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.history, color: Colors.green),
                          title: const Text('Cooking History', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${_history.length} completed dish(es)'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _showHistorySheet,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(Icons.info_outline, color: theme.colorScheme.primary),
                          title: const Text('App Information', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('API configuration & app details'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).pushNamed('/app-info'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await _authService.logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Log Out'),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _deleteAccount,
                    style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('Delete Account & Data (RA 10173)'),
                  ),
                ],
              ),
            ),
    );
  }
}
