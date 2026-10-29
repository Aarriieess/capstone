import 'dart:async';
import 'package:flutter/material.dart';

import '../models/detection.dart';
import '../models/ingredient.dart';
import '../services/ingredients_service.dart';
import 'recipe_match_screen.dart';

class ConfirmationScreen extends StatefulWidget {
  final List<DetectionItem> initialDetections;
  final bool isManualEntry;
  final IngredientsService? ingredientsService;

  const ConfirmationScreen({
    super.key,
    this.initialDetections = const [],
    this.isManualEntry = false,
    this.ingredientsService,
  });

  @override
  State<ConfirmationScreen> createState() => _ConfirmationScreenState();
}

class _ConfirmationScreenState extends State<ConfirmationScreen> {
  late final IngredientsService _ingredientsService;
  final List<Ingredient> _confirmedIngredients = [];
  final List<DetectionItem> _unresolvedDetections = [];
  final Map<int, int> _detectionCounts = {};
  final Map<int, double> _detectionConfidences = {};

  QuickAddIngredients? _quickAdd;
  bool _isLoadingQuickAdd = false;

  @override
  void initState() {
    super.initState();
    _ingredientsService = widget.ingredientsService ?? IngredientsService();
    _populateFromDetections();
    _loadQuickAdd();
  }

  void _populateFromDetections() {
    for (final item in widget.initialDetections) {
      if (item.ingredientId != null) {
        _detectionCounts[item.ingredientId!] =
            (_detectionCounts[item.ingredientId!] ?? 0) + 1;

        final existingConf = _detectionConfidences[item.ingredientId!];
        if (existingConf == null || item.confidence > existingConf) {
          _detectionConfidences[item.ingredientId!] = item.confidence;
        }

        if (!_confirmedIngredients.any((i) => i.ingredientId == item.ingredientId)) {
          _confirmedIngredients.add(
            Ingredient(
              ingredientId: item.ingredientId!,
              name: item.displayName,
            ),
          );
        }
      } else {
        _unresolvedDetections.add(item);
      }
    }
  }

  Future<void> _loadQuickAdd() async {
    setState(() => _isLoadingQuickAdd = true);
    try {
      final quickAdd = await _ingredientsService.getQuickAddIngredients(
        includeDetectable: widget.isManualEntry,
      );
      if (mounted) {
        setState(() {
          _quickAdd = quickAdd;
          _isLoadingQuickAdd = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingQuickAdd = false);
      }
    }
  }

  void _removeIngredient(int index) {
    setState(() {
      _confirmedIngredients.removeAt(index);
    });
  }

  void _removeUnresolvedDetection(int index) {
    setState(() {
      _unresolvedDetections.removeAt(index);
    });
  }

  void _resolveDetection(int index, Ingredient mappedIngredient) {
    final unresolved = _unresolvedDetections[index];
    setState(() {
      _unresolvedDetections.removeAt(index);
      _detectionCounts[mappedIngredient.ingredientId] =
          (_detectionCounts[mappedIngredient.ingredientId] ?? 0) + 1;
      final existingConf = _detectionConfidences[mappedIngredient.ingredientId];
      if (existingConf == null || unresolved.confidence > existingConf) {
        _detectionConfidences[mappedIngredient.ingredientId] = unresolved.confidence;
      }
      if (!_confirmedIngredients.any((i) => i.ingredientId == mappedIngredient.ingredientId)) {
        _confirmedIngredients.add(mappedIngredient);
      }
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
          duration: const Duration(seconds: 1),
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

  Future<void> _showResolveDetectionModal(int index) async {
    final current = _unresolvedDetections[index];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Map "${current.label}" to Ingredient',
        ingredientsService: _ingredientsService,
        onIngredientSelected: (ingredient) {
          _resolveDetection(index, ingredient);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _finalizeConfirmation() {
    if (_confirmedIngredients.isEmpty || _unresolvedDetections.isNotEmpty) return;

    final ids = _confirmedIngredients.map((e) => e.ingredientId).toList();
    final names = _confirmedIngredients.map((e) => e.name).toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => RecipeMatchScreen(
          ingredientIds: ids,
          confirmedIngredientNames: names,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalItems = _unresolvedDetections.length + _confirmedIngredients.length;
    final canConfirm = _confirmedIngredients.isNotEmpty && _unresolvedDetections.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isManualEntry ? 'Enter Ingredients' : 'Confirm Ingredients'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top action banner
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isManualEntry ? 'Your Ingredients List' : 'Selected Ingredients',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.isManualEntry
                              ? 'Tap chips below or search to build your list'
                              : 'Remove mistakes or edit detected items',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _showAddIngredientModal,
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Search'),
                  ),
                ],
              ),
            ),

            // Quick-Add Chips Section (Spec §4 C4)
            if (_isLoadingQuickAdd)
              const LinearProgressIndicator(minHeight: 2)
            else if (_quickAdd != null)
              _buildQuickAddSection(theme),

            const Divider(height: 1),

            if (_unresolvedDetections.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: theme.colorScheme.errorContainer,
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 18, color: theme.colorScheme.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_unresolvedDetections.length} unrecognized detection(s) must be mapped or removed before confirming.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Ingredient Items List
            Expanded(
              child: totalItems == 0
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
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
                              widget.isManualEntry
                                  ? 'No ingredients added yet'
                                  : 'No ingredients selected',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap the quick-add chips above or tap "Search" to find and add ingredients from the catalog.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: totalItems,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        if (index < _unresolvedDetections.length) {
                          final unresolved = _unresolvedDetections[index];
                          return Card(
                            elevation: 0,
                            color: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: theme.colorScheme.error),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: theme.colorScheme.errorContainer,
                                child: Icon(
                                  Icons.help_outline,
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                              title: Text(
                                unresolved.displayName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 2),
                                  Text(
                                    '${(unresolved.confidence * 100).toStringAsFixed(1)}% confidence • Unmapped label',
                                    style: TextStyle(
                                      color: theme.colorScheme.error,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: 'Map to Ingredient',
                                    onPressed: () => _showResolveDetectionModal(index),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: theme.colorScheme.error,
                                    ),
                                    tooltip: 'Remove',
                                    onPressed: () => _removeUnresolvedDetection(index),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final confirmedIndex = index - _unresolvedDetections.length;
                        final item = _confirmedIngredients[confirmedIndex];
                        final count = _detectionCounts[item.ingredientId];
                        final conf = _detectionConfidences[item.ingredientId];
                        final isLowConfidence = conf != null && conf < 0.50;

                        return Card(
                          elevation: 0,
                          color: theme.colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isLowConfidence
                                  ? Colors.amber.shade300
                                  : theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isLowConfidence
                                  ? Colors.amber.shade100
                                  : theme.colorScheme.primaryContainer,
                              child: Icon(
                                isLowConfidence
                                    ? Icons.warning_amber_rounded
                                    : Icons.restaurant,
                                color: isLowConfidence
                                    ? Colors.amber.shade900
                                    : theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            title: Text(
                              item.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 2),
                                if (conf != null) ...[
                                  Row(
                                    children: [
                                      Text(
                                        '${(conf * 100).toStringAsFixed(1)}% confidence',
                                        style: TextStyle(
                                          color: isLowConfidence
                                              ? Colors.amber.shade900
                                              : theme.colorScheme.onSurfaceVariant,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      if (count != null && count > 1) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '($count detections)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: theme.colorScheme.outline,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (isLowConfidence) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.shade100,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: Colors.amber.shade400),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            size: 13,
                                            color: Colors.amber.shade900,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Check this',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.amber.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ] else ...[
                                  Text(
                                    'Added to pantry',
                                    style: TextStyle(
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Edit / Replace',
                                  onPressed: () => _showEditIngredientModal(confirmedIndex),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: theme.colorScheme.error,
                                  ),
                                  tooltip: 'Remove',
                                  onPressed: () => _removeIngredient(confirmedIndex),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Bottom Confirmation Action Button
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
                  onPressed: canConfirm ? _finalizeConfirmation : null,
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

  Widget _buildQuickAddSection(ThemeData theme) {
    final quick = _quickAdd!;

    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Common Non-Detectable core ingredients
          if (quick.nonDetectable.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Quick Add Non-Detectable Staples:',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: quick.nonDetectable.map((ing) {
                  final isAdded = _confirmedIngredients.any((i) => i.ingredientId == ing.ingredientId);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: Icon(
                        isAdded ? Icons.check : Icons.add,
                        size: 14,
                        color: isAdded ? Colors.green : theme.colorScheme.primary,
                      ),
                      label: Text(ing.name),
                      onPressed: () => _addIngredient(ing),
                      visualDensity: VisualDensity.compact,
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 6),
          ],

          // Row 2: Basics (Salt, Pepper, Cooking Oil, Water)
          if (quick.basics.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Pantry Basics:',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: quick.basics.map((ing) {
                  final isAdded = _confirmedIngredients.any((i) => i.ingredientId == ing.ingredientId);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: Icon(
                        isAdded ? Icons.check : Icons.add,
                        size: 14,
                        color: isAdded ? Colors.green : theme.colorScheme.outline,
                      ),
                      label: Text(ing.name),
                      onPressed: () => _addIngredient(ing),
                      visualDensity: VisualDensity.compact,
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          // Row 3: Detectable Items (for manual entry path)
          if (quick.detectable.isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Common Ingredients:',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade800,
                ),
              ),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: quick.detectable.map((ing) {
                  final isAdded = _confirmedIngredients.any((i) => i.ingredientId == ing.ingredientId);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: Icon(
                        isAdded ? Icons.check : Icons.add,
                        size: 14,
                        color: isAdded ? Colors.green : Colors.green.shade800,
                      ),
                      label: Text(ing.name),
                      onPressed: () => _addIngredient(ing),
                      visualDensity: VisualDensity.compact,
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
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
  Timer? _debounceTimer;
  int _searchRequestSeq = 0;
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
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialIngredients() async {
    await _search('');
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    setState(() {});
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      _search(value);
    });
  }

  Future<void> _search(String query) async {
    final requestId = ++_searchRequestSeq;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await widget.ingredientsService.getIngredients(query: query);
      if (mounted && requestId == _searchRequestSeq) {
        setState(() {
          _results = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && requestId == _searchRequestSeq) {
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
                            _debounceTimer?.cancel();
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
                onChanged: _onSearchChanged,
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
      return Center(
        child: Text(
          'No ingredients found.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: Text(item.name),
          onTap: () => widget.onIngredientSelected(item),
        );
      },
    );
  }
}
