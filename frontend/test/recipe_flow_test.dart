import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakaluto/models/detection.dart';
import 'package:sakaluto/models/ingredient.dart';
import 'package:sakaluto/models/recipe_detail.dart';
import 'package:sakaluto/models/recipe_match.dart';
import 'package:sakaluto/screens/confirmation_screen.dart';
import 'package:sakaluto/screens/cooking_screen.dart';
import 'package:sakaluto/screens/recipe_match_screen.dart';
import 'package:sakaluto/screens/recipe_preview_sheet.dart';
import 'package:sakaluto/services/ingredients_service.dart';
import 'package:sakaluto/services/recipe_service.dart';

class FakeRecipeService extends RecipeService {
  final RecipeMatchResponse matchResponse;
  final RecipeDetail recipeDetail;

  FakeRecipeService({
    required this.matchResponse,
    required this.recipeDetail,
  });

  @override
  Future<RecipeMatchResponse> matchRecipes(List<int> ingredientIds, {double? budget}) async {
    return matchResponse;
  }

  @override
  Future<RecipeDetail> getRecipeDetails(
    int recipeId, {
    List<int> ingredientIds = const [],
    int? desiredServings,
  }) async {
    return recipeDetail;
  }

  @override
  Future<RecipeDetail> adaptRecipe(
    int recipeId, {
    required List<int> ingredientIds,
    int? desiredServings,
    Map<int, int> substitutions = const {},
    bool finalLetsCook = false,
  }) async {
    return recipeDetail;
  }
}

void main() {
  final testMatchItem = RecipeMatchItem(
    recipeId: 1,
    name: 'Adobong Manok',
    servings: 4,
    cookTimeMinutes: 45,
    mealType: 'Dinner',
    difficulty: 'Easy',
    category: 'CHICKEN',
    dietaryPatterns: ['HALAL'],
    completeness: 1.0,
    totalCoreCount: 4,
    matchedCoreCount: 4,
    matchedIngredients: [
      const MatchedIngredient(ingredientId: 3, name: 'Chicken', quantity: 1.0, unit: 'KG'),
      const MatchedIngredient(ingredientId: 9, name: 'Garlic', quantity: 40.0, unit: 'G'),
    ],
    missingIngredients: [],
    score: 0.95,
    missingCoreCost: 0.0,
    nutritionTags: ['High Protein'],
    explanation: 'Matches 4/4 core ingredients • Within budget',
  );

  final testMatchResponse = RecipeMatchResponse(
    recipes: [testMatchItem],
    totalMatches: 1,
  );

  final testRecipeDetail = RecipeDetail(
    recipeId: 1,
    name: 'Adobong Manok',
    description: 'Classic savory and tangy chicken adobo',
    baseServings: 4,
    desiredServings: 4,
    cookTimeMinutes: 45,
    difficulty: 'Easy',
    mealType: 'Dinner',
    availableIngredients: [
      const AdaptedIngredientItem(
        recipeIngredientId: 1,
        ingredientId: 3,
        name: 'Chicken',
        quantity: 1.0,
        unit: 'KG',
        isCoreIngredient: true,
        status: 'AVAILABLE',
        estimatedCost: 120.0,
      ),
      const AdaptedIngredientItem(
        recipeIngredientId: 2,
        ingredientId: 9,
        name: 'Garlic',
        quantity: 40.0,
        unit: 'G',
        isCoreIngredient: true,
        status: 'AVAILABLE',
        estimatedCost: 20.0,
      ),
    ],
    missingCoreIngredients: [
      const AdaptedIngredientItem(
        recipeIngredientId: 4,
        ingredientId: 21,
        name: 'Vinegar',
        quantity: 80.0,
        unit: 'ML',
        isCoreIngredient: true,
        status: 'MISSING',
        estimatedCost: 25.50,
        possibleSubstitutes: [
          SubstituteOption(
            substituteIngredientId: 22,
            name: 'Calamansi',
            quantity: 8.0,
            unit: 'PIECE',
          ),
        ],
      ),
    ],
    missingOptionalIngredients: [
      const AdaptedIngredientItem(
        recipeIngredientId: 5,
        ingredientId: 10,
        name: 'Onion',
        quantity: 1.0,
        unit: 'PIECE',
        isCoreIngredient: false,
        status: 'MISSING',
        estimatedCost: 19.50,
      ),
    ],
    allergens: ['SOY', 'WHEAT'],
    dietaryPatterns: ['HALAL'],
    calories: 320.0,
    proteinG: 28.0,
    fatG: 12.0,
    carbohydratesG: 8.0,
    nutritionTags: ['High Protein'],
    missingCost: 25.50,
    totalDishCost: 185.00,
    instructions: [
      'Marinate chicken in garlic, soy sauce, and vinegar.',
      'Brown chicken in a hot pan.',
      'Simmer until tender.',
    ],
    video: const RecipeVideo(
      videoUrl: 'https://www.youtube.com/watch?v=mtyULaM6RfQ',
      youtubeVideoId: 'mtyULaM6RfQ',
      channelName: 'Panlasang Pinoy',
      videoTitle: 'How to Cook Chicken Adobo',
      thumbnailUrl: null,
    ),
  );

  testWidgets('RecipeMatchScreen displays core count, dietary chips, and base cost without match percentage', (tester) async {
    final fakeService = FakeRecipeService(
      matchResponse: testMatchResponse,
      recipeDetail: testRecipeDetail,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RecipeMatchScreen(
          ingredientIds: const [3, 9],
          confirmedIngredientNames: const ['Chicken', 'Garlic'],
          recipeService: fakeService,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify recipe name
    expect(find.text('Adobong Manok'), findsOneWidget);

    // Verify core completeness count is displayed
    expect(find.text('4/4 core ingredients'), findsOneWidget);

    // Verify raw match percentage (e.g. 100% or 95%) is NOT displayed per spec §0
    expect(find.text('100%'), findsNothing);
    expect(find.text('95%'), findsNothing);

    // Verify dietary pattern & nutrition chips
    expect(find.text('HALAL'), findsOneWidget);
    expect(find.text('High Protein'), findsWidgets);

    // Verify cost & explanation
    expect(find.text('All core ingredients in pantry'), findsOneWidget);
    expect(find.text('Matches 4/4 core ingredients • Within budget'), findsOneWidget);

    // Verify budget input bar exists
    expect(find.text('Enter your budget (e.g. 150)'), findsOneWidget);
  });

  testWidgets('RecipePreviewSheet displays servings stepper, costs, nutrition, and unified interactive ingredients', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeService = FakeRecipeService(
      matchResponse: testMatchResponse,
      recipeDetail: testRecipeDetail,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecipePreviewSheet(
            recipeId: 1,
            confirmedIngredientIds: const [3, 9],
            recipeService: fakeService,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Header & Servings
    expect(find.text('Adobong Manok'), findsOneWidget);
    expect(find.text('Classic savory and tangy chicken adobo'), findsOneWidget);
    expect(find.text('Servings (Base: 4)'), findsOneWidget);

    // Costs & Matched count
    expect(find.text('Still to Buy'), findsOneWidget);
    expect(find.text('₱25.50'), findsWidgets);
    expect(find.text('Total Dish Cost'), findsOneWidget);
    expect(find.text('₱185.00'), findsOneWidget);
    expect(find.text('Matched'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);

    // Nutrition macros
    expect(find.text('320 kcal'), findsOneWidget);
    expect(find.text('28.0g'), findsOneWidget); // Protein

    // Unified ingredients card & substitute options
    expect(find.text('INGREDIENTS'), findsOneWidget);
    expect(find.text('Check off what you already have'), findsOneWidget);
    expect(find.text('Have it'), findsNWidgets(2));
    expect(find.text('Vinegar'), findsOneWidget);
    expect(find.text('Buy'), findsOneWidget);
    expect(find.text('Use Instead'), findsOneWidget);
    expect(find.text('Optional'), findsOneWidget);

    // Toggling the Vinegar checkbox deducts its price from Still to Buy in real time
    final checkboxes = find.byType(Checkbox);
    expect(checkboxes, findsNWidgets(4));
    await tester.tap(checkboxes.at(2)); // Vinegar checkbox
    await tester.pumpAndSettle();
    expect(find.text('₱0.00'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);

    // Let's cook button
    expect(find.text("Let's Cook"), findsOneWidget);
  });

  testWidgets('CookingScreen displays instructions, static ingredients list, video watch button, and start over', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MaterialApp(
        home: CookingScreen(
          recipe: testRecipeDetail,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify header and servings
    expect(find.text('RECIPE OVERVIEW'), findsOneWidget);
    expect(find.text('Adobong Manok'), findsWidgets);
    expect(find.text('4 Servings • 45 mins • Easy'), findsOneWidget);

    // Verify video info
    expect(find.text('WATCH RECIPE'), findsOneWidget);
    expect(find.text('How to Cook Chicken Adobo'), findsOneWidget);
    expect(find.text('Panlasang Pinoy'), findsOneWidget);
    expect(find.text('Watch'), findsOneWidget);

    // Verify static ingredients list
    expect(find.text('INGREDIENTS'), findsOneWidget);
    expect(find.text('Chicken'), findsOneWidget);
    expect(find.text('Garlic'), findsOneWidget);
    expect(find.text('Vinegar'), findsOneWidget);

    // Verify instructions steps
    expect(find.text('COOKING STEPS'), findsOneWidget);
    expect(find.text('3 STEPS'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(find.text('03'), findsOneWidget);
    expect(find.text('Marinate chicken in garlic, soy sauce, and vinegar.'), findsOneWidget);
    expect(find.text('Brown chicken in a hot pan.'), findsOneWidget);
    expect(find.text('Simmer until tender.'), findsOneWidget);

    // Verify Start Over and Finish Cooking buttons
    expect(find.text('Start Over'), findsOneWidget);
    expect(find.text('Finish Cooking & Return Home'), findsOneWidget);
  });

  testWidgets('ConfirmationScreen manual entry displays quick-add chips and disables confirm until item added', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeIngService = FakeIngredientsService();

    await tester.pumpWidget(
      MaterialApp(
        home: ConfirmationScreen(
          initialDetections: const [],
          isManualEntry: true,
          ingredientsService: fakeIngService,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Title
    expect(find.text('Enter Ingredients'), findsOneWidget);

    // Verify empty state text
    expect(find.text('No ingredients added yet'), findsOneWidget);

    // Verify Quick Add chip categories exist
    expect(find.text('PANTRY BASICS'), findsOneWidget);
    expect(find.text('QUICK ADD NON-DETECTABLE STAPLES'), findsOneWidget);
    expect(find.text('COMMON INGREDIENTS'), findsOneWidget);
    expect(find.text('DETECTED & ADDED INGREDIENTS (0)'), findsOneWidget);

    // Verify chips
    expect(find.text('Salt'), findsOneWidget);
    expect(find.text('Vinegar'), findsOneWidget);
    expect(find.text('Chicken'), findsOneWidget);

    // Confirm button is initially disabled
    final confirmFinder = find.widgetWithText(FilledButton, 'Confirm (0) Ingredients');
    final button = tester.widget<FilledButton>(confirmFinder);
    expect(button.onPressed, isNull);

    // Tap 'Salt' chip
    await tester.tap(find.text('Salt'));
    await tester.pumpAndSettle();

    // Verify Salt is added to list and button enabled
    expect(find.text('Confirm (1) Ingredients'), findsOneWidget);
    final enabledButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm (1) Ingredients'));
    expect(enabledButton.onPressed, isNotNull);
  });

  testWidgets('ConfirmationScreen displays confidence and Check this badge for low-confidence detections', (tester) async {
    final detections = [
      const DetectionItem(
        label: 'chicken',
        confidence: 0.925,
        ingredientId: 3,
        ingredientName: 'Chicken',
      ),
      const DetectionItem(
        label: 'garlic',
        confidence: 0.421,
        ingredientId: 9,
        ingredientName: 'Garlic',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: ConfirmationScreen(
          initialDetections: detections,
          isManualEntry: false,
          ingredientsService: FakeIngredientsService(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // High confidence item shows percentage
    expect(find.text('92.5% confidence'), findsOneWidget);

    // Low confidence item shows percentage and Check this badge
    expect(find.text('42.1% confidence'), findsOneWidget);
    expect(find.text('Check this'), findsOneWidget);
  });

  testWidgets('ConfirmationScreen displays unresolved detections and blocks Confirm until removed', (tester) async {
    final detections = [
      const DetectionItem(
        label: 'chicken',
        confidence: 0.90,
        ingredientId: 3,
        ingredientName: 'Chicken',
      ),
      const DetectionItem(
        label: 'mystery_label',
        confidence: 0.65,
        ingredientId: null,
        ingredientName: null,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: ConfirmationScreen(
          initialDetections: detections,
          isManualEntry: false,
          ingredientsService: FakeIngredientsService(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Unresolved detection banner and item are shown
    expect(
      find.text('1 unrecognized detection(s) must be mapped or removed before confirming.'),
      findsOneWidget,
    );
    expect(find.text('mystery label'), findsOneWidget);

    // Confirm button is disabled while unresolved detection remains
    final confirmFinder = find.widgetWithText(FilledButton, 'Confirm (1) Ingredients');
    expect(tester.widget<FilledButton>(confirmFinder).onPressed, isNull);

    // Remove the unresolved detection (first delete button in the list)
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();

    // Unresolved item removed and Confirm button enabled
    expect(find.text('mystery label'), findsNothing);
    expect(tester.widget<FilledButton>(confirmFinder).onPressed, isNotNull);
  });

  testWidgets('CookingScreen displays static cookbook ingredients without checkboxes or pantry badges', (tester) async {
    final adaptedRecipe = RecipeDetail(
      recipeId: 1,
      name: 'Adobong Manok',
      baseServings: 4,
      desiredServings: 4,
      cookTimeMinutes: 45,
      difficulty: 'Easy',
      mealType: 'Dinner',
      availableIngredients: [
        const AdaptedIngredientItem(
          recipeIngredientId: 1,
          ingredientId: 3,
          name: 'Chicken',
          quantity: 1.0,
          unit: 'KG',
          isCoreIngredient: true,
          status: 'AVAILABLE',
        ),
      ],
      missingCoreIngredients: [
        const AdaptedIngredientItem(
          recipeIngredientId: 2,
          ingredientId: 21,
          name: 'Vinegar',
          quantity: 60.0,
          unit: 'ML',
          isCoreIngredient: true,
          status: 'MISSING',
        ),
        const AdaptedIngredientItem(
          recipeIngredientId: 3,
          ingredientId: 20,
          name: 'Soy Sauce',
          quantity: 60.0,
          unit: 'ML',
          isCoreIngredient: true,
          status: 'SUBSTITUTED',
          selectedSubstitute: SubstituteOption(
            substituteIngredientId: 30,
            name: 'Tamari',
            quantity: 60.0,
            unit: 'ML',
          ),
        ),
      ],
      missingOptionalIngredients: [],
      allergens: [],
      dietaryPatterns: [],
      nutritionTags: [],
      instructions: ['Step 1: Cook everything'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CookingScreen(recipe: adaptedRecipe),
      ),
    );

    await tester.pumpAndSettle();

    // Verify static cookbook rows and substituted name
    expect(find.text('Chicken'), findsOneWidget);
    expect(find.text('1 kg'), findsOneWidget);
    expect(find.text('Vinegar'), findsOneWidget);
    expect(find.text('Tamari (replaces Soy Sauce)'), findsOneWidget);
    expect(find.text('60 ml'), findsNWidgets(2));

    // Verify no checkboxes or status badges on CookingScreen
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('In Pantry'), findsNothing);
    expect(find.text('To Buy'), findsNothing);
    expect(find.text('Replaced'), findsNothing);
  });

  testWidgets('Complete flow: RecipeMatchScreen -> RecipePreviewSheet -> Confirm & Cook -> CookingScreen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeRecipeService = FakeRecipeService(
      matchResponse: testMatchResponse,
      recipeDetail: testRecipeDetail,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RecipeMatchScreen(
          ingredientIds: const [3, 9],
          confirmedIngredientNames: const ['Chicken', 'Garlic'],
          recipeService: fakeRecipeService,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap on recipe card
    expect(find.text('Adobong Manok'), findsOneWidget);
    await tester.tap(find.text('Adobong Manok'));
    await tester.pumpAndSettle();

    // Verify RecipePreviewSheet is opened
    expect(find.text("Let's Cook"), findsOneWidget);

    // Tap Let's Cook button
    await tester.tap(find.text("Let's Cook"));
    await tester.pumpAndSettle();

    // Verify dialog pops up
    expect(find.text('Confirm & Cook'), findsOneWidget);

    // Tap Confirm & Cook
    await tester.tap(find.text('Confirm & Cook'));
    await tester.pumpAndSettle();

    // Verify CookingScreen is reached and rendered
    expect(find.byType(CookingScreen), findsOneWidget);
    expect(find.text('RECIPE OVERVIEW'), findsOneWidget);
    expect(find.text('INGREDIENTS'), findsOneWidget);
    expect(find.text('COOKING STEPS'), findsOneWidget);
    expect(find.text('Finish Cooking & Return Home'), findsOneWidget);
  });
}

class FakeIngredientsService extends IngredientsService {
  @override
  Future<QuickAddIngredients> getQuickAddIngredients({bool includeDetectable = false}) async {
    return const QuickAddIngredients(
      basics: [
        Ingredient(ingredientId: 10, name: 'Salt'),
        Ingredient(ingredientId: 11, name: 'Cooking Oil'),
      ],
      nonDetectable: [
        Ingredient(ingredientId: 21, name: 'Vinegar'),
        Ingredient(ingredientId: 20, name: 'Soy Sauce'),
      ],
      detectable: [
        Ingredient(ingredientId: 3, name: 'Chicken'),
        Ingredient(ingredientId: 9, name: 'Garlic'),
      ],
    );
  }
}
