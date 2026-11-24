/// Maps common ingredient/food names to their best-matching emoji.
/// Matching is case-insensitive and checks if the name *contains* the keyword.
/// Returns '🥄' (spoon) if no match is found.
abstract final class FoodEmoji {
  FoodEmoji._();

  /// Returns the best emoji for [ingredientName].
  static String forIngredient(String ingredientName) {
    final lower = ingredientName.toLowerCase();
    for (final entry in _map.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return '🥄';
  }

  /// Returns the best emoji for an equipment item.
  static String forEquipment(String item) {
    final lower = item.toLowerCase();
    for (final entry in _equipmentMap.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return '🔧';
  }

  static const Map<String, String> _map = {
    // ── Fruits ──────────────────────────────────────────────────────────
    'banana':       '🍌',
    'strawberr':    '🍓',
    'raspberry':    '🍓',
    'blueberr':     '🫐',
    'mango':        '🥭',
    'papaya':       '🥭',
    'apple':        '🍎',
    'pomegranate':  '🍎',
    'pear':         '🍐',
    'lemon':        '🍋',
    'lime':         '🍋',
    'orange':       '🍊',
    'grape':        '🍇',
    'fig':          '🍇',
    'watermelon':   '🍉',
    'melon':        '🍈',
    'pineapple':    '🍍',
    'peach':        '🍑',
    'apricot':      '🍑',
    'plum':         '🍑',
    'cherry':       '🍒',
    'kiwi':         '🥝',
    'coconut':      '🥥',
    'avocado':      '🥑',
    'date':         '🌴',
    // ── Vegetables ──────────────────────────────────────────────────────
    'tomato':       '🍅',
    'carrot':       '🥕',
    'broccoli':     '🥦',
    'cauliflower':  '🥦',
    'spinach':      '🥬',
    'lettuce':      '🥗',
    'celery':       '🥬',
    'cucumber':     '🥒',
    'zucchini':     '🥒',
    'corn':         '🌽',
    'onion':        '🧅',
    'garlic':       '🧄',
    'potato':       '🥔',
    'sweet potato': '🍠',
    'eggplant':     '🍆',
    'mushroom':     '🍄',
    'pumpkin':      '🎃',
    'pea':          '🫛',
    'chickpea':     '🫘',
    'lentil':       '🫘',
    'bean':         '🫘',
    // ── Dairy & Eggs ────────────────────────────────────────────────────
    'milk':         '🥛',
    'cream':        '🥛',
    'yogurt':       '🥛',
    'tofu':         '🧆',
    'butter':       '🧈',
    'ghee':         '🧈',
    'cheese':       '🧀',
    'egg':          '🥚',
    // ── Grains & Bread ──────────────────────────────────────────────────
    'flour':        '🌾',
    'wheat':        '🌾',
    'oat':          '🌾',
    'cereal':       '🌾',
    'granola':      '🌾',
    'quinoa':       '🌾',
    'rice':         '🍚',
    'bread':        '🍞',
    'pasta':        '🍝',
    'macaroni':     '🍝',
    'spaghetti':    '🍝',
    'noodle':       '🍜',
    // ── Protein ─────────────────────────────────────────────────────────
    'chicken':      '🍗',
    'turkey':       '🦃',
    'beef':         '🥩',
    'lamb':         '🥩',
    'mutton':       '🥩',
    'pork':         '🥩',
    'salmon':       '🐟',
    'tuna':         '🐟',
    'fish':         '🐟',
    'shrimp':       '🦐',
    'prawn':        '🦐',
    // ── Nuts & Seeds ────────────────────────────────────────────────────
    'peanut':       '🥜',
    'almond':       '🌰',
    'walnut':       '🌰',
    'cashew':       '🌰',
    'nut':          '🌰',
    'sunflower':    '🌻',
    'chia':         '🌱',
    'flax':         '🌱',
    'sesame':       '🌱',
    'seed':         '🌱',
    // ── Sweeteners & Dessert ────────────────────────────────────────────
    'sugar':        '🍬',
    'jaggery':      '🍯',
    'honey':        '🍯',
    'syrup':        '🍯',
    'maple':        '🍁',
    'chocolate':    '🍫',
    'cocoa':        '🍫',
    'caramel':      '🍮',
    'vanilla':      '🌿',
    'jam':          '🍓',
    // ── Spices & Herbs ──────────────────────────────────────────────────
    'salt':         '🧂',
    'chilli':       '🌶️',
    'chili':        '🌶️',
    'pepper':       '🌶️',
    'cinnamon':     '🪵',
    'turmeric':     '🌿',
    'ginger':       '🫚',
    'cardamom':     '🌿',
    'cumin':        '🌿',
    'coriander':    '🌿',
    'mint':         '🌿',
    'basil':        '🌿',
    'oregano':      '🌿',
    'thyme':        '🌿',
    'rosemary':     '🌿',
    'parsley':      '🌿',
    'bay leaf':     '🍃',
    // ── Liquids & Oils ──────────────────────────────────────────────────
    'water':        '💧',
    'olive oil':    '🫒',
    'oil':          '🫒',
    'vinegar':      '🧪',
    'coconut water':'🥥',
    'juice':        '🥤',
    'broth':        '🍵',
    'stock':        '🍵',
    'soy sauce':    '🫙',
    'sauce':        '🥫',
    // ── Drinks ──────────────────────────────────────────────────────────
    'tea':          '🍵',
    'matcha':       '🍵',
    'coffee':       '☕',
    'protein powder':'💪',
    'whey':         '💪',
    'ice':          '🧊',
    // ── Pantry / Other ───────────────────────────────────────────────────
    'baking powder':'🫙',
    'baking soda':  '🫙',
    'yeast':        '🫙',
    'gelatin':      '🫙',
    'corn starch':  '🌽',
  };

  static const Map<String, String> _equipmentMap = {
    'blender':        '🥤',
    'juicer':         '🍊',
    'food processor': '⚙️',
    'mixer':          '🔀',
    'oven':           '🔥',
    'air fryer':      '💨',
    'pressure cooker':'🫕',
    'steamer':        '♨️',
    'microwave':      '📡',
    'toaster':        '🍞',
    'pan':            '🍳',
    'pot':            '🫕',
    'bowl':           '🥣',
    'knife':          '🔪',
    'peeler':         '🔪',
    'grater':         '🧀',
    'whisk':          '🌀',
    'spatula':        '🥄',
    'spoon':          '🥄',
    'tongs':          '🦀',
    'strainer':       '🫙',
    'colander':       '🫙',
    'jar':            '🫙',
    'cutting board':  '🪵',
    'baking sheet':   '🫓',
    'tray':           '🫓',
    'muffin tin':     '🧁',
    'cake tin':       '🎂',
    'glass':          '🥛',
    'cup':            '🥤',
    'scale':          '⚖️',
    'thermometer':    '🌡️',
  };
}
