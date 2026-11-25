import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/category.dart';

// ---------------------------------------------------------------------------
// Repository
// ---------------------------------------------------------------------------

class CategoryRepository {
  CategoryRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('categories');

  // ── Read ──────────────────────────────────────────────────────────────────

  /// Real-time stream of all categories ordered by [order] then [name].
  Stream<List<CategoryModel>> watchCategories() {
    return _col.snapshots().map((snap) {
      final items = snap.docs
          .map((doc) => CategoryModel.fromFirestore(doc))
          .toList();
      items.sort((a, b) {
        final orderA = a.order;
        final orderB = b.order;
        if (orderA != orderB) {
          return orderA.compareTo(orderB);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return items;
    });
  }

  /// Returns the [CategoryModel] for [id], or null if it does not exist.
  Future<CategoryModel?> getCategory(String id) async {
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return CategoryModel.fromFirestore(doc);
  }

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Creates a new category. The document id is derived from [name] as a slug
  /// (lowercase letters, digits, hyphens). Throws if the slug already exists.
  Future<void> addCategory({
    required String name,
    required String emoji,
    required String group,
    required int order,
    String? imageUrl,
  }) async {
    final id = _slugify(name);
    if (id.isEmpty) throw Exception('Name must contain at least one letter.');

    final existing = await _col.doc(id).get();
    if (existing.exists) {
      throw Exception('A category with id "$id" already exists.');
    }

    await _col.doc(id).set(CategoryModel(
          id: id,
          name: name.trim(),
          emoji: emoji.trim(),
          imageUrl: imageUrl,
          group: group,
          order: order,
          createdAt: DateTime.now(),
        ).toMap());
  }

  /// Updates mutable fields of an existing category. The id never changes.
  Future<void> updateCategory({
    required String id,
    String? name,
    String? emoji,
    String? imageUrl,
    String? group,
    int? order,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name.trim();
    if (emoji != null) updates['emoji'] = emoji.trim();
    if (imageUrl != null) updates['imageUrl'] = imageUrl;
    if (group != null) updates['group'] = group;
    if (order != null) updates['order'] = order;
    if (updates.isEmpty) return;
    await _col.doc(id).update(updates);
  }

  /// Deletes a category only when no recipe references it.
  /// Throws a user-friendly error when recipes still use it.
  Future<void> deleteCategory(String id) async {
    final countSnap = await _firestore
        .collection('recipes')
        .where('category', isEqualTo: id)
        .count()
        .get();
    final count = countSnap.count ?? 0;
    if (count > 0) {
      throw Exception(
          '$count ${count == 1 ? 'recipe' : 'recipes'} still '
          'use${count == 1 ? 's' : ''} this category.');
    }
    await _col.doc(id).delete();
  }

  // ── Seed ──────────────────────────────────────────────────────────────────

  /// Writes (set/merge) the default categories matching the existing enum ids.
  /// Safe to call multiple times — existing documents are updated, not replaced.
  Future<void> seedDefaultCategories() async {
    final defaults = [
      // ── Drinks ──────────────────────────────────────────────────────────
      _seed(id: 'smoothie',   name: 'Smoothies',   emoji: '🥤', group: 'drinks', order: 1),
      _seed(id: 'juice',      name: 'Juices',      emoji: '🍊', group: 'drinks', order: 2),
      _seed(id: 'milkshake',  name: 'Milkshakes',  emoji: '🥛', group: 'drinks', order: 3),
      _seed(id: 'lemonade',   name: 'Lemonades',   emoji: '🍋', group: 'drinks', order: 4),
      // ── Food ────────────────────────────────────────────────────────────
      _seed(id: 'cake',       name: 'Cakes',       emoji: '🎂', group: 'food',   order: 5),
      _seed(id: 'dessert',    name: 'Desserts',    emoji: '🍨', group: 'food',   order: 6),
      _seed(id: 'snack',      name: 'Snacks',      emoji: '🍿', group: 'food',   order: 7),
      _seed(id: 'breakfast',  name: 'Breakfast',   emoji: '🥞', group: 'food',   order: 8),
      _seed(id: 'quickMeal',  name: 'Quick Meals', emoji: '🍳', group: 'food',   order: 9),
      _seed(id: 'healthy',    name: 'Healthy',     emoji: '🥗', group: 'food',   order: 10),
    ];

    final batch = _firestore.batch();
    for (final cat in defaults) {
      batch.set(_col.doc(cat.id), cat.toMap(), SetOptions(merge: true));
    }
    await batch.commit();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static CategoryModel _seed({
    required String id,
    required String name,
    required String emoji,
    required String group,
    required int order,
  }) =>
      CategoryModel(
        id: id,
        name: name,
        emoji: emoji,
        group: group,
        order: order,
        createdAt: DateTime(2024, 1, 1),
      );

  /// Converts a human name to a slug: lowercase letters, digits, hyphens only.
  static String _slugify(String input) => input
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(FirebaseFirestore.instance),
);

/// Real-time stream of all categories.
final categoriesProvider = StreamProvider<List<CategoryModel>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategories();
});

/// Looks up a single category by id.
/// Falls back to [CategoryModel.fallback] so old recipes never break.
final categoryByIdProvider =
    Provider.family<CategoryModel, String>((ref, id) {
  final async = ref.watch(categoriesProvider);
  return async.maybeWhen(
    data: (cats) {
      try {
        return cats.firstWhere((c) => c.id == id);
      } catch (_) {
        return CategoryModel.fallback(id);
      }
    },
    orElse: () => CategoryModel.fallback(id),
  );
});

