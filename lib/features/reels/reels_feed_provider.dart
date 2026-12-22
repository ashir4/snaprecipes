import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';

/// Dedicated SharedPreferences key for Reels watched history.
/// Intentionally separate from the NEW badge "seen" recipe IDs key.
const String kWatchedReelsPrefsKey = 'snap_recipe_watched_reel_ids';

/// Incremented whenever the user taps the Reels tab icon while already on Reels,
/// signaling [ReelsScreen] to create a fresh shuffle and jump back to the first reel.
final reelsRefreshTriggerProvider = StateProvider<int>((ref) => 0);

// ---------------------------------------------------------------------------
// Watched reel IDs (persisted locally, separate from NEW badge seen IDs)
// ---------------------------------------------------------------------------

class WatchedReelsNotifier extends StateNotifier<Set<String>> {
  final SharedPreferences _prefs;

  WatchedReelsNotifier(this._prefs) : super(_load(_prefs));

  static Set<String> _load(SharedPreferences prefs) {
    final list = prefs.getStringList(kWatchedReelsPrefsKey);
    return list == null ? <String>{} : list.toSet();
  }

  /// Marks [recipeId] as watched on this device and persists to SharedPreferences.
  /// Does not reshuffle or alter the active Reels feed order.
  Future<void> markWatched(String recipeId) async {
    if (recipeId.isEmpty || state.contains(recipeId)) return;
    final updated = {...state, recipeId};
    state = updated;
    await _prefs.setStringList(kWatchedReelsPrefsKey, updated.toList());
  }
}

final watchedReelIdsProvider =
    StateNotifierProvider<WatchedReelsNotifier, Set<String>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return WatchedReelsNotifier(prefs);
});

// ---------------------------------------------------------------------------
// Stable, randomized, endless Reels feed order (list of recipe IDs)
// ---------------------------------------------------------------------------

class ReelsFeedNotifier extends StateNotifier<List<String>> {
  final Random _random;
  bool _initialized = false;

  ReelsFeedNotifier({Random? random})
      : _random = random ?? Random(),
        super(const []);

  bool get isInitialized => _initialized;

  /// Filters [allRecipes] to only those with a non-empty Bunny Stream video ID.
  static List<Recipe> filterBunnyReels(List<Recipe> allRecipes) {
    return allRecipes
        .where((r) => r.bunnyVideoId != null && r.bunnyVideoId!.trim().isNotEmpty)
        .toList();
  }

  /// Builds one shuffled list with unwatched reels first, then watched reels.
  List<String> _buildInitialOrder(
    List<Recipe> bunnyReels,
    Set<String> watchedIds,
  ) {
    final unwatched = <String>[];
    final watched = <String>[];

    for (final r in bunnyReels) {
      if (watchedIds.contains(r.id)) {
        watched.add(r.id);
      } else {
        unwatched.add(r.id);
      }
    }

    unwatched.shuffle(_random);
    watched.shuffle(_random);
    return [...unwatched, ...watched];
  }

  /// Shuffles ONCE per app session when the Reels tab is first opened.
  /// Calling this again after initialization is a no-op so the order stays stable.
  void initializeIfNeeded(List<Recipe> allRecipes, Set<String> watchedIds) {
    if (_initialized) return;
    final bunnyReels = filterBunnyReels(allRecipes);
    if (bunnyReels.isEmpty) return;
    _initialized = true;
    state = _buildInitialOrder(bunnyReels, watchedIds);
  }

  /// Creates a brand-new shuffled order (unwatched first, then watched).
  /// Used when the user re-taps the Reels tab icon while already on Reels.
  void refreshShuffle(List<Recipe> allRecipes, Set<String> watchedIds) {
    final bunnyReels = filterBunnyReels(allRecipes);
    _initialized = bunnyReels.isNotEmpty;
    state = bunnyReels.isEmpty
        ? const []
        : _buildInitialOrder(bunnyReels, watchedIds);
  }

  /// Syncs the feed with live Firestore recipe additions/deletions while keeping
  /// the current order intact:
  /// - Newly added Bunny recipes are appended to the end.
  /// - Deleted recipes (or ones whose bunnyVideoId was removed) are removed.
  ///
  /// Returns the adjusted `currentIndex` so the currently playing reel stays
  /// on screen without jumping to an unrelated reel.
  int syncWithRecipes(List<Recipe> allRecipes, {required int currentIndex}) {
    final bunnyReels = filterBunnyReels(allRecipes);
    if (!_initialized) return 0;

    final validIds = bunnyReels.map((r) => r.id).toSet();
    final existingInState = state.toSet();

    final updated = <String>[];
    int newCurrentIndex = currentIndex;

    for (int i = 0; i < state.length; i++) {
      final id = state[i];
      if (validIds.contains(id)) {
        updated.add(id);
      } else if (i < currentIndex) {
        // Shift index down when a recipe strictly before the current one is removed.
        newCurrentIndex--;
      }
    }

    // Append any newly added Bunny recipes to the end (preserving existing order).
    for (final r in bunnyReels) {
      if (!existingInState.contains(r.id)) {
        updated.add(r.id);
      }
    }

    if (updated.isEmpty) {
      newCurrentIndex = 0;
    } else if (newCurrentIndex >= updated.length) {
      newCurrentIndex = updated.length - 1;
    } else if (newCurrentIndex < 0) {
      newCurrentIndex = 0;
    }

    // Avoid unnecessary rebuilds when nothing changed.
    final changed = updated.length != state.length ||
        Iterable.generate(updated.length).any((i) => updated[i] != state[i]);
    if (changed) {
      state = updated;
    }

    return newCurrentIndex;
  }

  /// Appends a new shuffled round of ALL current Bunny reels to the end of the feed.
  /// Guarantees the first reel of the new round is not the same as the last reel
  /// of the previous round (unless there is only 1 reel).
  void appendNewRound(List<Recipe> allRecipes) {
    final bunnyReels = filterBunnyReels(allRecipes);
    if (bunnyReels.isEmpty) return;

    final round = bunnyReels.map((r) => r.id).toList()..shuffle(_random);

    if (round.length > 1 && state.isNotEmpty && round.first == state.last) {
      // Swap the first item with a random later position so it never repeats back-to-back.
      final swapIdx = 1 + _random.nextInt(round.length - 1);
      final tmp = round[0];
      round[0] = round[swapIdx];
      round[swapIdx] = tmp;
    }

    state = [...state, ...round];
  }
}

final reelsFeedProvider =
    StateNotifierProvider<ReelsFeedNotifier, List<String>>((ref) {
  return ReelsFeedNotifier();
});

