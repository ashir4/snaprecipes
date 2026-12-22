import '../core/utils/food_emoji.dart';
import '../models/grocery_item.dart';

class GroceryUnit {
  final String key;
  final String label;
  const GroceryUnit(this.key, this.label);
}

const List<GroceryUnit> groceryUnits = [
  GroceryUnit('kg', 'kg'),
  GroceryUnit('g', 'g'),
  GroceryUnit('l', 'l'),
  GroceryUnit('ml', 'ml'),
  GroceryUnit('pcs', 'pcs'),
  GroceryUnit('dozen', 'doz'),
  GroceryUnit('pack', 'pack'),
  GroceryUnit('bottle', 'btl'),
  GroceryUnit('tbsp', 'tbsp'),
  GroceryUnit('tsp', 'tsp'),
  GroceryUnit('cup', 'cup'),
];

class CatalogItem {
  final String name;
  final List<String> aliases;
  final String emoji;
  final GroceryAisle aisle;
  final String defaultUnit;

  const CatalogItem({
    required this.name,
    required this.aliases,
    required this.emoji,
    required this.aisle,
    required this.defaultUnit,
  });
}

const List<CatalogItem> groceryCatalog = [
  CatalogItem(name: 'Flour', aliases: ['flour', 'wheat flour'], emoji: '🌾', aisle: GroceryAisle.grainsStaples, defaultUnit: 'kg'),
  CatalogItem(name: 'Rice', aliases: ['rice', 'basmati'], emoji: '🍚', aisle: GroceryAisle.grainsStaples, defaultUnit: 'kg'),
  CatalogItem(name: 'Lentils', aliases: ['lentils', 'pulse', 'dal'], emoji: '🫘', aisle: GroceryAisle.grainsStaples, defaultUnit: 'kg'),
  CatalogItem(name: 'Sugar', aliases: ['sugar'], emoji: '🍬', aisle: GroceryAisle.grainsStaples, defaultUnit: 'kg'),
  CatalogItem(name: 'Salt', aliases: ['salt'], emoji: '🧂', aisle: GroceryAisle.spicesPantry, defaultUnit: 'kg'),
  CatalogItem(name: 'Cooking oil', aliases: ['cooking oil', 'oil', 'vegetable oil'], emoji: '🫒', aisle: GroceryAisle.spicesPantry, defaultUnit: 'l'),
  CatalogItem(name: 'Ghee', aliases: ['ghee', 'butter oil'], emoji: '🧈', aisle: GroceryAisle.spicesPantry, defaultUnit: 'kg'),
  CatalogItem(name: 'Tea', aliases: ['tea', 'tea leaves'], emoji: '🍵', aisle: GroceryAisle.drinks, defaultUnit: 'pack'),
  CatalogItem(name: 'Milk', aliases: ['milk', 'fresh milk'], emoji: '🥛', aisle: GroceryAisle.dairyEggs, defaultUnit: 'l'),
  CatalogItem(name: 'Yogurt', aliases: ['yogurt', 'curd'], emoji: '🥛', aisle: GroceryAisle.dairyEggs, defaultUnit: 'kg'),
  CatalogItem(name: 'Eggs', aliases: ['eggs', 'egg'], emoji: '🥚', aisle: GroceryAisle.dairyEggs, defaultUnit: 'dozen'),
  CatalogItem(name: 'Potato', aliases: ['potato', 'potatoes'], emoji: '🥔', aisle: GroceryAisle.produce, defaultUnit: 'kg'),
  CatalogItem(name: 'Onion', aliases: ['onion', 'onions'], emoji: '🧅', aisle: GroceryAisle.produce, defaultUnit: 'kg'),
  CatalogItem(name: 'Tomato', aliases: ['tomato', 'tomatoes'], emoji: '🍅', aisle: GroceryAisle.produce, defaultUnit: 'kg'),
  CatalogItem(name: 'Ginger', aliases: ['ginger'], emoji: '🫚', aisle: GroceryAisle.produce, defaultUnit: 'g'),
  CatalogItem(name: 'Garlic', aliases: ['garlic'], emoji: '🧄', aisle: GroceryAisle.produce, defaultUnit: 'g'),
  CatalogItem(name: 'Green chili', aliases: ['green chili', 'chili'], emoji: '🌶️', aisle: GroceryAisle.produce, defaultUnit: 'g'),
  CatalogItem(name: 'Chicken', aliases: ['chicken', 'chicken meat'], emoji: '🍗', aisle: GroceryAisle.meatFish, defaultUnit: 'kg'),
  CatalogItem(name: 'Beef', aliases: ['beef'], emoji: '🥩', aisle: GroceryAisle.meatFish, defaultUnit: 'kg'),
  CatalogItem(name: 'Mutton', aliases: ['mutton', 'goat meat'], emoji: '🥩', aisle: GroceryAisle.meatFish, defaultUnit: 'kg'),
  CatalogItem(name: 'Fish', aliases: ['fish', 'seafood'], emoji: '🐟', aisle: GroceryAisle.meatFish, defaultUnit: 'kg'),
  CatalogItem(name: 'Bread', aliases: ['bread'], emoji: '🍞', aisle: GroceryAisle.bakerySnacks, defaultUnit: 'pack'),
  CatalogItem(name: 'Butter', aliases: ['butter'], emoji: '🧈', aisle: GroceryAisle.dairyEggs, defaultUnit: 'pack'),
  CatalogItem(name: 'Biscuits', aliases: ['biscuits', 'cookies', 'biscuit'], emoji: '🍪', aisle: GroceryAisle.bakerySnacks, defaultUnit: 'pack'),
  CatalogItem(name: 'Detergent', aliases: ['detergent', 'surf', 'washing powder'], emoji: '🧴', aisle: GroceryAisle.household, defaultUnit: 'kg'),
  CatalogItem(name: 'Soap', aliases: ['soap', 'bath soap'], emoji: '🧼', aisle: GroceryAisle.household, defaultUnit: 'pcs'),
  CatalogItem(name: 'Tissue', aliases: ['tissue', 'tissue paper'], emoji: '🧻', aisle: GroceryAisle.household, defaultUnit: 'pack'),
  CatalogItem(name: 'Dish soap', aliases: ['dish soap', 'dishwash', 'dishwashing liquid'], emoji: '🧽', aisle: GroceryAisle.household, defaultUnit: 'bottle'),
];

/// Searches the catalog: case-insensitive, matches name and aliases, prefix matches first, max 6 results.
List<CatalogItem> searchCatalog(String query) {
  final q = query.toLowerCase().trim();
  if (q.isEmpty) return [];

  final exactOrPrefix = <CatalogItem>[];
  final containsMatch = <CatalogItem>[];

  for (final item in groceryCatalog) {
    final nameLower = item.name.toLowerCase();
    final matchesName = nameLower.contains(q);
    final matchesAlias = item.aliases.any((a) => a.toLowerCase().contains(q));

    if (matchesName || matchesAlias) {
      final isPrefix = nameLower.startsWith(q) ||
          item.aliases.any((a) => a.toLowerCase().startsWith(q));
      if (isPrefix) {
        exactOrPrefix.add(item);
      } else {
        containsMatch.add(item);
      }
    }
  }

  final results = [...exactOrPrefix, ...containsMatch];
  return results.take(6).toList();
}

/// Returns aisle and emoji for [name], falling back to FoodEmoji and aisle 'other'.
(GroceryAisle, String, String) aisleAndEmojiFor(String name) {
  final lower = name.toLowerCase().trim();

  for (final item in groceryCatalog) {
    if (item.name.toLowerCase() == lower ||
        item.aliases.any((a) => a.toLowerCase() == lower)) {
      return (item.aisle, item.emoji, item.defaultUnit);
    }
  }

  for (final item in groceryCatalog) {
    if (lower.contains(item.name.toLowerCase()) ||
        item.aliases.any((a) => lower.contains(a.toLowerCase()))) {
      return (item.aisle, item.emoji, item.defaultUnit);
    }
  }

  final emoji = FoodEmoji.forIngredient(name);
  return (GroceryAisle.other, emoji, 'g');
}
