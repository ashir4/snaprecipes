import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/widgets/app_snackbar.dart';
import '../features/recipe_detail/widgets/save_to_cookbook_bottom_sheet.dart';
import '../models/cookbook.dart';
import '../models/recipe.dart';
import 'local_storage_service.dart';
import 'recipe_repository.dart';

/// SharedPreferences instance provider (overridden at app root in main.dart).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in ProviderScope');
});

/// Local storage service provider.
final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LocalStorageService(prefs);
});

// ---------------------------------------------------------------------------
// Firestore recipe stream
// ---------------------------------------------------------------------------

/// Real-time stream of all recipes from Firestore, ordered newest-first.
/// Replace of the old dummy-list provider.
final recipesProvider = StreamProvider<List<Recipe>>((ref) {
  final repo = ref.watch(recipeRepositoryProvider);
  return repo.watchRecipes();
});

/// Single recipe lookup by Firestore document ID.
/// Returns null while loading or if the recipe does not exist.
final recipeByIdProvider = Provider.family<Recipe?, String>((ref, id) {
  final async = ref.watch(recipesProvider);
  return async.maybeWhen(
    data: (recipes) {
      try {
        return recipes.firstWhere((r) => r.id == id);
      } catch (_) {
        return null;
      }
    },
    orElse: () => null,
  );
});

// ---------------------------------------------------------------------------
// Derived synchronous providers (all safe — they consume the async value)
// ---------------------------------------------------------------------------

/// Recipes with Easy difficulty, sorted by shortest prep time first, then newest.
final quickAndEasyRecipesProvider = Provider<List<Recipe>>((ref) {
  final async = ref.watch(recipesProvider);
  return async.maybeWhen(
    data: (recipes) {
      final easyRecipes =
          recipes.where((r) => r.difficulty == RecipeDifficulty.easy).toList();

      easyRecipes.sort((a, b) {
        final prepCompare = a.prepTimeMinutes.compareTo(b.prepTimeMinutes);
        if (prepCompare != 0) return prepCompare;

        final dateA = a.createdAt;
        final dateB = b.createdAt;
        if (dateA != null && dateB != null) {
          return dateB.compareTo(dateA); // Newest first
        }
        return 0;
      });

      return easyRecipes;
    },
    orElse: () => [],
  );
});

/// Recipes filtered by category (or all if category is null or empty).
final recipesByCategoryProvider =
    Provider.family<List<Recipe>, String?>((ref, categoryId) {
  final async = ref.watch(recipesProvider);
  return async.maybeWhen(
    data: (recipes) => (categoryId == null || categoryId.isEmpty)
        ? recipes
        : recipes.where((r) => r.category == categoryId).toList(),
    orElse: () => [],
  );
});

// ---------------------------------------------------------------------------
// Favorites, Cookbooks, Notes — unchanged, still local-storage backed
// ---------------------------------------------------------------------------

class FavoritesNotifier extends StateNotifier<Set<String>> {
  final LocalStorageService _storage;
  final Ref _ref;

  FavoritesNotifier(this._storage, this._ref)
      : super(_storage.loadFavoriteIds());

  void toggleFavorite(String recipeId) {
    if (state.contains(recipeId)) {
      removeFavorite(recipeId);
    } else {
      addFavorite(recipeId);
    }
  }

  void addFavorite(String recipeId) {
    if (!state.contains(recipeId)) {
      final updated = {...state, recipeId};
      state = updated;
      _storage.saveFavoriteIds(updated);
      _ref
          .read(cookbooksProvider.notifier)
          .addRecipeToCookbook('favorites', recipeId, fromFavoritesSync: true);
    }
  }

  void removeFavorite(String recipeId) {
    if (state.contains(recipeId)) {
      final updated = state.where((id) => id != recipeId).toSet();
      state = updated;
      _storage.saveFavoriteIds(updated);
      _ref
          .read(cookbooksProvider.notifier)
          .removeRecipeFromCookbook('favorites', recipeId,
              fromFavoritesSync: true);
    }
  }
}

final favoriteRecipeIdsProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return FavoritesNotifier(storage, ref);
});

class CookbooksNotifier extends StateNotifier<List<Cookbook>> {
  final LocalStorageService _storage;
  final Ref _ref;

  CookbooksNotifier(this._storage, this._ref) : super([]) {
    _load();
  }

  void _load() {
    final favIds = _storage.loadFavoriteIds();
    state = _storage.loadCookbooks(favIds);
  }

  bool createCookbook(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final exists =
        state.any((c) => c.name.toLowerCase() == trimmed.toLowerCase());
    if (exists) return false;

    final newCookbook = Cookbook(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: trimmed,
      recipeIds: [],
      createdAt: DateTime.now(),
    );

    final updated = [...state, newCookbook];
    state = updated;
    _storage.saveCookbooks(updated);
    return true;
  }

  bool renameCookbook(String id, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return false;
    final index = state.indexWhere((c) => c.id == id);
    if (index == -1) return false;
    if (state[index].isDefault) return false;

    final exists = state.any(
        (c) => c.id != id && c.name.toLowerCase() == trimmed.toLowerCase());
    if (exists) return false;

    final updated = [...state];
    updated[index] = updated[index].copyWith(name: trimmed);
    state = updated;
    _storage.saveCookbooks(updated);
    return true;
  }

  bool deleteCookbook(String id) {
    final index = state.indexWhere((c) => c.id == id);
    if (index == -1) return false;
    if (state[index].isDefault) return false;

    final updated = state.where((c) => c.id != id).toList();
    state = updated;
    _storage.saveCookbooks(updated);
    return true;
  }

  void addRecipeToCookbook(String cookbookId, String recipeId,
      {bool fromFavoritesSync = false}) {
    final index = state.indexWhere((c) => c.id == cookbookId);
    if (index == -1) return;

    final cookbook = state[index];
    if (cookbook.recipeIds.contains(recipeId)) return;

    final updatedCookbook = cookbook.copyWith(
      recipeIds: [...cookbook.recipeIds, recipeId],
    );

    final updated = [...state];
    updated[index] = updatedCookbook;
    state = updated;
    _storage.saveCookbooks(updated);

    if (cookbook.isDefault && !fromFavoritesSync) {
      _ref.read(favoriteRecipeIdsProvider.notifier).addFavorite(recipeId);
    }
  }

  void removeRecipeFromCookbook(String cookbookId, String recipeId,
      {bool fromFavoritesSync = false}) {
    final index = state.indexWhere((c) => c.id == cookbookId);
    if (index == -1) return;

    final cookbook = state[index];
    if (!cookbook.recipeIds.contains(recipeId)) return;

    final updatedCookbook = cookbook.copyWith(
      recipeIds: cookbook.recipeIds.where((id) => id != recipeId).toList(),
    );

    final updated = [...state];
    updated[index] = updatedCookbook;
    state = updated;
    _storage.saveCookbooks(updated);

    if (cookbook.isDefault && !fromFavoritesSync) {
      _ref
          .read(favoriteRecipeIdsProvider.notifier)
          .removeFavorite(recipeId);
    }
  }
}

final cookbooksProvider =
    StateNotifierProvider<CookbooksNotifier, List<Cookbook>>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return CookbooksNotifier(storage, ref);
});

class NotesNotifier extends StateNotifier<Map<String, String>> {
  final LocalStorageService _storage;

  NotesNotifier(this._storage) : super(_storage.loadNotes());

  Future<void> setNote(String recipeId, String noteText) async {
    final updated = Map<String, String>.from(state);
    final trimmed = noteText.trim();
    if (trimmed.isEmpty) {
      updated.remove(recipeId);
    } else {
      updated[recipeId] = trimmed;
    }
    state = updated;
    await _storage.saveNotes(updated);
  }

  Future<void> removeNote(String recipeId) async {
    if (state.containsKey(recipeId)) {
      final updated = Map<String, String>.from(state)..remove(recipeId);
      state = updated;
      await _storage.saveNotes(updated);
    }
  }

  /// Restores [noteText] for [recipeId] at its exact previous map [index]
  /// so Undo returns the note card to the same position in My Notes.
  Future<void> restoreNoteAt(String recipeId, String noteText, int index) async {
    final trimmed = noteText.trim();
    if (trimmed.isEmpty) return;

    final entries = state.entries
        .where((e) => e.key != recipeId)
        .toList();
    final insertAt = index.clamp(0, entries.length);
    entries.insert(insertAt, MapEntry(recipeId, trimmed));

    final restored = Map<String, String>.fromEntries(entries);
    state = restored;
    await _storage.saveNotes(restored);
  }
}

final recipeNotesProvider =
    StateNotifierProvider<NotesNotifier, Map<String, String>>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return NotesNotifier(storage);
});

// ---------------------------------------------------------------------------
// Saved-recipe helpers — resolve IDs against live Firestore stream.
// IDs that no longer exist in Firestore are silently skipped.
// ---------------------------------------------------------------------------

final allSavedRecipeIdsProvider = Provider<Set<String>>((ref) {
  final favIds = ref.watch(favoriteRecipeIdsProvider);
  final cookbooks = ref.watch(cookbooksProvider);
  final allIds = <String>{...favIds};
  for (final c in cookbooks) {
    allIds.addAll(c.recipeIds);
  }
  return allIds;
});

/// Single source of truth for whether a recipe is saved in ANY cookbook (Favorites or custom).
final isRecipeSavedProvider = Provider.family<bool, String>((ref, recipeId) {
  final savedIds = ref.watch(allSavedRecipeIdsProvider);
  return savedIds.contains(recipeId);
});

/// Saved recipes that still exist in Firestore (missing ones are skipped).
final allSavedRecipesProvider = Provider<List<Recipe>>((ref) {
  final savedIds = ref.watch(allSavedRecipeIdsProvider);
  final async = ref.watch(recipesProvider);
  return async.maybeWhen(
    data: (recipes) =>
        recipes.where((r) => savedIds.contains(r.id)).toList(),
    orElse: () => [],
  );
});

final favoriteRecipesProvider = Provider<List<Recipe>>((ref) {
  final favoriteIds = ref.watch(favoriteRecipeIdsProvider);
  final async = ref.watch(recipesProvider);
  return async.maybeWhen(
    data: (recipes) =>
        recipes.where((r) => favoriteIds.contains(r.id)).toList(),
    orElse: () => [],
  );
});

/// Handles unified tap behavior for any heart button in the app.
/// - Outlined heart -> Adds to Favorites, plays haptic, shows "Saved to Favorites" with "Change" action.
/// - Filled heart (ONLY in Favorites) -> Removes from Favorites, shows "Removed from Favorites" with "Undo" action.
/// - Filled heart (in custom cookbook) -> Opens "Save to cookbook" sheet with current cookbooks checked.
void handleHeartTap(BuildContext context, WidgetRef ref, String recipeId) {
  HapticFeedback.selectionClick();

  final isSaved = ref.read(isRecipeSavedProvider(recipeId));
  final cookbooks = ref.read(cookbooksProvider);
  final customCookbooksWithRecipe =
      cookbooks.where((c) => !c.isDefault && c.recipeIds.contains(recipeId)).toList();

  if (!isSaved) {
    ref.read(favoriteRecipeIdsProvider.notifier).addFavorite(recipeId);
    showAppSnackBar(
      context,
      'Saved to Favorites',
      type: AppSnackBarType.info,
      actionLabel: 'Change',
      onAction: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => SaveToCookbookBottomSheet(recipeId: recipeId),
        );
      },
    );
  } else if (customCookbooksWithRecipe.isEmpty) {
    ref.read(favoriteRecipeIdsProvider.notifier).removeFavorite(recipeId);
    showAppSnackBar(
      context,
      'Removed from Favorites',
      type: AppSnackBarType.info,
      actionLabel: 'Undo',
      onAction: () {
        ref.read(favoriteRecipeIdsProvider.notifier).addFavorite(recipeId);
      },
    );
  } else {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SaveToCookbookBottomSheet(recipeId: recipeId),
    );
  }
}

// ---------------------------------------------------------------------------
// Seen Recipes & NEW Badge logic
// ---------------------------------------------------------------------------

class SeenRecipesNotifier extends StateNotifier<Set<String>> {
  final LocalStorageService _storage;
  Map<String, int> _seenMap = {};

  SeenRecipesNotifier(this._storage) : super({}) {
    _load();
  }

  void _load() {
    _seenMap = _storage.loadSeenRecipeMap();
    state = _seenMap.keys.toSet();
  }

  void markSeen(String recipeId) {
    if (recipeId.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _seenMap[recipeId] = nowMs;
    state = {..._seenMap.keys};
    _storage.saveSeenRecipeMap(_seenMap);
  }
}

final seenRecipeIdsProvider =
    StateNotifierProvider<SeenRecipesNotifier, Set<String>>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return SeenRecipesNotifier(storage);
});

/// Single source of truth for whether a recipe is "NEW".
/// Rules:
/// 1. [recipe.createdAt] is within the last 7 days.
/// 2. User has not opened this recipe on this device.
final isNewRecipeProvider = Provider.family<bool, Recipe>((ref, recipe) {
  final createdAt = recipe.createdAt;
  if (createdAt == null) return false;

  final now = DateTime.now();
  final difference = now.difference(createdAt);
  if (difference.isNegative || difference.inDays.abs() > 7) return false;

  final seenIds = ref.watch(seenRecipeIdsProvider);
  return !seenIds.contains(recipe.id);
});
