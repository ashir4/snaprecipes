import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/recipe.dart';

/// Firestore-backed repository for all recipe read/write operations.
class RecipeRepository {
  RecipeRepository(this._firestore) {
    // Enable offline persistence with unlimited cache size for Android/iOS.
    _firestore.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  }

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('recipes');

  // -------------------------------------------------------------------------
  // Read — real-time stream ordered newest-first
  // -------------------------------------------------------------------------

  /// Streams all recipes ordered by [createdAt] descending.
  /// Emits an empty list when the collection is empty.
  Stream<List<Recipe>> watchRecipes() {
    return _collection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              try {
                return Recipe.fromFirestore(doc.data(), doc.id);
              } catch (_) {
                return null;
              }
            }).whereType<Recipe>().toList());
  }

  // -------------------------------------------------------------------------
  // Write — admin form
  // -------------------------------------------------------------------------

  /// Writes [recipe] to Firestore with an auto-generated document ID.
  /// Adds a server-side [createdAt] timestamp.
  Future<void> addRecipe(Recipe recipe) async {
    final data = recipe.toMap();
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _collection.add(data);
  }

  /// Updates an existing recipe in Firestore.
  /// Preserves the original [createdAt] timestamp.
  Future<void> updateRecipe(Recipe recipe) async {
    final data = recipe.toMap();
    data.remove('createdAt');
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _collection.doc(recipe.id).update(data);
  }

  /// Checks if any recipe has [featuredDate] equal to [dateStr].
  /// Excludes [excludeRecipeId] if editing an existing recipe.
  Future<Recipe?> getRecipeByFeaturedDate(String dateStr, {String? excludeRecipeId}) async {
    final snap = await _collection.where('featuredDate', isEqualTo: dateStr.trim()).get();
    for (final doc in snap.docs) {
      if (excludeRecipeId != null && doc.id == excludeRecipeId) continue;
      return Recipe.fromFirestore(doc.data(), doc.id);
    }
    return null;
  }

  /// Removes the [featuredDate] field from a recipe.
  Future<void> clearFeaturedDate(String recipeId) async {
    await _collection.doc(recipeId).update({'featuredDate': FieldValue.delete()});
  }

  /// Sets a recipe's [featuredDate] to [dateStr].
  Future<void> setFeaturedDate(String recipeId, String dateStr) async {
    await _collection.doc(recipeId).update({
      'featuredDate': dateStr.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes a recipe by its ID.
  Future<void> deleteRecipe(String id) async {
    await _collection.doc(id).delete();
  }
}

/// Provides the [RecipeRepository] singleton.
final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepository(FirebaseFirestore.instance),
);
