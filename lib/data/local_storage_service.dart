import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/cookbook.dart';
import 'dummy_recipes.dart';

/// Service managing device persistence using SharedPreferences for
/// favorites, cookbooks, and recipe notes.
class LocalStorageService {
  final SharedPreferences _prefs;

  static const String _keyFavorites = 'snap_recipe_favorite_ids';
  static const String _keyCookbooks = 'snap_recipe_cookbooks';
  static const String _keyNotes = 'snap_recipe_notes';
  static const String _keyInitialized = 'snap_recipe_has_initialized_defaults';

  LocalStorageService(this._prefs);

  /// Load favorite recipe IDs. On first launch, seeds with default favorites from dummy data.
  Set<String> loadFavoriteIds() {
    final hasInit = _prefs.getBool(_keyInitialized) ?? false;
    if (!hasInit) {
      // First run: Seed from dummy recipes where isFavorite is true
      final defaultFavorites = dummyRecipes.where((r) => r.isFavorite).map((r) => r.id).toSet();
      saveFavoriteIds(defaultFavorites);
      return defaultFavorites;
    }

    final list = _prefs.getStringList(_keyFavorites);
    if (list == null) return {};
    return list.toSet();
  }

  Future<void> saveFavoriteIds(Set<String> ids) async {
    await _prefs.setStringList(_keyFavorites, ids.toList());
    await _prefs.setBool(_keyInitialized, true);
  }

  /// Load cookbooks. On first run, ensures the default "Favorites" cookbook is present.
  List<Cookbook> loadCookbooks(Set<String> currentFavoriteIds) {
    final raw = _prefs.getString(_keyCookbooks);
    List<Cookbook> list = [];

    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as List;
        list = decoded.map((e) => Cookbook.fromMap(e as Map<String, dynamic>)).toList();
      } catch (_) {
        list = [];
      }
    }

    // Ensure the default "Favorites" cookbook always exists
    final favoritesIndex = list.indexWhere((c) => c.isDefault);
    if (favoritesIndex == -1) {
      final defaultCookbook = Cookbook(
        id: 'favorites',
        name: 'Favorites',
        recipeIds: currentFavoriteIds.toList(),
        createdAt: DateTime(2026, 1, 1),
      );
      list.insert(0, defaultCookbook);
      saveCookbooks(list);
    } else {
      // Keep Favorites cookbook recipes in sync with favoriteIds
      final existingFav = list[favoritesIndex];
      if (existingFav.recipeIds.toSet() != currentFavoriteIds) {
        list[favoritesIndex] = existingFav.copyWith(recipeIds: currentFavoriteIds.toList());
        saveCookbooks(list);
      }
    }

    final hasInit = _prefs.getBool(_keyInitialized) ?? false;
    if (!hasInit) {
      _prefs.setBool(_keyInitialized, true);
    }

    return list;
  }

  Future<void> saveCookbooks(List<Cookbook> cookbooks) async {
    final encoded = jsonEncode(cookbooks.map((c) => c.toMap()).toList());
    await _prefs.setString(_keyCookbooks, encoded);
  }

  /// Load recipe notes map: { recipeId: noteText }.
  Map<String, String> loadNotes() {
    final raw = _prefs.getString(_keyNotes);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((key, value) => MapEntry(key, value.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> saveNotes(Map<String, String> notes) async {
    final encoded = jsonEncode(notes);
    await _prefs.setString(_keyNotes, encoded);
  }
}
