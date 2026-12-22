import '../../core/utils/food_emoji.dart';
import '../../models/ingredient.dart';
import '../../models/recipe.dart';

const List<String> multiWordKeys = [
  'peanut butter',
  'condensed milk',
  'ice cream',
  'cream cheese',
  'cocoa powder',
  'baking powder',
  'brown sugar',
  'vanilla extract',
  'lemon juice',
  'olive oil',
];

const List<String> wordsToRemove = [
  'chopped', 'frozen', 'fresh', 'sliced', 'diced', 'ground',
  'unsweetened', 'sweetened', 'large', 'small', 'ripe', 'cold',
  'warm', 'melted', 'crushed', 'powdered', 'plain', 'whole', 'optional',
];

const Set<String> alwaysAvailableKeys = {'water', 'ice', 'salt'};

/// Normalizes an ingredient name into a canonical key.
String getCanonicalIngredientKey(String rawName) {
  final lower = rawName.toLowerCase().trim();

  // Multi-word overrides first
  for (final mw in multiWordKeys) {
    if (lower.contains(mw)) return mw;
  }

  // Remove parentheses content, e.g. "Almond Milk (Unsweetened)"
  var s = lower.replaceAll(RegExp(r'\(.*?\)') , '');

  // Remove modifier words
  for (final w in wordsToRemove) {
    s = s.replaceAll(RegExp(r'\b' + w + r'\b', caseSensitive: false), '');
  }

  s = s.trim().replaceAll(RegExp(r'\s+'), ' ');

  // Simple singularization
  if (s.endsWith('ies') && s.length > 4) {
    s = '${s.substring(0, s.length - 3)}y';
  } else if (s.endsWith('es') && s.length > 4 && !s.endsWith('ches') && !s.endsWith('shes')) {
    s = s.substring(0, s.length - 2);
  } else if (s.endsWith('s') && s.length > 3 && !s.endsWith('ss')) {
    s = s.substring(0, s.length - 1);
  }

  return s.trim();
}

class SelectableIngredient {
  final String key;
  final String displayName;
  final String emoji;
  final int recipeCount;

  const SelectableIngredient({
    required this.key,
    required this.displayName,
    required this.emoji,
    required this.recipeCount,
  });
}

/// Builds a sorted list of selectable ingredient chips from all recipes.
List<SelectableIngredient> buildIngredientChips(List<Recipe> recipes) {
  final counts = <String, int>{};

  for (final recipe in recipes) {
    final keys = <String>{};
    for (final ing in recipe.ingredients) {
      final k = getCanonicalIngredientKey(ing.name);
      if (k.isNotEmpty && !alwaysAvailableKeys.contains(k)) {
        keys.add(k);
      }
    }
    for (final k in keys) {
      counts[k] = (counts[k] ?? 0) + 1;
    }
  }

  final list = counts.entries.map((e) {
    final k = e.key;
    final displayName = k.isEmpty ? k : k[0].toUpperCase() + k.substring(1);
    final emoji = FoodEmoji.forIngredient(k);
    return SelectableIngredient(
      key: k,
      displayName: displayName,
      emoji: emoji,
      recipeCount: e.value,
    );
  }).toList();

  list.sort((a, b) {
    if (a.recipeCount != b.recipeCount) {
      return b.recipeCount.compareTo(a.recipeCount);
    }
    return a.displayName.compareTo(b.displayName);
  });

  return list;
}

class RecipeMatchResult {
  final Recipe recipe;
  final int matchedCount;
  final int totalCount;
  final double matchPercentage;
  final List<Ingredient> missingIngredients;
  final String missingSummary;

  const RecipeMatchResult({
    required this.recipe,
    required this.matchedCount,
    required this.totalCount,
    required this.matchPercentage,
    required this.missingIngredients,
    required this.missingSummary,
  });
}

/// Calculates match percentage and missing items for each recipe.
List<RecipeMatchResult> computeRecipeMatches({
  required List<Recipe> recipes,
  required Set<String> selectedKeys,
}) {
  final results = <RecipeMatchResult>[];

  for (final recipe in recipes) {
    if (recipe.ingredients.isEmpty) continue;

    final recipeKeyMap = <String, Ingredient>{};
    for (final ing in recipe.ingredients) {
      final k = getCanonicalIngredientKey(ing.name);
      if (k.isNotEmpty) {
        recipeKeyMap[k] = ing;
      }
    }

    final totalKeys = recipeKeyMap.keys.toSet();
    if (totalKeys.isEmpty) continue;

    final matchedKeys = totalKeys
        .where((k) => selectedKeys.contains(k) || alwaysAvailableKeys.contains(k))
        .toSet();

    if (matchedKeys.isEmpty) continue;

    final missingKeys = totalKeys.where((k) => !matchedKeys.contains(k)).toList();
    final missingIngredients = missingKeys.map((k) => recipeKeyMap[k]!).toList();
    final missingSummary = missingKeys
        .map((k) => k.isEmpty ? k : k[0].toUpperCase() + k.substring(1))
        .join(', ');

    final matchedCount = matchedKeys.length;
    final totalCount = totalKeys.length;
    final matchPercentage = matchedCount / totalCount;

    results.add(RecipeMatchResult(
      recipe: recipe,
      matchedCount: matchedCount,
      totalCount: totalCount,
      matchPercentage: matchPercentage,
      missingIngredients: missingIngredients,
      missingSummary: missingSummary,
    ));
  }

  results.sort((a, b) {
    if ((a.matchPercentage - b.matchPercentage).abs() > 0.001) {
      return b.matchPercentage.compareTo(a.matchPercentage);
    }
    return a.missingIngredients.length.compareTo(b.missingIngredients.length);
  });

  return results;
}
