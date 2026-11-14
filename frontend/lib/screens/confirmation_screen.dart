import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../models/detection.dart';
import '../models/ingredient.dart';
import '../services/ingredients_service.dart';
import 'recipe_match_screen.dart';

class ConfirmationScreen extends StatefulWidget {
  final List<DetectionItem> initialDetections;
  final Uint8List? imageBytes;
  final bool isManualEntry;
  final IngredientsService? ingredientsService;

  const ConfirmationScreen({
    super.key,
    this.initialDetections = const [],
    this.imageBytes,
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
  final Set<int> _verifiedLowConfMeatIds = {};
  Size? _imageNaturalSize;
  bool _showScannedPhoto = true;

  QuickAddIngredients? _quickAdd;
  bool _isLoadingQuickAdd = false;

  @override
  void initState() {
    super.initState();
    _ingredientsService = widget.ingredientsService ?? IngredientsService();
    _populateFromDetections();
    _decodeImageSize();
    _loadQuickAdd();
  }

  void _decodeImageSize() {
    final bytes = widget.imageBytes;
    if (bytes == null) return;
    ui.decodeImageFromList(bytes, (ui.Image img) {
      if (mounted) {
        setState(() {
          _imageNaturalSize = Size(img.width.toDouble(), img.height.toDouble());
        });
      }
    });
  }

  static bool _isMeatOrSeafoodName(String name) {
    final lower = name.toLowerCase();
    const keywords = [
      'chicken',
      'pork',
      'beef',
      'meat',
      'fish',
      'bangus',
      'tilapia',
      'shrimp',
      'hipon',
      'crab',
      'squid',
      'liver',
      'hotdog',
      'tocino',
      'longganisa',
      'tuna',
      'galunggong',
    ];
    return keywords.any((k) => lower.contains(k));
  }

  bool _requiresMeatConfirmation(Ingredient item, double? conf) {
    return conf != null &&
        conf < 0.65 &&
        _isMeatOrSeafoodName(item.name) &&
        !_verifiedLowConfMeatIds.contains(item.ingredientId);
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Add Ingredients',
        actionLabel: '+ Add',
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Replace "${current.name}"',
        actionLabel: 'Replace',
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _AddIngredientSheet(
        title: 'Map "${current.label}" to Ingredient',
        actionLabel: 'Select',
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
    final hasUnverifiedMeat = _confirmedIngredients.any(
      (i) => _requiresMeatConfirmation(i, _detectionConfidences[i.ingredientId]),
    );
    final canConfirm =
        _confirmedIngredients.isNotEmpty && _unresolvedDetections.isEmpty && !hasUnverifiedMeat;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isManualEntry ? 'Enter Ingredients' : 'Confirm Ingredients'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddIngredientModal,
        tooltip: 'Add Ingredients',
        backgroundColor: Colors.white,
        foregroundColor: theme.colorScheme.primary,
        shape: CircleBorder(
          side: BorderSide(
            color: theme.colorScheme.primary,
            width: 2.0,
          ),
        ),
        elevation: 3,
        child: const Icon(Icons.add, size: 28),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.imageBytes != null)
              _buildScannedPhotoPreview(theme),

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

            if (hasUnverifiedMeat)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: Colors.amber.shade100,
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 18, color: Colors.amber.shade900),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Low-confidence meat detection (<65%). Please confirm or remove it below.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.amber.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Section Header: DETECTED & ADDED INGREDIENTS (N)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(
                'DETECTED & ADDED INGREDIENTS (${_confirmedIngredients.length})',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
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
                              'Tap the quick-add chips above or tap the "+" button to search and add ingredients.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                      itemCount: totalItems,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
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
                        final needsMeatVerify = _requiresMeatConfirmation(item, conf);
                        final isLowConfidence = (conf != null && conf < 0.50) || needsMeatVerify;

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
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
                                  const SizedBox(height: 3),
                                  if (needsMeatVerify) ...[
                                    const SizedBox(height: 6),
                                    ActionChip(
                                      avatar: Icon(Icons.verified_outlined, size: 15, color: Colors.amber.shade900),
                                      label: const Text('Tap to confirm meat'),
                                      backgroundColor: Colors.amber.shade50,
                                      side: BorderSide(color: Colors.amber.shade400),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        setState(() {
                                          _verifiedLowConfMeatIds.add(item.ingredientId);
                                        });
                                      },
                                    ),
                                  ] else if (isLowConfidence)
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
                                    )
                                  else
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.check, size: 14, color: Colors.green.shade700),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Detected',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                ] else ...[
                                  Text(
                                    'Added to pantry',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check, size: 14, color: Colors.green.shade700),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Confirmed',
                                        style: TextStyle(
                                          color: Colors.green.shade700,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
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
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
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
            height: 48,
            child: FilledButton.icon(
              onPressed: canConfirm ? _finalizeConfirmation : null,
              icon: const Icon(Icons.check),
              label: Text('Confirm (${_confirmedIngredients.length}) Ingredients'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScannedPhotoPreview(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showScannedPhoto = !_showScannedPhoto),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.photo_camera_back_outlined, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Scanned Photo (${widget.initialDetections.length} boxes)',
                      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(_showScannedPhoto ? Icons.expand_less : Icons.expand_more, size: 20),
                ],
              ),
            ),
          ),
          if (_showScannedPhoto)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(widget.imageBytes!, fit: BoxFit.contain),
                    if (_imageNaturalSize != null)
                      CustomPaint(
                        painter: _DetectionBoxPainter(
                          detections: widget.initialDetections,
                          imageSize: _imageNaturalSize!,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickAddSection(ThemeData theme) {
    final quick = _quickAdd!;

    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Common Non-Detectable core ingredients
          if (quick.nonDetectable.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'QUICK ADD NON-DETECTABLE STAPLES',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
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
            const SizedBox(height: 8),
          ],

          // Row 2: Basics (Salt, Pepper, Cooking Oil, Water)
          if (quick.basics.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'PANTRY BASICS',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 6),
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
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'COMMON INGREDIENTS',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: Colors.green.shade800,
                ),
              ),
            ),
            const SizedBox(height: 6),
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
  final String actionLabel;
  final IngredientsService ingredientsService;
  final ValueChanged<Ingredient> onIngredientSelected;

  const _AddIngredientSheet({
    this.title = 'Add Ingredients',
    this.actionLabel = '+ Add',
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
      child: Container(
        height: 480,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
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
                  hintText: 'Search ingredients...',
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
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _searchController.text.trim().isEmpty
                    ? 'Suggested Ingredients'
                    : 'Matching Ingredients',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 4),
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

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = _results[index];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '•  ${item.name}',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          trailing: FilledButton.tonal(
            onPressed: () => widget.onIngredientSelected(item),
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(widget.actionLabel, style: const TextStyle(fontSize: 13)),
          ),
          onTap: () => widget.onIngredientSelected(item),
        );
      },
    );
  }
}

class _DetectionBoxPainter extends CustomPainter {
  final List<DetectionItem> detections;
  final Size imageSize;

  _DetectionBoxPainter({
    required this.detections,
    required this.imageSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width <= 0 || imageSize.height <= 0) return;

    final fitted = applyBoxFit(BoxFit.contain, imageSize, size);
    final dest = Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    final scaleX = dest.width / imageSize.width;
    final scaleY = dest.height / imageSize.height;

    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.greenAccent.shade400;

    final lowConfPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.amber.shade400;

    for (final det in detections) {
      final box = det.box;
      if (box == null || box.length < 4) continue;

      final rect = Rect.fromLTRB(
        dest.left + box[0] * scaleX,
        dest.top + box[1] * scaleY,
        dest.left + box[2] * scaleX,
        dest.top + box[3] * scaleY,
      );

      final isLow = det.confidence < 0.65;
      canvas.drawRect(rect, isLow ? lowConfPaint : boxPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${det.displayName} ${(det.confidence * 100).toStringAsFixed(0)}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        rect.left,
        (rect.top - textPainter.height - 4).clamp(0.0, size.height - textPainter.height - 4),
        textPainter.width + 8,
        textPainter.height + 4,
      );

      canvas.drawRect(
        bgRect,
        Paint()..color = (isLow ? Colors.amber.shade800 : Colors.green.shade700).withValues(alpha: 0.85),
      );
      textPainter.paint(canvas, Offset(bgRect.left + 4, bgRect.top + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionBoxPainter oldDelegate) {
    return oldDelegate.detections != detections || oldDelegate.imageSize != imageSize;
  }
}
