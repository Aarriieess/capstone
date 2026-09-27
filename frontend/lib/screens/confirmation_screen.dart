import 'package:flutter/material.dart';

import '../models/detection.dart';
import '../models/ingredient.dart';
import '../services/ingredients_service.dart';

class ConfirmationScreen extends StatefulWidget {
  final List<DetectionItem> initialDetections;

  const ConfirmationScreen({
    super.key,
    required this.initialDetections,
  });

  @override
  State<ConfirmationScreen> createState() => _ConfirmationScreenState();
}

class _ConfirmationScreenState extends State<ConfirmationScreen> {
  final IngredientsService _ingredientsService = IngredientsService();
  final List<Ingredient> _confirmedIngredients = [];
  final Map<int, int> _detectionCounts = {};

  @override
  void initState() {
    super.initState();
    _populateFromDetections();
  }

  void _populateFromDetections() {
    for (final item in widget.initialDetections) {
      if (item.ingredientId != null) {
        _detectionCounts[item.ingredientId!] =
            (_detectionCounts[item.ingredientId!] ?? 0) + 1;

        if (!_confirmedIngredients.any((i) => i.ingredientId == item.ingredientId)) {
          _confirmedIngredients.add(
            Ingredient(
              ingredientId: item.ingredientId!,
              name: item.displayName,
            ),
          );
        }
      }
    }
  }

  void _removeIngredient(int index) {
    setState(() {
      _confirmedIngredients.removeAt(index);
    });
  }

  void _addIngredient(Ingredient ingredient) {
    final alreadyExists = _confirmedIngredients.any(
      (item) => item.ingredientId == ingredient.ingredientId,
    );

    if (alreadyExists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${ingredient.name} is already in the list.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _confirmedIngredients.add(ingredient);
    });
  }

  void _editIngredient(int index, Ingredient newIngredient) {
    final alreadyExists = _confirmedIngredients.asMap().entries.any(
      (entry) =>
          entry.key != index &&
          entry.value.ingredientId == newIngredient.ingredientId,
    );

    if (alreadyExists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${newIngredient.name} is already in the list.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _confirmedIngredients[index] = newIngredient;
    });
  }

  Future<void> _showAddIngredientModal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Add Ingredient',
        ingredientsService: _ingredientsService,
        onIngredientSelected: (ingredient) {
          _addIngredient(ingredient);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  Future<void> _showEditIngredientModal(int index) async {
    final current = _confirmedIngredients[index];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Replace "${current.name}"',
        ingredientsService: _ingredientsService,
        onIngredientSelected: (ingredient) {
          _editIngredient(index, ingredient);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _finalizeConfirmation() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ingredients Confirmed!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Confirmed ${_confirmedIngredients.length} ingredients:'),
            const SizedBox(height: 8),
            Text(
              _confirmedIngredients.map((e) => '• ${e.name}').join('\n'),
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ready for Checkpoint C5: Recipe Matching!',
              style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirm Ingredients'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Selected Ingredients',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Remove mistakes or edit detected items',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showAddIngredientModal,
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _confirmedIngredients.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.kitchen_outlined,
                            size: 64,
                            color: theme.colorScheme.outline,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No ingredients selected',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap "Add" above to search and include ingredients.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: _confirmedIngredients.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _confirmedIngredients[index];
                        final count = _detectionCounts[item.ingredientId];

                        return Card(
                          elevation: 0,
                          color: theme.colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: theme.colorScheme.outlineVariant),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: theme.colorScheme.primaryContainer,
                              child: Icon(
                                Icons.restaurant,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            title: Text(
                              item.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Text(
                              (count != null && count > 1)
                                  ? 'Detected $count times'
                                  : 'Confirmed',
                              style: TextStyle(
                                color: (count != null && count > 1)
                                    ? theme.colorScheme.primary
                                    : Colors.green.shade700,
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Edit / Replace',
                                  onPressed: () => _showEditIngredientModal(index),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: theme.colorScheme.error,
                                  ),
                                  tooltip: 'Remove',
                                  onPressed: () => _removeIngredient(index),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    offset: const Offset(0, -2),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _confirmedIngredients.isEmpty ? null : _finalizeConfirmation,
                  icon: const Icon(Icons.check),
                  label: Text('Confirm (${_confirmedIngredients.length}) Ingredients'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddIngredientSheet extends StatefulWidget {
  final String title;
  final IngredientsService ingredientsService;
  final ValueChanged<Ingredient> onIngredientSelected;

  const _AddIngredientSheet({
    this.title = 'Add Ingredient',
    required this.ingredientsService,
    required this.onIngredientSelected,
  });

  @override
  State<_AddIngredientSheet> createState() => _AddIngredientSheetState();
}

class _AddIngredientSheetState extends State<_AddIngredientSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<Ingredient> _results = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialIngredients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialIngredients() async {
    await _search('');
  }

  Future<void> _search(String query) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await widget.ingredientsService.getIngredients(query: query);
      if (mounted) {
        setState(() {
          _results = items;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search ingredient (e.g. garlic, pork)...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _search('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                ),
                onChanged: (value) => _search(value),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _buildResultsList(theme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList(ThemeData theme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            _errorMessage!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: Text('No ingredients found.'),
      );
    }

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return ListTile(
          title: Text(item.name),
          trailing: const Icon(Icons.add_circle_outline),
          onTap: () => widget.onIngredientSelected(item),
        );
      },
    );
  }
}
