import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snap_recipe/core/widgets/recipe_tile.dart';
import 'package:snap_recipe/data/local_storage_service.dart';
import 'package:snap_recipe/data/recipes_provider.dart';
import 'package:snap_recipe/features/recipe_detail/recipe_detail_screen.dart';
import 'package:snap_recipe/features/saved/cookbook_detail_screen.dart';
import 'package:snap_recipe/features/saved/saved_screen.dart';
import 'package:snap_recipe/main.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget buildTestableWidget(Widget child) {
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        home: child,
      ),
    );
  }

  testWidgets('SnapRecipeApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const SnapRecipeApp(),
      ),
    );

    // Pump initial frames
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify 'Discover' heading appears on the initial screen
    expect(find.text('Discover'), findsOneWidget);
    // Verify bottom navigation bar contains Home tab
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('No overflow on small screen width (320px)', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320 * 2.0, 640 * 2.0);
    tester.view.devicePixelRatio = 2.0;

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const SnapRecipeApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify sections render without exceptions
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('CATEGORIES'), findsOneWidget);
    expect(find.text('LATEST VIDEOS'), findsOneWidget);
    expect(find.text('QUICK & EASY'), findsOneWidget);
  });

  testWidgets('Recipe detail screen test: Banana Strawberry Smoothie', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        const RecipeDetailScreen(recipeId: 'banana-strawberry-smoothie'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify recipe name and details
    expect(find.text('Banana Strawberry Smoothie'), findsOneWidget);
    expect(find.text('Smoothies'), findsOneWidget);
    expect(find.text('5 min'), findsOneWidget);
    expect(find.text('Nutrition Facts'), findsOneWidget);

    // Test Stepper: Increase servings from 1 to 2
    final plusButton = find.byIcon(Icons.add_rounded);
    expect(plusButton, findsOneWidget);
    await tester.tap(plusButton);
    await tester.pump();
    expect(find.text('2'), findsWidgets);

    // Test US / Metric toggle
    final usTab = find.text('US');
    expect(usTab, findsOneWidget);
    await tester.tap(usTab);
    await tester.pump();

    // Test Step marking: scroll to first step and tap it
    final firstStepText = find.textContaining('Gently peel the banana');
    expect(firstStepText, findsOneWidget);
    await tester.scrollUntilVisible(
      firstStepText,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(firstStepText);
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('Recipe detail screen test: Chocolate Mug Cake', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        const RecipeDetailScreen(recipeId: 'chocolate-mug-cake'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('5-Minute Chocolate Mug Cake'), findsOneWidget);
    expect(find.text('Cakes'), findsOneWidget);
    expect(find.text('Add Note'), findsOneWidget);
  });

  testWidgets('Recipe detail screen test: Egg Fried Rice (Small screen 320px)', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320 * 2.0, 640 * 2.0);
    tester.view.devicePixelRatio = 2.0;

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      buildTestableWidget(
        const RecipeDetailScreen(recipeId: 'egg-fried-rice'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('10-Minute Egg Fried Rice'), findsOneWidget);
    expect(find.text('Quick Meals'), findsOneWidget);
    expect(find.text('10 min'), findsOneWidget);
    expect(find.text('Nutrition Facts'), findsOneWidget);
  });

  testWidgets('Saved tab test: Cookbooks view, Create Cookbook and All Recipes tab', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        const SavedScreen(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Header check
    expect(find.text('My Recipes'), findsOneWidget);
    // Default Favorites cookbook present
    expect(find.text('Favorites'), findsOneWidget);

    // Switch to All Recipes tab
    final allRecipesTab = find.textContaining('All Recipes');
    expect(allRecipesTab, findsOneWidget);
    await tester.tap(allRecipesTab);
    await tester.pump();

    // Verify recipes appear
    expect(find.byType(RecipeTile), findsWidgets);
  });

  testWidgets('Cookbook detail test: View Favorites cookbook', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestableWidget(
        const CookbookDetailScreen(cookbookId: 'favorites'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Favorites'), findsOneWidget);
  });

  test('Persistence test: favorites, cookbooks, and notes persist across storage reloads', () async {
    final storage = LocalStorageService(prefs);

    // 1. Test favorites persistence
    final favs = {'banana-strawberry-smoothie', 'chocolate-mug-cake', 'egg-fried-rice'};
    await storage.saveFavoriteIds(favs);
    expect(storage.loadFavoriteIds(), equals(favs));

    // 2. Test cookbooks persistence
    final cookbooks = storage.loadCookbooks(favs);
    expect(cookbooks.any((c) => c.isDefault), isTrue);

    // 3. Test notes persistence
    final notes = {
      'banana-strawberry-smoothie': 'Double the strawberries!',
      'chocolate-mug-cake': 'Bake 10 seconds less for molten lava center.',
    };
    await storage.saveNotes(notes);
    expect(storage.loadNotes(), equals(notes));
  });
}
