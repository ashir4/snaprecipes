import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/cookbook.dart';

/// Service managing device persistence using SharedPreferences for
/// favorites, cookbooks, recipe notes, and seen recipe IDs.
class LocalStorageService {
  final SharedPreferences _prefs;

  static const String _keyFavorites = 'snap_recipe_favorite_ids';
  static const String _keyCookbooks = 'snap_recipe_cookbooks';
  static const String _keyNotes = 'snap_recipe_notes';
  static const String _keySeenRecipes = 'snap_recipe_seen_recipe_ids';
  static const String _keyInitialized = 'snap_recipe_has_initialized_defaults_v2';

  LocalStorageService(this._prefs);

  /// Load favorite recipe IDs.
  Set<String> loadFavoriteIds() {
    final hasInit = _prefs.getBool(_keyInitialized) ?? false;
    if (!hasInit) {
      const defaultFavorites = <String>{};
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

  /// Load seen recipe map { recipeId: timestampMs } with 30-day cleanup.
  Map<String, int> loadSeenRecipeMap() {
    final raw = _prefs.getString(_keySeenRecipes);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      const thirtyDaysMs = 30 * 24 * 60 * 60 * 1000;

      final cleanedMap = <String, int>{};
      decoded.forEach((key, val) {
        final ts = (val as num?)?.toInt() ?? 0;
        if (nowMs - ts <= thirtyDaysMs) {
          cleanedMap[key] = ts;
        }
      });
      return cleanedMap;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveSeenRecipeMap(Map<String, int> seenMap) async {
    final encoded = jsonEncode(seenMap);
    await _prefs.setString(_keySeenRecipes, encoded);
  }
}
