import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/recipe.dart';

/// Firestore-backed repository for all recipe read/write operations.
class RecipeRepository {
  RecipeRepository(this._firestore) {
    // Enable offline persistence (disk cache for Android/iOS).
    // Safe to call multiple times; Firestore ignores duplicates.
    _firestore.settings = const Settings(persistenceEnabled: true);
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
    await _collection.add({
      ...recipe.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

/// Provides the [RecipeRepository] singleton.
final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepository(FirebaseFirestore.instance),
);
