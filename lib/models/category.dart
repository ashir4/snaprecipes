import 'package:cloud_firestore/cloud_firestore.dart';

/// Dynamic category document stored in the Firestore "categories" collection.
/// The document id is a slug matching the legacy Category enum name
/// (e.g. "smoothie", "quickMeal") so old recipes never break.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.emoji,
    this.imageUrl,
    required this.group,
    required this.order,
    required this.createdAt,
  });

  /// Firestore document id — also the slug used as the recipe `category` field.
  final String id;

  /// Human-readable display name, e.g. "Smoothies".
  final String name;

  /// Representative emoji, e.g. "🥤".
  final String emoji;

  /// Optional hero image URL.
  final String? imageUrl;

  /// High-level group: "drinks" or "food".
  final String group;

  /// Sort order (ascending).
  final int order;

  final DateTime createdAt;

  // ── Serialization ──────────────────────────────────────────────────────────

  factory CategoryModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    return CategoryModel(
      id: doc.id,
      name: d['name'] as String? ?? doc.id,
      emoji: d['emoji'] as String? ?? '🍽️',
      imageUrl: d['imageUrl'] as String?,
      group: d['group'] as String? ?? 'food',
      order: (d['order'] as num?)?.toInt() ?? 99,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'emoji': emoji,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'group': group,
        'order': order,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  CategoryModel copyWith({
    String? name,
    String? emoji,
    String? imageUrl,
    String? group,
    int? order,
  }) =>
      CategoryModel(
        id: id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        imageUrl: imageUrl ?? this.imageUrl,
        group: group ?? this.group,
        order: order ?? this.order,
        createdAt: createdAt,
      );

  /// Fallback used when a recipe references an id that no longer exists.
  factory CategoryModel.fallback(String id) {
    // Prettify camelCase / slug ids for display.
    final pretty = id
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (m) => ' ${m.group(1)}',
        )
        .replaceAll('-', ' ')
        .trim();
    final display = pretty.isEmpty
        ? id
        : pretty[0].toUpperCase() + pretty.substring(1);
    return CategoryModel(
      id: id,
      name: display,
      emoji: '🍽️',
      imageUrl: null,
      group: 'food',
      order: 99,
      createdAt: DateTime(2024),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CategoryModel && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'CategoryModel(id: $id, name: $name)';
}

