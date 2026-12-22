/// Maps common ingredient/food names to their best-matching emoji.
/// Matching is case-insensitive, matches whole words, and prefers the longest keyword match.
/// Returns '🥣' (bowl) if no match is found.
abstract final class FoodEmoji {
  FoodEmoji._();

  /// Returns the best emoji for [ingredientName].
  static String forIngredient(String ingredientName) {
    final lower = ingredientName.toLowerCase().trim();
    if (lower.isEmpty) return '🥣';

    String? bestEmoji;
    int maxMatchLength = -1;

    for (final entry in _map.entries) {
      final key = entry.key;
      final pattern = RegExp(r'\b' + RegExp.escape(key) + r'\b', caseSensitive: false);
      if (pattern.hasMatch(lower)) {
        if (key.length > maxMatchLength) {
          maxMatchLength = key.length;
          bestEmoji = entry.value;
        }
      }
    }

    if (bestEmoji != null) return bestEmoji;

    // Fallback: substring match with longest key if no whole-word match
    for (final entry in _map.entries) {
      final key = entry.key;
      if (lower.contains(key)) {
        if (key.length > maxMatchLength) {
          maxMatchLength = key.length;
          bestEmoji = entry.value;
        }
      }
    }

    return bestEmoji ?? '🥣';
  }

  static const Map<String, String> _map = {
    // ── Multi-word Overrides ─────────────────────────────────────────────
    'peanut butter':  '🥜',
    'ice cream':      '🍨',
    'condensed milk': '🥛',
    'cocoa powder':   '🍫',
    'green peas':     '🫛',
    'sweet potato':   '🍠',
    'baking powder':  '🫙',
    'baking soda':    '🫙',
    'olive oil':      '🫒',
    'coconut water':  '🥥',
    'soy sauce':      '🫙',
    'protein powder': '💪',
    'corn starch':    '🌽',
    'bay leaf':       '🍃',

    // ── Fruits ──────────────────────────────────────────────────────────
    'banana':         '🍌',
    'bananas':        '🍌',
    'strawberry':     '🍓',
    'strawberries':   '🍓',
    'raspberry':      '🍓',
    'raspberries':    '🍓',
    'blueberry':      '🫐',
    'blueberries':    '🫐',
    'mango':          '🥭',
    'papaya':         '🥭',
    'apple':          '🍎',
    'apples':         '🍎',
    'pomegranate':    '🍎',
    'pear':           '🍐',
    'lemon':          '🍋',
    'lime':           '🍋',
    'orange':         '🍊',
    'grape':          '🍇',
    'grapes':         '🍇',
    'fig':            '🍇',
    'watermelon':     '🍉',
    'melon':          '🍈',
    'pineapple':      '🍍',
    'peach':          '🍑',
    'apricot':        '🍑',
    'plum':           '🍑',
    'cherry':         '🍒',
    'kiwi':           '🥝',
    'coconut':        '🥥',
    'avocado':        '🥑',
    'date':           '🌴',
    'dates':          '🌴',

    // ── Vegetables ──────────────────────────────────────────────────────
    'tomato':         '🍅',
    'tomatoes':       '🍅',
    'carrot':         '🥕',
    'carrots':        '🥕',
    'broccoli':       '🥦',
    'cauliflower':    '🥦',
    'spinach':        '🥬',
    'lettuce':        '🥗',
    'celery':         '🥬',
    'cucumber':       '🥒',
    'zucchini':       '🥒',
    'corn':           '🌽',
    'onion':          '🧅',
    'onions':         '🧅',
    'garlic':         '🧄',
    'potato':         '🥔',
    'potatoes':       '🥔',
    'eggplant':       '🍆',
    'mushroom':       '🍄',
    'mushrooms':      '🍄',
    'pumpkin':        '🎃',
    'green pea':      '🫛',
    'peas':           '🫛',
    'pea':            '🫛',
    'chickpea':       '🫘',
    'chickpeas':      '🫘',
    'lentil':         '🫘',
    'lentils':        '🫘',
    'bean':           '🫘',
    'beans':          '🫘',

    // ── Dairy & Eggs ────────────────────────────────────────────────────
    'milk':           '🥛',
    'cream':          '🥛',
    'yogurt':         '🥛',
    'tofu':           '🧆',
    'butter':         '🧈',
    'ghee':           '🧈',
    'cheese':         '🧀',
    'egg':            '🥚',
    'eggs':           '🥚',

    // ── Grains & Bread ──────────────────────────────────────────────────
    'flour':          '🌾',
    'wheat':          '🌾',
    'oat':            '🌾',
    'oats':           '🌾',
    'cereal':         '🌾',
    'granola':        '🌾',
    'quinoa':         '🌾',
    'rice':           '🍚',
    'bread':          '🍞',
    'pasta':          '🍝',
    'macaroni':       '🍝',
    'spaghetti':      '🍝',
    'noodle':         '🍜',
    'noodles':        '🍜',

    // ── Protein ─────────────────────────────────────────────────────────
    'chicken':        '🍗',
    'turkey':         '🦃',
    'beef':           '🥩',
    'lamb':           '🥩',
    'mutton':         '🥩',
    'pork':           '🥩',
    'salmon':         '🐟',
    'tuna':           '🐟',
    'fish':           '🐟',
    'shrimp':         '🦐',
    'prawn':          '🦐',
    'prawns':         '🦐',

    // ── Nuts & Seeds ────────────────────────────────────────────────────
    'peanut':         '🥜',
    'peanuts':        '🥜',
    'almond':         '🌰',
    'almonds':        '🌰',
    'walnut':         '🌰',
    'walnuts':        '🌰',
    'cashew':         '🌰',
    'cashews':        '🌰',
    'nut':            '🌰',
    'nuts':           '🌰',
    'sunflower':      '🌻',
    'chia':           '🌱',
    'flax':           '🌱',
    'sesame':         '🌱',
    'seed':           '🌱',
    'seeds':          '🌱',

    // ── Sweeteners & Dessert ────────────────────────────────────────────
    'sugar':          '🍬',
    'jaggery':        '🍯',
    'honey':          '🍯',
    'syrup':          '🍯',
    'maple':          '🍁',
    'chocolate':      '🍫',
    'cocoa':          '🍫',
    'caramel':        '🍮',
    'vanilla':        '🌿',
    'jam':            '🍓',

    // ── Spices & Herbs ──────────────────────────────────────────────────
    'salt':           '🧂',
    'chilli':         '🌶️',
    'chili':          '🌶️',
    'pepper':         '🌶️',
    'cinnamon':       '🪵',
    'turmeric':       '🌿',
    'ginger':         '🫚',
    'cardamom':       '🌿',
    'cumin':          '🌿',
    'coriander':      '🌿',
    'mint':           '🌿',
    'basil':          '🌿',
    'oregano':        '🌿',
    'thyme':          '🌿',
    'rosemary':       '🌿',
    'parsley':        '🌿',

    // ── Liquids & Oils ──────────────────────────────────────────────────
    'water':          '💧',
    'oil':            '🫒',
    'vinegar':        '🧪',
    'juice':          '🥤',
    'broth':          '🍵',
    'stock':          '🍵',
    'sauce':          '🥫',

    // ── Drinks ──────────────────────────────────────────────────────────
    'tea':            '🍵',
    'matcha':         '🍵',
    'coffee':         '☕',
    'whey':           '💪',
    'ice':            '🧊',

    // ── Pantry / Other ───────────────────────────────────────────────────
    'yeast':          '🫙',
    'gelatin':        '🫙',
  };
}
