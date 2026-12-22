import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snap_recipe/core/theme/app_theme.dart';
import 'package:snap_recipe/core/widgets/app_network_image.dart';
import 'package:snap_recipe/data/local_storage_service.dart';
import 'package:snap_recipe/data/recipes_provider.dart';
import 'package:snap_recipe/features/my_notes/my_notes_screen.dart';
import 'package:snap_recipe/models/nutrition.dart';
import 'package:snap_recipe/models/recipe.dart';

final _testRecipes = [
  Recipe(
    id: 'r1',
    name: 'Mango Smoothie',
    category: 'smoothie',
    prepTimeMinutes: 5,
    difficulty: RecipeDifficulty.easy,
    imageUrl: '',
    bunnyVideoId: '11111111-1111-1111-1111-111111111111',
    videoUrl: '',
    ingredients: const [],
    steps: const [],
    servings: 1,
    nutrition: const Nutrition(
      calories: 180,
      protein: 4,
      carbs: 30,
      fat: 2,
      sugar: 18,
      fiber: 3,
      sodium: 20,
    ),
    createdAt: DateTime(2025, 1, 1),
  ),
  Recipe(
    id: 'r2',
    name: 'Berry Parfait',
    category: 'breakfast',
    prepTimeMinutes: 10,
    difficulty: RecipeDifficulty.easy,
    imageUrl: 'https://example.com/berry.jpg',
    videoUrl: '',
    ingredients: const [],
    steps: const [],
    servings: 1,
    nutrition: const Nutrition(
      calories: 220,
      protein: 8,
      carbs: 28,
      fat: 6,
      sugar: 12,
      fiber: 4,
      sodium: 45,
    ),
    createdAt: DateTime(2025, 1, 2),
  ),
  Recipe(
    id: 'r3',
    name: 'Avocado Toast',
    category: 'breakfast',
    prepTimeMinutes: 7,
    difficulty: RecipeDifficulty.easy,
    imageUrl: '',
    videoUrl: '',
    ingredients: const [],
    steps: const [],
    servings: 1,
    nutrition: const Nutrition(
      calories: 260,
      protein: 6,
      carbs: 24,
      fat: 16,
      sugar: 2,
      fiber: 7,
      sodium: 180,
    ),
    createdAt: DateTime(2025, 1, 3),
  ),
];

void main() {
  group('NotesNotifier persistence & Undo', () {
    test('removeNote truly deletes from storage without touching other keys',
        () async {
      SharedPreferences.setMockInitialValues({
        'snap_recipe_favorite_ids': ['r1', 'r2'],
        'snap_recipe_cookbooks': '[]',
        'snap_recipe_grocery_list_v1': '[]',
        'snap_recipe_notes': jsonEncode({
          'r1': 'First note',
          'r2': 'Middle note',
          'r3': 'Last note',
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(prefs);
      final notifier = NotesNotifier(storage);

      await notifier.removeNote('r2');

      // Re-create notifier to simulate full app restart.
      final restarted = NotesNotifier(LocalStorageService(prefs));
      expect(restarted.state.keys.toList(), ['r1', 'r3']);
      expect(restarted.state.containsKey('r2'), isFalse);

      // Other local data untouched.
      expect(prefs.getStringList('snap_recipe_favorite_ids'), ['r1', 'r2']);
      expect(prefs.getString('snap_recipe_cookbooks'), '[]');
      expect(prefs.getString('snap_recipe_grocery_list_v1'), '[]');
    });

    test('setNote with blank or whitespace-only text deletes the note', () async {
      SharedPreferences.setMockInitialValues({
        'snap_recipe_notes': jsonEncode({'r1': 'Extra honey'}),
      });
      final prefs = await SharedPreferences.getInstance();
      final notifier = NotesNotifier(LocalStorageService(prefs));

      await notifier.setNote('r1', '   \n  ');

      final restarted = NotesNotifier(LocalStorageService(prefs));
      expect(restarted.state, isEmpty);
    });

    test('restoreNoteAt restores exact note in exact same position', () async {
      SharedPreferences.setMockInitialValues({
        'snap_recipe_notes': jsonEncode({
          'r1': 'First',
          'r2': 'Middle',
          'r3': 'Last',
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      final notifier = NotesNotifier(LocalStorageService(prefs));

      await notifier.removeNote('r2');
      expect(notifier.state.keys.toList(), ['r1', 'r3']);

      await notifier.restoreNoteAt('r2', 'Middle', 1);
      expect(notifier.state.keys.toList(), ['r1', 'r2', 'r3']);
      expect(notifier.state['r2'], 'Middle');

      // Persisted across restart in exact order.
      final restarted = NotesNotifier(LocalStorageService(prefs));
      expect(restarted.state.keys.toList(), ['r1', 'r2', 'r3']);
    });
  });

  group('MyNotesScreen UI', () {
    testWidgets('uses RecipeImage, shows 3-dot menu, deletes with Undo, and shows empty state',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'snap_recipe_notes': jsonEncode({'r1': 'Blend with extra ice'}),
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipesProvider.overrideWith((ref) => Stream.value(_testRecipes)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MyNotesScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Uses shared RecipeImage helper, never old fork-and-knife icon.
      expect(find.byType(RecipeImage), findsOneWidget);
      expect(find.byIcon(Icons.restaurant_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);

      // Open 3-dot menu and delete.
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Edit note'), findsOneWidget);
      expect(find.text('Delete note'), findsOneWidget);

      await tester.tap(find.text('Delete note'));
      await tester.pumpAndSettle();

      // Empty state appears with exact copy, plus Undo snackbar.
      expect(find.text('No notes yet'), findsOneWidget);
      expect(
        find.text('Open a recipe and add your own tips'),
        findsOneWidget,
      );
      expect(find.text('Note deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Tap Undo and confirm note is restored immediately.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Mango Smoothie'), findsOneWidget);
      expect(find.text('Blend with extra ice'), findsOneWidget);
    });

    testWidgets('swipe left deletes note and persists removal', (tester) async {
      SharedPreferences.setMockInitialValues({
        'snap_recipe_notes': jsonEncode({'r2': 'Add extra berries'}),
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            recipesProvider.overrideWith((ref) => Stream.value(_testRecipes)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MyNotesScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      await tester.drag(find.text('Berry Parfait'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(find.text('No notes yet'), findsOneWidget);
      expect(find.text('Note deleted'), findsOneWidget);
      expect(
        LocalStorageService(prefs).loadNotes().containsKey('r2'),
        isFalse,
      );

      // Advance past the 5.1s snackbar safety timer so no timer stays pending.
      await tester.pump(const Duration(seconds: 6));
    });
  });
}

