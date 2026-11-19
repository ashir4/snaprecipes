import 'package:cloud_firestore/cloud_firestore.dart';
import 'dummy_recipes.dart';

/// Seeds every dummy recipe into the Firestore "recipes" collection.
/// Uses doc(recipe.id).set(...) so it is safe to run multiple times without duplicates.
Future<void> seedRecipes() async {
  final collection = FirebaseFirestore.instance.collection('recipes');

  for (final recipe in dummyRecipes) {
    await collection.doc(recipe.id).set(
      {
        ...recipe.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}

class SeedService {
  const SeedService._();

  static Future<void> seed() => seedRecipes();
}

