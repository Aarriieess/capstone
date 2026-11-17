import 'package:flutter/material.dart';

import '../models/ingredient.dart';
import '../services/ingredients_service.dart';
import '../services/preferences_service.dart';
import '../services/token_storage.dart';

/// Reusable spacing constants for consistent layout rhythm across screen sizes.
class _PreferencesSpacing {
  static const double screenHorizontal = 20.0;
  static const double headerToContent = 16.0;
  static const double titleToDescription = 4.0;
  static const double descriptionToOptions = 10.0;
  static const double chipSpacing = 8.0;
  static const double chipRunSpacing = 8.0;
  static const double sectionSpacing = 24.0;
  static const double bottomActionPaddingH = 20.0;
  static const double bottomActionPaddingTop = 14.0;
  static const double bottomActionPaddingBottom = 28.0;
}

class PreferencesScreen extends StatefulWidget {
  final PreferencesService? preferencesService;
  final TokenStorage? tokenStorage;
  final bool? isInitialSetup;

  const PreferencesScreen({
    super.key,
    this.preferencesService,
    this.tokenStorage,
    this.isInitialSetup,
  });

  static const routeName = '/preferences';

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late final PreferencesService _service;
  late final TokenStorage _tokenStorage;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  final Set<String> _selectedAllergies = {};
  final Set<String> _selectedDietaryPatterns = {};
  final Set<String> _selectedAvoidedCategories = {};
  final Map<int, String> _selectedAvoidedIngredients = {};
  String? _selectedNutritionGoal;

  final _avoidSearchController = TextEditingController();
  List<Ingredient> _allCatalogIngredients = [];
  List<Ingredient> _avoidSearchResults = [];
  bool _isSearchingAvoid = false;

  List<Map<String, String>> _allergenOptions = [
    {'value': 'FISH', 'label': 'Fish'},
    {'value': 'SHELLFISH', 'label': 'Shellfish'},
    {'value': 'PEANUT', 'label': 'Peanut'},
    {'value': 'EGG', 'label': 'Egg'},
    {'value': 'SOY', 'label': 'Soy'},
    {'value': 'WHEAT', 'label': 'Wheat'},
    {'value': 'MILK', 'label': 'Milk'},
    {'value': 'TREE_NUTS', 'label': 'Tree Nuts'},
    {'value': 'SESAME', 'label': 'Sesame'},
  ];

  List<Map<String, String>> _dietaryOptions = [
    {
      'value': 'VEGETARIAN',
      'label': 'Vegetarian',
      'explanation': 'No meat, poultry, fish, or shellfish in the listed ingredients or their substitutes. Check product labels, because brands vary.',
    },
    {
      'value': 'VEGAN',
      'label': 'Vegan',
      'explanation': 'No animal products (meat, fish, egg, dairy, honey) in the listed ingredients or their substitutes. Check product labels, because brands vary.',
    },
    {
      'value': 'HALAL',
      'label': 'Halal-friendly',
      'explanation': 'No pork or alcohol in the listed ingredients or their substitutes. This is based on the ingredients only. It is not a halal certification, and meat and other products must be sourced and certified as halal. Check product labels, because brands vary.',
    },
    {
      'value': 'PESCATARIAN',
      'label': 'Pescatarian',
      'explanation': 'Fish and shellfish allowed; excludes meat and poultry.',
    },
    {
      'value': 'PORK_FREE',
      'label': 'Pork-free',
      'explanation': 'Excludes all pork ingredients and pork derivatives.',
    },
  ];

  List<Map<String, String>> _categoryOptions = [
    {'value': 'POULTRY', 'label': 'Poultry'},
    {'value': 'PORK', 'label': 'Pork'},
    {'value': 'BEEF', 'label': 'Beef'},
    {'value': 'FISH', 'label': 'Fish'},
    {'value': 'SHELLFISH', 'label': 'Shellfish'},
    {'value': 'VEGETABLE', 'label': 'Vegetables'},
    {'value': 'FRUIT', 'label': 'Fruits'},
    {'value': 'DAIRY_EGG', 'label': 'Dairy & Eggs'},
    {'value': 'LEGUME_NUT_SEED', 'label': 'Legumes, Nuts & Seeds'},
    {'value': 'NOODLES_GRAIN', 'label': 'Noodles & Grains'},
    {'value': 'CONDIMENT_SAUCE', 'label': 'Condiments & Sauces'},
    {'value': 'SPICE_HERB', 'label': 'Spices & Herbs'},
    {'value': 'OIL_FAT', 'label': 'Oils & Fats'},
  ];

  List<Map<String, String>> _nutritionGoalOptions = [
    {'value': 'BALANCED', 'label': 'Balanced'},
    {'value': 'HIGH_PROTEIN', 'label': 'High Protein'},
    {'value': 'LOW_SODIUM', 'label': 'Low Sodium'},
    {'value': 'LOW_FAT', 'label': 'Low Fat'},
    {'value': 'LOW_SUGAR', 'label': 'Low Sugar'},
    {'value': 'LOW_CARB', 'label': 'Low Carb'},
    {'value': 'HIGH_FIBER', 'label': 'High Fiber'},
    {'value': 'LOW_CALORIE', 'label': 'Low Calorie'},
  ];

  @override
  void initState() {
    super.initState();
    _service = widget.preferencesService ?? PreferencesService();
    _tokenStorage = widget.tokenStorage ?? TokenStorage();
    _loadPreferences();
  }

  @override
  void dispose() {
    _avoidSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await _service.getPreferences();
      final options = await _service.getPreferenceOptions();

      final avoidedMap = <int, String>{};
      if (widget.preferencesService == null) {
        try {
          final catalog = await IngredientsService().getIngredients();
          _allCatalogIngredients = catalog;
          final byId = {for (final i in catalog) i.ingredientId: i.name};
          for (final id in prefs.avoidedIngredientIds) {
            avoidedMap[id] = byId[id] ?? 'Ingredient #$id';
          }
        } catch (_) {
          for (final id in prefs.avoidedIngredientIds) {
            avoidedMap[id] = 'Ingredient #$id';
          }
        }
      }

      if (!mounted) return;
      setState(() {
        if (options != null) {
          if ((options['allergens'] ?? []).isNotEmpty) _allergenOptions = options['allergens']!;
          if ((options['dietary_patterns'] ?? []).isNotEmpty) _dietaryOptions = options['dietary_patterns']!;
          if ((options['ingredient_categories'] ?? []).isNotEmpty) _categoryOptions = options['ingredient_categories']!;
          if ((options['nutrition_goals'] ?? []).isNotEmpty) _nutritionGoalOptions = options['nutrition_goals']!;
        }

        _selectedAllergies.clear();
        _selectedAllergies.addAll(prefs.allergy);

        _selectedDietaryPatterns.clear();
        _selectedDietaryPatterns.addAll(prefs.dietaryPattern);

        _selectedAvoidedCategories.clear();
        _selectedAvoidedCategories.addAll(prefs.avoidedCategories);

        _selectedAvoidedIngredients
          ..clear()
          ..addAll(avoidedMap);

        _selectedNutritionGoal = prefs.nutritionGoal;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _searchAvoidIngredients(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _avoidSearchResults = [];
        _isSearchingAvoid = false;
      });
      return;
    }
    setState(() => _isSearchingAvoid = true);
    try {
      if (_allCatalogIngredients.isEmpty) {
        _allCatalogIngredients = await IngredientsService().getIngredients();
      }
      final qLower = trimmed.toLowerCase();
      final results = _allCatalogIngredients
          .where((ing) => ing.name.toLowerCase().contains(qLower))
          .take(8)
          .toList();
      if (!mounted) return;
      setState(() {
        _avoidSearchResults = results;
        _isSearchingAvoid = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isSearchingAvoid = false);
    }
  }

  bool _getIsInitialSetup() {
    if (widget.isInitialSetup != null) {
      return widget.isInitialSetup!;
    }
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is bool) return args;
    if (args is Map && args['isInitialSetup'] is bool) {
      return args['isInitialSetup'] as bool;
    }
    return false;
  }

  void _goToHome() {
    Navigator.of(context).pushReplacementNamed('/');
  }

  void _confirmSkip() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Skip Preferences?'),
        content: const Text(
          'You can still set or update your dietary and nutrition preferences anytime in your profile settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await _service.updatePreferences(
                  allergy: const [],
                  dietaryPattern: const [],
                  nutritionGoal: null,
                );
              } catch (_) {}
              await _tokenStorage.setOnboardingCompleted(true);
              if (!mounted) return;
              _goToHome();
            },
            child: const Text('Skip for Now'),
          ),
        ],
      ),
    );
  }

  Future<void> _savePreferences() async {
    setState(() => _isSaving = true);

    try {
      await _service.updatePreferences(
        allergy: _selectedAllergies.toList(),
        dietaryPattern: _selectedDietaryPatterns.toList(),
        nutritionGoal: _selectedNutritionGoal,
        avoidedIngredientIds: _selectedAvoidedIngredients.keys.toList(),
        avoidedCategories: _selectedAvoidedCategories.toList(),
        privacyConsent: true,
      );

      if (!mounted) return;

      await _tokenStorage.setOnboardingCompleted(true);
      if (!mounted) return;

      final isInitial = _getIsInitialSetup();
      if (isInitial) {
        _goToHome();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Preferences saved successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showDietaryExplanation(String title, String explanation) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          explanation,
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isInitial = _getIsInitialSetup();

    return Scaffold(
      backgroundColor: Colors.white,
      // Area 1: Header with back navigation and title
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
        title: const Text(
          'Food & Safety Preferences',
          style: TextStyle(
            color: Color(0xFF1F2937),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        automaticallyImplyLeading: !isInitial,
        actions: [
          if (isInitial)
            TextButton(
              onPressed: _confirmSkip,
              child: const Text(
                'Skip',
                style: TextStyle(
                  color: Color(0xFF2E6930),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1.0),
          child: Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFE5E7EB),
          ),
        ),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _isLoading
              ? const Center(
                  key: ValueKey('loading'),
                  child: CircularProgressIndicator(color: Color(0xFF386A3B)),
                )
              : _errorMessage != null
                  ? Center(
                      key: const ValueKey('error'),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline, size: 40, color: theme.colorScheme.error),
                            const SizedBox(height: 10),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFF1F2937)),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF386A3B),
                              ),
                              onPressed: _loadPreferences,
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      key: const ValueKey('content'),
                      children: [
                        // Area 2: Vertically scrollable preferences area
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const ClampingScrollPhysics(),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 560),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: _PreferencesSpacing.screenHorizontal,
                                    vertical: _PreferencesSpacing.headerToContent,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Safety notice banner
                                      _buildSafetyNotice(),
                                      const SizedBox(height: _PreferencesSpacing.sectionSpacing),

                                      // Section 1: Allergens
                                      _buildSectionHeader(
                                        title: 'Allergens to Avoid',
                                        subtitle: 'Recipes containing these will never be suggested.',
                                      ),
                                      const SizedBox(height: _PreferencesSpacing.descriptionToOptions),
                                      _buildAllergenChips(),

                                      // Divider between Section 1 and Section 2
                                      const Divider(
                                        color: Color(0xFFE5E7EB),
                                        thickness: 1,
                                        height: 36,
                                      ),

                                      // Section 2: Dietary Patterns
                                      _buildSectionHeader(
                                        title: 'Dietary Patterns',
                                        subtitle: 'Choose the dietary patterns you follow.',
                                      ),
                                      const SizedBox(height: _PreferencesSpacing.descriptionToOptions),
                                      _buildDietaryChips(),

                                      // Divider between Section 2 and Section 3
                                      const Divider(
                                        color: Color(0xFFE5E7EB),
                                        thickness: 1,
                                        height: 36,
                                      ),

                                      // Section 3: Nutrition Goal
                                      _buildNutritionHeader(),
                                      const SizedBox(height: _PreferencesSpacing.descriptionToOptions),
                                      _buildNutritionGoalChips(),

                                      const Divider(
                                        color: Color(0xFFE5E7EB),
                                        thickness: 1,
                                        height: 36,
                                      ),

                                      // Section 4: Excluded Foods & Ingredients
                                      _buildSectionHeader(
                                        title: 'Excluded Foods & Ingredients',
                                        subtitle: 'Hide recipes containing specific ingredients or entire food categories.',
                                      ),
                                      const SizedBox(height: _PreferencesSpacing.descriptionToOptions),
                                      _buildAvoidanceSection(),

                                      const SizedBox(height: 16.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Area 3: Bottom action area containing Save Preferences button
                        _buildBottomActionBar(isInitial: isInitial),
                      ],
                    ),
        ),
      ),
    );
  }

  /// Safety notice banner placed below the header.
  Widget _buildSafetyNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFC8E6C9),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(
                Icons.check_circle_outline,
                size: 18,
                color: Color(0xFF2E6930),
              ),
              SizedBox(width: 8),
              Text(
                'Allergens & dietary rules',
                style: TextStyle(
                  color: Color(0xFF1B3B22),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsets.only(left: 26.0),
            child: Text(
              'Conflicting recipes are excluded from recommendations.',
              style: TextStyle(
                color: Color(0xFF2E6930),
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Section header with Title and Subtitle.
  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: _PreferencesSpacing.titleToDescription),
        Text(
          subtitle,
          style: const TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  /// Nutrition header with Title, (Optional) tag, and Subtitle.
  Widget _buildNutritionHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nutrition Goal',
          style: const TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          '(Optional)',
          style: TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: _PreferencesSpacing.titleToDescription),
        const Text(
          'Recipes are ranked based on your goal.',
          style: TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  /// Reusable data-driven Wrap of Allergen FilterChips.
  Widget _buildAllergenChips() {
    final noneSelected = _selectedAllergies.isEmpty;
    return Wrap(
      spacing: _PreferencesSpacing.chipSpacing,
      runSpacing: _PreferencesSpacing.chipRunSpacing,
      children: [
        ChoiceChip(
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: noneSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
              width: 1,
            ),
          ),
          backgroundColor: const Color(0xFFF3F4F6),
          selectedColor: const Color(0xFFD6EAD8),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          label: Text(
            'None',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: noneSelected ? FontWeight.w600 : FontWeight.normal,
              color: noneSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
            ),
          ),
          selected: noneSelected,
          onSelected: (selected) {
            if (selected) {
              setState(() => _selectedAllergies.clear());
            }
          },
        ),
        ..._allergenOptions.map((opt) {
          final val = opt['value']!;
          final isSelected = _selectedAllergies.contains(val);
          return FilterChip(
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: isSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
                width: 1,
              ),
            ),
            backgroundColor: const Color(0xFFF3F4F6),
            selectedColor: const Color(0xFFD6EAD8),
            labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            label: Text(
              opt['label']!,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
              ),
            ),
            selected: isSelected,
            onSelected: (selected) {
              setState(() {
                if (selected) {
                  _selectedAllergies.add(val);
                } else {
                  _selectedAllergies.remove(val);
                }
              });
            },
          );
        }),
      ],
    );
  }

  /// Reusable data-driven Wrap of Dietary Pattern chips with inline info buttons.
  Widget _buildDietaryChips() {
    final noneSelected = _selectedDietaryPatterns.isEmpty;
    return Wrap(
      spacing: _PreferencesSpacing.chipSpacing,
      runSpacing: _PreferencesSpacing.chipRunSpacing,
      children: [
        ChoiceChip(
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: noneSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
              width: 1,
            ),
          ),
          backgroundColor: const Color(0xFFF3F4F6),
          selectedColor: const Color(0xFFD6EAD8),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          label: Text(
            'None',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: noneSelected ? FontWeight.w600 : FontWeight.normal,
              color: noneSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
            ),
          ),
          selected: noneSelected,
          onSelected: (selected) {
            if (selected) {
              setState(() => _selectedDietaryPatterns.clear());
            }
          },
        ),
        ..._dietaryOptions.map((opt) {
          final val = opt['value']!;
          final isSelected = _selectedDietaryPatterns.contains(val);
          return Material(
            color: isSelected ? const Color(0xFFD6EAD8) : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedDietaryPatterns.remove(val);
                        } else {
                          _selectedDietaryPatterns.add(val);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                      child: Text(
                        opt['label']!,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _showDietaryExplanation(opt['label']!, opt['explanation']!),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 6, 8, 6),
                      child: Icon(
                        Icons.info_outline,
                        size: 15,
                        color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  String _categoryLabel(String catValue) {
    final match = _categoryOptions.where((c) => c['value'] == catValue).firstOrNull;
    return match?['label'] ?? catValue;
  }

  void _showCategoryExplanation(String catValue, String catLabel, String? description) {
    final members = _allCatalogIngredients
        .where((i) => i.category == catValue)
        .map((i) => i.name)
        .toList()
      ..sort();
    final bodyParts = <String>[
      if (description != null && description.isNotEmpty) description,
      if (members.isNotEmpty)
        'Includes (${members.length}):\n${members.join(", ")}'
      else
        'Excludes all recipes using ingredients from this category.',
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Category: $catLabel', style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(bodyParts.join('\n\n'), style: const TextStyle(fontSize: 14, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _buildAvoidanceSection() {
    final qLower = _avoidSearchController.text.trim().toLowerCase();
    final matchingCategoryValues = <String>{};
    if (qLower.isNotEmpty) {
      for (final cat in _categoryOptions) {
        final val = cat['value']!;
        final label = cat['label']!.toLowerCase();
        if (label.contains(qLower) || val.toLowerCase().contains(qLower)) {
          matchingCategoryValues.add(val);
        }
      }
      for (final ing in _avoidSearchResults) {
        if (ing.category != null && ing.category!.isNotEmpty) {
          matchingCategoryValues.add(ing.category!);
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Search Ingredient or Food Category',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF374151)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _avoidSearchController,
          decoration: InputDecoration(
            hintText: 'Search (e.g. Cashew, Pork, Nuts)...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _avoidSearchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _avoidSearchController.clear();
                      _searchAvoidIngredients('');
                    },
                  )
                : null,
          ),
          onChanged: _searchAvoidIngredients,
        ),
        if (_isSearchingAvoid)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (matchingCategoryValues.isNotEmpty || _avoidSearchResults.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(10),
              color: Colors.white,
            ),
            child: Column(
              children: [
                ...matchingCategoryValues.map((catVal) {
                  final already = _selectedAvoidedCategories.contains(catVal);
                  final members = _allCatalogIngredients
                      .where((i) => i.category == catVal)
                      .map((i) => i.name)
                      .toList();
                  final preview = members.isNotEmpty
                      ? 'Includes: ${members.join(", ")}'
                      : 'Whole category';
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.category_outlined, size: 20),
                    title: Text(
                      'Category: ${_categoryLabel(catVal)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Icon(already ? Icons.check : Icons.add),
                    onTap: () {
                      setState(() {
                        _selectedAvoidedCategories.add(catVal);
                        _avoidSearchController.clear();
                        _avoidSearchResults = [];
                      });
                    },
                  );
                }),
                ..._avoidSearchResults.map((ing) {
                  final already = _selectedAvoidedIngredients.containsKey(ing.ingredientId);
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.restaurant_outlined, size: 20),
                    title: Text(ing.name),
                    subtitle: ing.category != null
                        ? Text(_categoryLabel(ing.category!), style: const TextStyle(fontSize: 12))
                        : null,
                    trailing: Icon(already ? Icons.check : Icons.add),
                    onTap: () {
                      setState(() {
                        _selectedAvoidedIngredients[ing.ingredientId] = ing.name;
                        _avoidSearchController.clear();
                        _avoidSearchResults = [];
                      });
                    },
                  );
                }),
              ],
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Avoid Whole Categories',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF374151)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: _PreferencesSpacing.chipSpacing,
          runSpacing: _PreferencesSpacing.chipRunSpacing,
          children: _categoryOptions.map((cat) {
            final value = cat['value']!;
            final label = cat['label']!;
            final desc = cat['explanation'];
            final isSelected = _selectedAvoidedCategories.contains(value);
            return Material(
              color: isSelected ? const Color(0xFFD6EAD8) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedAvoidedCategories.remove(value);
                          } else {
                            _selectedAvoidedCategories.add(value);
                          }
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                            color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _showCategoryExplanation(value, label, desc),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(2, 6, 8, 6),
                        child: Icon(
                          Icons.info_outline,
                          size: 15,
                          color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        if (_selectedAvoidedIngredients.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Excluded Specific Ingredients',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Color(0xFF374151)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _selectedAvoidedIngredients.entries.map((entry) {
              return InputChip(
                label: Text(entry.value),
                onDeleted: () {
                  setState(() => _selectedAvoidedIngredients.remove(entry.key));
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  /// Reusable data-driven Wrap of Nutrition Goal ChoiceChips.
  Widget _buildNutritionGoalChips() {
    return Wrap(
      spacing: _PreferencesSpacing.chipSpacing,
      runSpacing: _PreferencesSpacing.chipRunSpacing,
      children: [
        ChoiceChip(
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: _selectedNutritionGoal == null ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
              width: 1,
            ),
          ),
          backgroundColor: const Color(0xFFF3F4F6),
          selectedColor: const Color(0xFFD6EAD8),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          label: Text(
            'None',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: _selectedNutritionGoal == null ? FontWeight.w600 : FontWeight.normal,
              color: _selectedNutritionGoal == null
                  ? const Color(0xFF183B1E)
                  : const Color(0xFF4B5563),
            ),
          ),
          selected: _selectedNutritionGoal == null,
          onSelected: (selected) {
            if (selected) {
              setState(() => _selectedNutritionGoal = null);
            }
          },
        ),
        ..._nutritionGoalOptions.map((opt) {
          final val = opt['value']!;
          final isSelected = _selectedNutritionGoal == val;
          return ChoiceChip(
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: isSelected ? const Color(0xFF2E6930) : const Color(0xFFE5E7EB),
                width: 1,
              ),
            ),
            backgroundColor: const Color(0xFFF3F4F6),
            selectedColor: const Color(0xFFD6EAD8),
            labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            label: Text(
              opt['label']!,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? const Color(0xFF183B1E) : const Color(0xFF4B5563),
              ),
            ),
            selected: isSelected,
            onSelected: (selected) {
              setState(() {
                _selectedNutritionGoal = selected ? val : null;
              });
            },
          );
        }),
      ],
    );
  }

  /// Pinned bottom action bar containing the primary button.
  Widget _buildBottomActionBar({required bool isInitial}) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE5E7EB),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.only(
        left: _PreferencesSpacing.bottomActionPaddingH,
        right: _PreferencesSpacing.bottomActionPaddingH,
        top: _PreferencesSpacing.bottomActionPaddingTop,
        bottom: _PreferencesSpacing.bottomActionPaddingBottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF386A3B),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check, size: 20, color: Colors.white),
              label: Text(
                _isSaving
                    ? 'Saving...'
                    : (isInitial ? 'Save & Continue' : 'Save Preferences'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15.5,
                  color: Colors.white,
                ),
              ),
              onPressed: _isSaving ? null : _savePreferences,
            ),
          ),
        ),
      ),
    );
  }
}
