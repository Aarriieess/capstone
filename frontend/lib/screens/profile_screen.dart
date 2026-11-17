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
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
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
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        child: Icon(Icons.person, color: theme.colorScheme.onPrimaryContainer),
                      ),
                      title: Text(
                        _displayName ?? 'SangkApp User',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text('Safety & privacy settings active'),
                      trailing: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed('/preferences'),
                        icon: const Icon(Icons.tune, size: 18),
                        label: const Text('Preferences'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'FAVORITES (${_favorites.length})',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_favorites.isEmpty)
                    const Text('No saved favorites yet. Tap the heart icon on any recipe.')
                  else
                    ..._favorites.map(
                      (plan) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(plan.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _plansService.deletePlan(plan.planId);
                              _load();
                            },
                          ),
                          onTap: () async {
                            final detail = await RecipePreviewSheet.show(
                              context,
                              recipeId: plan.recipeId,
                              confirmedIngredientIds: const [],
                            );
                            if (detail != null && context.mounted) {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => CookingScreen(recipe: detail)),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'COOKING HISTORY (${_history.length})',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_history.isEmpty)
                    const Text('No completed dishes yet.')
                  else
                    ..._history.map(
                      (plan) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.check_circle_outline, color: Colors.green),
                          title: Text(plan.recipeName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${plan.desiredServings} servings'
                            '${plan.estimatedCost != null ? " • Est. ₱${plan.estimatedCost!.toStringAsFixed(2)}" : ""}',
                          ),
                        ),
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

