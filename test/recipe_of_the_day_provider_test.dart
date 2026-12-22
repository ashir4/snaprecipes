import 'package:flutter_test/flutter_test.dart';
import 'package:snap_recipe/features/home/recipe_of_the_day_provider.dart';
import 'package:snap_recipe/models/nutrition.dart';
import 'package:snap_recipe/models/recipe.dart';

Recipe _makeRecipe(
  String id, {
  String imageUrl = 'https://example.com/img.jpg',
  String? bunnyVideoId,
  String? youtubeVideoId,
  String? featuredDate,
  DateTime? updatedAt,
  DateTime? createdAt,
}) {
  return Recipe(
    id: id,
    name: 'Recipe $id',
    category: 'smoothie',
    prepTimeMinutes: 5,
    difficulty: RecipeDifficulty.easy,
    imageUrl: imageUrl,
    bunnyVideoId: bunnyVideoId,
    youtubeVideoId: youtubeVideoId,
    videoUrl: '',
    ingredients: const [],
    steps: const [],
    servings: 1,
    nutrition: const Nutrition(
      calories: 100,
      protein: 2,
      carbs: 15,
      fat: 3,
      sugar: 5,
      fiber: 2,
      sodium: 20,
    ),
    featuredDate: featuredDate,
    updatedAt: updatedAt,
    createdAt: createdAt ?? DateTime.utc(2025, 1, 1),
  );
}

void main() {
  group('recipeDayKeyFor & countdown', () {
    test('dayKey flips at exactly 14:00:00 UTC (7:00 PM Pakistan)', () {
      final justBefore = DateTime.utc(2026, 12, 22, 13, 59, 59);
      final exactChange = DateTime.utc(2026, 12, 22, 14, 0, 0);
      final justAfter = DateTime.utc(2026, 12, 22, 14, 0, 1);

      expect(recipeDayKeyFor(justBefore), '2026-12-21');
      expect(recipeDayKeyFor(exactChange), '2026-12-22');
      expect(recipeDayKeyFor(justAfter), '2026-12-22');
    });

    test('countdown target is always the next 14:00:00 UTC in the future', () {
      final justBefore = DateTime.utc(2026, 12, 22, 13, 59, 59);
      final exactChange = DateTime.utc(2026, 12, 22, 14, 0, 0);
      final justAfter = DateTime.utc(2026, 12, 22, 14, 0, 1);

      expect(
        nextRecipeChangeUtc(justBefore),
        DateTime.utc(2026, 12, 22, 14, 0, 0),
      );
      expect(
        formatRecipeCountdown(timeUntilNextRecipeChange(justBefore)),
        '00:00:01',
      );

      expect(
        nextRecipeChangeUtc(exactChange),
        DateTime.utc(2026, 12, 23, 14, 0, 0),
      );
      expect(
        formatRecipeCountdown(timeUntilNextRecipeChange(exactChange)),
        '24:00:00',
      );

      expect(
        nextRecipeChangeUtc(justAfter),
        DateTime.utc(2026, 12, 23, 14, 0, 0),
      );
      expect(
        formatRecipeCountdown(timeUntilNextRecipeChange(justAfter)),
        '23:59:59',
      );
    });

    test('formatRecipeCountdown clamps negative durations to 00:00:00', () {
      expect(
        formatRecipeCountdown(const Duration(seconds: -5)),
        '00:00:00',
      );
    });

    test('fnv1aHash is stable and deterministic', () {
      expect(fnv1aHash('2026-12-22recipe-1'), fnv1aHash('2026-12-22recipe-1'));
      expect(
        fnv1aHash('2026-12-22recipe-1'),
        isNot(equals(fnv1aHash('2026-12-23recipe-1'))),
      );
      // Known standard 32-bit FNV-1a test vectors
      expect(fnv1aHash(''), 0x811c9dc5);
      expect(fnv1aHash('a'), 0xe40c292c);
      expect(fnv1aHash('foobar'), 0xbf9cf968);
    });
  });

  group('pickRecipeOfTheDay', () {
    test('admin choice for today wins immediately', () {
      final now = DateTime.utc(2026, 12, 22, 14, 5, 0); // dayKey: 2026-12-22
      final recipes = [
        _makeRecipe('r1'),
        _makeRecipe('r2', featuredDate: '2026-12-22'),
        _makeRecipe('r3'),
      ];

      expect(pickRecipeOfTheDay(recipes, now: now)?.id, 'r2');
    });

    test('when multiple recipes share today featuredDate, most recently updated wins', () {
      final now = DateTime.utc(2026, 12, 22, 15, 0, 0);
      final recipes = [
        _makeRecipe(
          'older',
          featuredDate: '2026-12-22',
          updatedAt: DateTime.utc(2026, 12, 22, 10, 0, 0),
        ),
        _makeRecipe(
          'newer',
          featuredDate: '2026-12-22',
          updatedAt: DateTime.utc(2026, 12, 22, 12, 30, 0),
        ),
      ];

      expect(pickRecipeOfTheDay(recipes, now: now)?.id, 'newer');
    });

    test('old admin choice from a past date is ignored today', () {
      final nowBefore = DateTime.utc(2026, 12, 22, 13, 59, 59); // dayKey: 2026-12-21
      final nowAfter = DateTime.utc(2026, 12, 22, 14, 0, 0); // dayKey: 2026-12-22
      final recipes = [
        _makeRecipe('admin-yesterday', featuredDate: '2026-12-21'),
        _makeRecipe('r2'),
        _makeRecipe('r3'),
        _makeRecipe('r4'),
      ];

      expect(pickRecipeOfTheDay(recipes, now: nowBefore)?.id, 'admin-yesterday');
      expect(
        pickRecipeOfTheDay(recipes, now: nowAfter)?.id,
        isNot(equals('admin-yesterday')),
      );
    });

    test('automatic pick is identical regardless of input list order', () {
      final now = DateTime.utc(2026, 12, 22, 18, 0, 0);
      final recipesA = [
        _makeRecipe('alpha'),
        _makeRecipe('beta'),
        _makeRecipe('gamma'),
        _makeRecipe('delta'),
        _makeRecipe('epsilon'),
      ];
      final recipesB = recipesA.reversed.toList();

      expect(
        pickRecipeOfTheDay(recipesA, now: now)?.id,
        pickRecipeOfTheDay(recipesB, now: now)?.id,
      );
    });

    test('skips recipes without an image and handles single recipe', () {
      final now = DateTime.utc(2026, 12, 22, 16, 0, 0);
      final onlyNoImages = [
        _makeRecipe('no-img-1', imageUrl: ''),
        _makeRecipe('no-img-2', imageUrl: '   '),
      ];
      expect(pickRecipeOfTheDay(onlyNoImages, now: now), isNull);

      final singleWithImage = [
        _makeRecipe('no-img', imageUrl: ''),
        _makeRecipe('only-img', imageUrl: 'https://example.com/ok.jpg'),
      ];
      expect(pickRecipeOfTheDay(singleWithImage, now: now)?.id, 'only-img');
    });

    test('never repeats on consecutive days with <= 7 recipes', () {
      final recipes = List.generate(5, (i) => _makeRecipe('r$i'));
      String? prevId;

      for (int day = 1; day <= 20; day++) {
        final now = DateTime.utc(2026, 12, day, 14, 0, 0);
        final picked = pickRecipeOfTheDay(recipes, now: now);
        expect(picked, isNotNull);
        if (prevId != null) {
          expect(picked!.id, isNot(equals(prevId)),
              reason: 'Day $day repeated $prevId');
        }
        prevId = picked!.id;
      }
    });

    test('skips previous 7 days (including admin choices) when > 7 recipes', () {
      final recipes = List.generate(12, (i) => _makeRecipe('r$i'));
      final recent = <String>[];

      for (int day = 1; day <= 20; day++) {
        final now = DateTime.utc(2026, 12, day, 14, 0, 0);
        final picked = pickRecipeOfTheDay(recipes, now: now)!;

        // With 12 recipes, today's pick must not appear in the previous 7 days.
        final windowStart = recent.length > 7 ? recent.length - 7 : 0;
        final last7 = recent.sublist(windowStart).toSet();
        expect(last7.contains(picked.id), isFalse,
            reason: 'Day $day picked ${picked.id} which was in last 7 days: $last7');
        recent.add(picked.id);
      }

      // Now verify an admin choice on day 15 blocks it from auto-pick for days 16..22.
      final withAdmin = recipes.map((r) {
        if (r.id == 'r0') {
          return _makeRecipe('r0', featuredDate: '2026-12-15');
        }
        return r;
      }).toList();

      expect(
        pickRecipeOfTheDay(withAdmin, now: DateTime.utc(2026, 12, 15, 14, 0, 0))?.id,
        'r0',
      );
      for (int day = 16; day <= 22; day++) {
        final picked = pickRecipeOfTheDay(
          withAdmin,
          now: DateTime.utc(2026, 12, day, 14, 0, 0),
        );
        expect(picked?.id, isNot(equals('r0')),
            reason: 'Admin choice r0 on 2026-12-15 must be skipped on day $day');
      }
    });
  });
}

