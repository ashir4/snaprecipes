import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snap_recipe/features/reels/reels_feed_provider.dart';
import 'package:snap_recipe/models/nutrition.dart';
import 'package:snap_recipe/models/recipe.dart';

Recipe _makeRecipe(String id, {String? bunnyVideoId}) {
  return Recipe(
    id: id,
    name: 'Recipe $id',
    category: 'smoothie',
    prepTimeMinutes: 5,
    difficulty: RecipeDifficulty.easy,
    imageUrl: '',
    videoUrl: '',
    bunnyVideoId: bunnyVideoId,
    ingredients: const [],
    steps: const [],
    servings: 1,
    nutrition: const Nutrition(
      calories: 100,
      protein: 1,
      carbs: 10,
      fat: 1,
      sugar: 2,
      fiber: 1,
      sodium: 10,
    ),
    createdAt: DateTime(2025, 1, 1),
  );
}

void main() {
  group('ReelsFeedNotifier', () {
    final recipes = [
      _makeRecipe('r1', bunnyVideoId: 'vid-1'),
      _makeRecipe('r2', bunnyVideoId: 'vid-2'),
      _makeRecipe('r3', bunnyVideoId: 'vid-3'),
      _makeRecipe('r4', bunnyVideoId: 'vid-4'),
      _makeRecipe('r5', bunnyVideoId: 'vid-5'),
      _makeRecipe('r6', bunnyVideoId: 'vid-6'),
      _makeRecipe('yt-only', bunnyVideoId: null),
      _makeRecipe('empty-vid', bunnyVideoId: '   '),
    ];

    test('filterBunnyReels skips null or blank bunnyVideoId', () {
      final filtered = ReelsFeedNotifier.filterBunnyReels(recipes);
      expect(filtered.map((r) => r.id).toList(), [
        'r1',
        'r2',
        'r3',
        'r4',
        'r5',
        'r6',
      ]);
    });

    test('initializeIfNeeded puts unwatched reels before watched reels', () {
      final notifier = ReelsFeedNotifier(random: Random(42));
      final watched = {'r2', 'r5'};

      notifier.initializeIfNeeded(recipes, watched);

      expect(notifier.isInitialized, isTrue);
      expect(notifier.state.length, 6);
      expect(notifier.state.take(4).toSet(), {'r1', 'r3', 'r4', 'r6'});
      expect(notifier.state.skip(4).toSet(), {'r2', 'r5'});
    });

    test('initializeIfNeeded shuffles only once and stays stable', () {
      final notifier = ReelsFeedNotifier(random: Random(7));

      notifier.initializeIfNeeded(recipes, {'r1'});
      final initialOrder = List<String>.from(notifier.state);

      // Subsequent calls (e.g. tab switch, watched update) must not reshuffle.
      notifier.initializeIfNeeded(recipes, {'r1', 'r2', 'r3'});
      expect(notifier.state, initialOrder);
    });

    test('different sessions produce different random orders', () {
      final orders = <String>{};
      for (int seed = 1; seed <= 5; seed++) {
        final notifier = ReelsFeedNotifier(random: Random(seed));
        notifier.initializeIfNeeded(recipes, const {});
        orders.add(notifier.state.join(','));
      }
      expect(orders.length, greaterThan(1));
    });

    test('syncWithRecipes appends newly added Bunny recipes to the end', () {
      final notifier = ReelsFeedNotifier(random: Random(1));
      notifier.initializeIfNeeded(recipes, const {});
      final before = List<String>.from(notifier.state);

      final updated = [
        ...recipes,
        _makeRecipe('r7', bunnyVideoId: 'vid-7'),
        _makeRecipe('yt-new', bunnyVideoId: null),
      ];

      final newIndex = notifier.syncWithRecipes(updated, currentIndex: 2);

      expect(newIndex, 2);
      expect(notifier.state.sublist(0, before.length), before);
      expect(notifier.state.last, 'r7');
      expect(notifier.state.contains('yt-new'), isFalse);
    });

    test('syncWithRecipes adjusts currentIndex when deleting before current',
        () {
      final notifier = ReelsFeedNotifier(random: Random(2));
      notifier.initializeIfNeeded(recipes, const {});
      final currentId = notifier.state[3];
      final removedId = notifier.state[1];

      final updated = recipes.where((r) => r.id != removedId).toList();
      final newIndex = notifier.syncWithRecipes(updated, currentIndex: 3);

      expect(newIndex, 2);
      expect(notifier.state[newIndex], currentId);
      expect(notifier.state.contains(removedId), isFalse);
    });

    test('syncWithRecipes keeps currentIndex when deleting after current', () {
      final notifier = ReelsFeedNotifier(random: Random(3));
      notifier.initializeIfNeeded(recipes, const {});
      final currentId = notifier.state[1];
      final removedId = notifier.state[4];

      final updated = recipes.where((r) => r.id != removedId).toList();
      final newIndex = notifier.syncWithRecipes(updated, currentIndex: 1);

      expect(newIndex, 1);
      expect(notifier.state[newIndex], currentId);
      expect(notifier.state.contains(removedId), isFalse);
    });

    test('syncWithRecipes clamps safely when deleting current or all reels',
        () {
      final notifier = ReelsFeedNotifier(random: Random(4));
      notifier.initializeIfNeeded(recipes, const {});
      final lastIdx = notifier.state.length - 1;
      final lastId = notifier.state[lastIdx];

      final withoutLast = recipes.where((r) => r.id != lastId).toList();
      final clampedIndex =
          notifier.syncWithRecipes(withoutLast, currentIndex: lastIdx);
      expect(clampedIndex, notifier.state.length - 1);

      final emptyIndex = notifier.syncWithRecipes(const [], currentIndex: 0);
      expect(emptyIndex, 0);
      expect(notifier.state, isEmpty);
    });

    test('appendNewRound never repeats the last reel first when length > 1',
        () {
      final twoReels = [
        _makeRecipe('a', bunnyVideoId: 'va'),
        _makeRecipe('b', bunnyVideoId: 'vb'),
      ];

      for (int seed = 0; seed < 50; seed++) {
        final notifier = ReelsFeedNotifier(random: Random(seed));
        notifier.initializeIfNeeded(twoReels, const {});
        final lastOfFirstRound = notifier.state.last;

        notifier.appendNewRound(twoReels);

        expect(notifier.state.length, 4);
        expect(notifier.state[2], isNot(equals(lastOfFirstRound)));
        expect(notifier.state.skip(2).toSet(), {'a', 'b'});
      }
    });

    test('appendNewRound handles single reel without throwing', () {
      final oneReel = [_makeRecipe('only', bunnyVideoId: 'v-only')];
      final notifier = ReelsFeedNotifier(random: Random(99));
      notifier.initializeIfNeeded(oneReel, const {});

      notifier.appendNewRound(oneReel);
      expect(notifier.state, ['only', 'only']);
    });

    test('refreshShuffle creates a fresh order with unwatched first', () {
      final notifier = ReelsFeedNotifier(random: Random(10));
      notifier.initializeIfNeeded(recipes, const {});
      final firstOrder = List<String>.from(notifier.state);

      final watched = {'r1', 'r2', 'r3'};
      notifier.refreshShuffle(recipes, watched);

      expect(notifier.state.length, 6);
      expect(notifier.state.take(3).toSet(), {'r4', 'r5', 'r6'});
      expect(notifier.state.skip(3).toSet(), {'r1', 'r2', 'r3'});
      expect(notifier.state, isNot(equals(firstOrder)));
    });
  });

  group('WatchedReelsNotifier', () {
    test('persists watched IDs separately from NEW badge seen IDs', () async {
      const seenKey = 'snap_recipe_seen_recipe_ids';
      SharedPreferences.setMockInitialValues({
        seenKey: ['new-badge-recipe'],
      });
      final prefs = await SharedPreferences.getInstance();

      final notifier = WatchedReelsNotifier(prefs);
      expect(notifier.state, isEmpty);
      expect(kWatchedReelsPrefsKey, isNot(equals(seenKey)));

      await notifier.markWatched('r1');
      await notifier.markWatched('r2');
      await notifier.markWatched('r1'); // duplicate no-op

      expect(notifier.state, {'r1', 'r2'});
      expect(
        prefs.getStringList(kWatchedReelsPrefsKey)?.toSet(),
        {'r1', 'r2'},
      );
      // NEW badge seen list remains untouched.
      expect(prefs.getStringList(seenKey), ['new-badge-recipe']);
    });
  });
}

