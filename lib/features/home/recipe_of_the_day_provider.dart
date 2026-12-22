import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/recipes_provider.dart';
import '../../models/recipe.dart';

/// Daily rollover hour in UTC: 14:00 UTC == 7:00 PM Pakistan Standard Time (UTC+5).
/// The exact same moment for all users worldwide; never uses the device's local timezone.
const int kRecipeOfTheDayResetHourUtc = 14;

/// Minimum number of past days simulated before the target date if the target
/// is near or before [kRecipeOfTheDayEpochUtc].
const int kRecipeOfTheDayHistoryDays = 30;

/// Fixed UTC anchor date for deterministic day-by-day simulation.
///
/// Starting from a fixed epoch (instead of a sliding `today - 30` start) guarantees
/// that calling the selector on consecutive days follows the exact same history
/// trajectory, so yesterday's actual displayed recipe is always skipped today
/// with no phase-shift repeats.
final DateTime kRecipeOfTheDayEpochUtc = DateTime.utc(2026, 1, 1);

/// Number of previous days whose shown recipes are skipped during auto-pick
/// when there are more than [kRecipeOfTheDaySkipDays] eligible recipes.
const int kRecipeOfTheDaySkipDays = 7;

/// Formats [date] as `yyyy-MM-dd` using its UTC calendar fields.
String _formatUtcDateKey(DateTime date) {
  final u = date.toUtc();
  final y = u.year.toString().padLeft(4, '0');
  final m = u.month.toString().padLeft(2, '0');
  final d = u.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Returns the Recipe of the Day key (`yyyy-MM-dd`) for [now].
///
/// Computed as the UTC date of `(now.toUtc() - 14 hours)`, so the key changes
/// at exactly `14:00:00Z` every day regardless of device timezone.
String recipeDayKeyFor(DateTime now) {
  final shifted = now.toUtc().subtract(
        const Duration(hours: kRecipeOfTheDayResetHourUtc),
      );
  return _formatUtcDateKey(shifted);
}

/// Returns the next `14:00:00Z` strictly after [now].
///
/// Always in the future:
/// - `13:59:59Z` -> same day `14:00:00Z` (1 second left)
/// - `14:00:00Z` -> next day `14:00:00Z` (24 hours left)
DateTime nextRecipeChangeUtc(DateTime now) {
  final utc = now.toUtc();
  final todayReset = DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    kRecipeOfTheDayResetHourUtc,
  );
  if (utc.isBefore(todayReset)) {
    return todayReset;
  }
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day + 1,
    kRecipeOfTheDayResetHourUtc,
  );
}

/// Returns the remaining duration until the next `14:00:00Z` change time.
Duration timeUntilNextRecipeChange(DateTime now) {
  return nextRecipeChangeUtc(now).difference(now.toUtc());
}

/// Formats [duration] as `HH:mm:ss`, clamping negative durations to `00:00:00`.
String formatRecipeCountdown(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final hours = safe.inHours.toString().padLeft(2, '0');
  final mins = (safe.inMinutes % 60).toString().padLeft(2, '0');
  final secs = (safe.inSeconds % 60).toString().padLeft(2, '0');
  return '$hours:$mins:$secs';
}

/// Stable 32-bit FNV-1a hash (does not depend on `String.hashCode`).
/// Uses 16-bit split multiplication so results are identical on Dart VM and Web/JS.
int fnv1aHash(String input) {
  int hash = 0x811c9dc5;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    final lo = hash & 0xFFFF;
    final hi = (hash >>> 16) & 0xFFFF;
    hash = (lo * 0x0193) + (((hi * 0x0193 + lo * 0x0100) & 0xFFFF) << 16);
    hash &= 0xFFFFFFFF;
  }
  return hash;
}

bool _hasRecipeImage(Recipe r) {
  final url = r.displayImage?.trim();
  return url != null && url.isNotEmpty;
}

/// Picks the most recently updated recipe among [matches] for the same `featuredDate`.
Recipe _pickMostRecentlyUpdated(List<Recipe> matches) {
  final sorted = [...matches]..sort((a, b) {
      final timeA = a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final timeB = b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final cmp = timeB.compareTo(timeA);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });
  return sorted.first;
}

/// Selects the Recipe of the Day for [now].
///
/// Pure function suitable for unit testing with any timestamp.
Recipe? pickRecipeOfTheDay(List<Recipe> allRecipes, {required DateTime now}) {
  return pickRecipeOfTheDayForDayKey(
    allRecipes,
    dayKey: recipeDayKeyFor(now),
  );
}

/// Selects the Recipe of the Day for an explicit UTC [dayKey] (`yyyy-MM-dd`).
///
/// Rules:
/// 1. If one or more recipes have `featuredDate == dayKey`, return the most
///    recently updated one. Past `featuredDate` values are ignored for today.
/// 2. Otherwise pick automatically from recipes that have an image:
///    - Deterministic FNV-1a score of `dayKey + recipe.id`; highest wins.
///    - Runs day-by-day from the fixed anchor ([kRecipeOfTheDayEpochUtc], or at
///      least [kRecipeOfTheDayHistoryDays] days ago) through [dayKey], skipping
///      recipes shown in the previous 7 days (including admin choices), or only
///      the previous day when there are 7 or fewer eligible recipes.
///    - If there is only 1 eligible recipe, show it.
Recipe? pickRecipeOfTheDayForDayKey(
  List<Recipe> allRecipes, {
  required String dayKey,
}) {
  if (allRecipes.isEmpty) return null;

  // Map featuredDate -> winning recipe for that day (most recently updated if several).
  final groupedFeatured = <String, List<Recipe>>{};
  for (final r in allRecipes) {
    final fd = r.featuredDate?.trim();
    if (fd != null && fd.isNotEmpty) {
      groupedFeatured.putIfAbsent(fd, () => []).add(r);
    }
  }
  final featuredByDay = <String, Recipe>{
    for (final entry in groupedFeatured.entries)
      entry.key: _pickMostRecentlyUpdated(entry.value),
  };

  // Explicit admin choice for today always wins immediately.
  final todayFeatured = featuredByDay[dayKey];
  if (todayFeatured != null) {
    return todayFeatured;
  }

  // Automatic pool: only recipes that have an image, sorted for stable tie-breaks.
  final eligible = allRecipes.where(_hasRecipeImage).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  if (eligible.isEmpty) return null;
  if (eligible.length == 1) return eligible.first;

  final skipWindow =
      eligible.length <= kRecipeOfTheDaySkipDays ? 1 : kRecipeOfTheDaySkipDays;

  final parsedTarget = DateTime.tryParse('${dayKey}T00:00:00Z');
  if (parsedTarget == null) return eligible.first;

  final thirtyDaysAgo = DateTime.utc(
    parsedTarget.year,
    parsedTarget.month,
    parsedTarget.day - kRecipeOfTheDayHistoryDays,
  );
  final startDate =
      thirtyDaysAgo.isBefore(kRecipeOfTheDayEpochUtc)
          ? thirtyDaysAgo
          : kRecipeOfTheDayEpochUtc;
  final totalDays = parsedTarget.difference(startDate).inDays;

  final history = <String>[];
  Recipe? winner;

  for (int offset = 0; offset <= totalDays; offset++) {
    final d = DateTime.utc(
      startDate.year,
      startDate.month,
      startDate.day + offset,
    );
    final dKey = _formatUtcDateKey(d);

    final adminPick = featuredByDay[dKey];
    if (adminPick != null) {
      winner = adminPick;
      history.add(adminPick.id);
      continue;
    }

    final startIdx = history.length > skipWindow ? history.length - skipWindow : 0;
    final recentIds = history.sublist(startIdx).toSet();
    var candidates = eligible.where((r) => !recentIds.contains(r.id)).toList();
    if (candidates.isEmpty) {
      candidates = eligible;
    }

    Recipe best = candidates.first;
    int bestScore = fnv1aHash('$dKey${best.id}');
    for (int i = 1; i < candidates.length; i++) {
      final candidate = candidates[i];
      final score = fnv1aHash('$dKey${candidate.id}');
      if (score > bestScore) {
        bestScore = score;
        best = candidate;
      }
    }

    winner = best;
    history.add(best.id);
  }

  return winner;
}

/// Holds the active Recipe of the Day `dayKey` (`yyyy-MM-dd`) and schedules a
/// single one-shot timer to roll over automatically at `14:00:00Z`.
class RecipeDayKeyNotifier extends StateNotifier<String> {
  Timer? _rolloverTimer;

  RecipeDayKeyNotifier() : super(recipeDayKeyFor(DateTime.now())) {
    _scheduleNextRollover();
  }

  void _scheduleNextRollover() {
    _rolloverTimer?.cancel();
    final wait = timeUntilNextRecipeChange(DateTime.now());
    // Add a tiny cushion so DateTime.now().toUtc() is past 14:00:00Z when firing.
    _rolloverTimer = Timer(wait + const Duration(milliseconds: 50), refresh);
  }

  /// Recomputes the current `dayKey` from `DateTime.now().toUtc()` and reschedules
  /// the rollover timer. Safe to call on app resume or countdown rollover.
  void refresh() {
    final currentKey = recipeDayKeyFor(DateTime.now());
    if (state != currentKey) {
      state = currentKey;
    }
    _scheduleNextRollover();
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    super.dispose();
  }
}

/// Active Recipe of the Day `dayKey` (changes automatically at 14:00 UTC / 7:00 PM PKT).
final recipeDayKeyProvider =
    StateNotifierProvider<RecipeDayKeyNotifier, String>((ref) {
  return RecipeDayKeyNotifier();
});

/// Single source of truth for the current Recipe of the Day.
/// Works offline from cached Firestore recipes and updates automatically at 14:00 UTC.
final recipeOfTheDayProvider = Provider<Recipe?>((ref) {
  final dayKey = ref.watch(recipeDayKeyProvider);
  final recipes = ref.watch(recipesProvider).valueOrNull;
  if (recipes == null || recipes.isEmpty) return null;
  return pickRecipeOfTheDayForDayKey(recipes, dayKey: dayKey);
});
