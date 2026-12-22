import 'package:flutter/foundation.dart';

enum GroceryAisle {
  produce('produce', 'Produce', '🥬'),
  dairyEggs('dairyEggs', 'Dairy & Eggs', '🥛'),
  meatFish('meatFish', 'Meat & Fish', '🍗'),
  grainsStaples('grainsStaples', 'Grains & Staples', '🌾'),
  spicesPantry('spicesPantry', 'Spices & Pantry', '🧂'),
  bakerySnacks('bakerySnacks', 'Bakery & Snacks', '🍞'),
  frozen('frozen', 'Frozen', '🧊'),
  drinks('drinks', 'Drinks', '🥤'),
  household('household', 'Household', '🧴'),
  other('other', 'Other', '🛒');

  final String key;
  final String label;
  final String emoji;
  const GroceryAisle(this.key, this.label, this.emoji);

  static GroceryAisle fromString(String? key) {
    return GroceryAisle.values.firstWhere(
      (a) => a.key == key,
      orElse: () => GroceryAisle.other,
    );
  }
}

class GrocerySource {
  final String recipeId;
  final String recipeName;

  const GrocerySource({
    required this.recipeId,
    required this.recipeName,
  });

  Map<String, dynamic> toMap() => {
        'recipeId': recipeId,
        'recipeName': recipeName,
      };

  factory GrocerySource.fromMap(Map<String, dynamic> map) => GrocerySource(
        recipeId: map['recipeId'] as String? ?? '',
        recipeName: map['recipeName'] as String? ?? '',
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GrocerySource && other.recipeId == recipeId && other.recipeName == recipeName;

  @override
  int get hashCode => Object.hash(recipeId, recipeName);
}

class GroceryItem {
  final String id;
  final String name;
  final String emoji;
  final GroceryAisle aisle;
  final double? quantity;
  final String? unit;
  final bool checked;
  final List<GrocerySource> sources;
  final double? price;
  final DateTime addedAt;

  const GroceryItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.aisle,
    this.quantity,
    this.unit,
    this.checked = false,
    this.sources = const [],
    this.price,
    required this.addedAt,
  });

  GroceryItem copyWith({
    String? id,
    String? name,
    String? emoji,
    GroceryAisle? aisle,
    double? quantity,
    String? unit,
    bool? checked,
    List<GrocerySource>? sources,
    double? price,
    DateTime? addedAt,
  }) =>
      GroceryItem(
        id: id ?? this.id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        aisle: aisle ?? this.aisle,
        quantity: quantity ?? this.quantity,
        unit: unit ?? this.unit,
        checked: checked ?? this.checked,
        sources: sources ?? this.sources,
        price: price ?? this.price,
        addedAt: addedAt ?? this.addedAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'aisle': aisle.key,
        'quantity': quantity,
        'unit': unit,
        'checked': checked,
        'sources': sources.map((s) => s.toMap()).toList(),
        'price': price,
        'addedAt': addedAt.toIso8601String(),
      };

  factory GroceryItem.fromMap(Map<String, dynamic> map) => GroceryItem(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        emoji: map['emoji'] as String? ?? '🛒',
        aisle: GroceryAisle.fromString(map['aisle'] as String?),
        quantity: (map['quantity'] as num?)?.toDouble(),
        unit: map['unit'] as String?,
        checked: map['checked'] as bool? ?? false,
        sources: (map['sources'] as List? ?? [])
            .map((s) => GrocerySource.fromMap(Map<String, dynamic>.from(s as Map)))
            .toList(),
        price: (map['price'] as num?)?.toDouble(),
        addedAt: DateTime.tryParse(map['addedAt'] as String? ?? '') ?? DateTime.now(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is GroceryItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
