import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakaluto/screens/preferences_screen.dart';
import 'package:sakaluto/services/preferences_service.dart';
import 'package:sakaluto/services/token_storage.dart';

class FakePreferencesService extends PreferencesService {
  UserPreferencesData data = UserPreferencesData(
    allergy: ['PEANUT'],
    dietaryPattern: ['VEGAN'],
    nutritionGoal: 'HIGH_PROTEIN',
    hasPreferencesSet: true,
  );

  @override
  Future<Map<String, List<Map<String, String>>>?> getPreferenceOptions() async {
    return null;
  }

  @override
  Future<UserPreferencesData> getPreferences() async {
    return data;
  }

  @override
  Future<UserPreferencesData> updatePreferences({
    required List<String> allergy,
    required List<String> dietaryPattern,
    String? nutritionGoal,
    List<int>? avoidedIngredientIds,
    List<String>? avoidedCategories,
    bool? privacyConsent,
  }) async {
    data = UserPreferencesData(
      allergy: allergy,
      dietaryPattern: dietaryPattern,
      nutritionGoal: nutritionGoal,
      avoidedIngredientIds: avoidedIngredientIds ?? const [],
      avoidedCategories: avoidedCategories ?? const [],
      hasPreferencesSet: true,
    );
    return data;
  }
}

class FakeTokenStorage extends TokenStorage {
  bool onboardingCompleted = false;

  @override
  Future<bool> isOnboardingCompleted() async => onboardingCompleted;

  @override
  Future<void> setOnboardingCompleted(bool completed) async {
    onboardingCompleted = completed;
  }
}

void main() {
  testWidgets('PreferencesScreen loads and displays saved preferences', (tester) async {
    final fakeService = FakePreferencesService();
    final fakeTokenStorage = FakeTokenStorage();

    await tester.pumpWidget(
      MaterialApp(
        home: PreferencesScreen(
          preferencesService: fakeService,
          tokenStorage: fakeTokenStorage,
        ),
      ),
    );

    // Initial loading indicator
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Let async _loadPreferences finish
    await tester.pumpAndSettle();

    // Verify sections are visible
    expect(find.text('Allergens to Avoid'), findsOneWidget);
    expect(find.text('Dietary Patterns'), findsOneWidget);
    expect(find.text('Nutrition Goal'), findsOneWidget);
    expect(find.text('(Optional)'), findsOneWidget);
    expect(find.text('Save Preferences'), findsOneWidget);

    // Verify 'None' chip exists in all 3 sections (Allergens, Dietary Patterns, Nutrition Goal)
    expect(find.widgetWithText(ChoiceChip, 'None'), findsNWidgets(3));

    // Verify chips reflect initial fake data
    final peanutChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Peanut'),
    );
    expect(peanutChip.selected, isTrue);

    final eggChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Egg'),
    );
    expect(eggChip.selected, isFalse);

    // Toggle Egg allergy
    await tester.tap(find.widgetWithText(FilterChip, 'Egg'));
    await tester.pumpAndSettle();

    final eggChipAfter = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Egg'),
    );
    expect(eggChipAfter.selected, isTrue);

    // Scroll to and tap Save Preferences
    await tester.ensureVisible(find.text('Save Preferences'));
    await tester.tap(find.text('Save Preferences'));
    await tester.pumpAndSettle();

    // Verify SnackBar appears
    expect(find.text('Preferences saved successfully!'), findsOneWidget);
    expect(fakeService.data.allergy, containsAll(['PEANUT', 'EGG']));
    expect(fakeTokenStorage.onboardingCompleted, isTrue);
  });

  testWidgets('Tapping info icon shows dietary pattern explanation', (tester) async {
    final fakeService = FakePreferencesService();
    final fakeTokenStorage = FakeTokenStorage();

    await tester.pumpWidget(
      MaterialApp(
        home: PreferencesScreen(
          preferencesService: fakeService,
          tokenStorage: fakeTokenStorage,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap info icon
    await tester.tap(find.byIcon(Icons.info_outline).first);
    await tester.pumpAndSettle();

    // Dialog should appear with explanation
    expect(find.text('Vegetarian'), findsWidgets);
    expect(find.textContaining('No meat, poultry, fish, or shellfish'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);

    // Close dialog
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Got it'), findsNothing);
  });

  testWidgets('Onboarding mode shows Skip button, clears preferences to empty/null, and navigates Home', (tester) async {
    final fakeService = FakePreferencesService();
    final fakeTokenStorage = FakeTokenStorage();

    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/preferences',
        routes: {
          '/preferences': (_) => PreferencesScreen(
                preferencesService: fakeService,
                tokenStorage: fakeTokenStorage,
                isInitialSetup: true,
              ),
          '/': (_) => const Scaffold(body: Text('Home Screen')),
        },
      ),
    );
    await tester.pumpAndSettle();

    // Verify Skip button and Save & Continue are visible
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Save & Continue'), findsOneWidget);

    // Tapping Skip shows confirmation modal
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Skip Preferences?'), findsOneWidget);
    expect(find.textContaining('profile settings'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Skip for Now'), findsOneWidget);

    // Tapping Skip for Now clears preferences to empty/null and navigates to Home
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();

    expect(find.text('Home Screen'), findsOneWidget);
    expect(fakeTokenStorage.onboardingCompleted, isTrue);
    expect(fakeService.data.allergy, isEmpty);
    expect(fakeService.data.dietaryPattern, isEmpty);
    expect(fakeService.data.nutritionGoal, isNull);
  });
}
