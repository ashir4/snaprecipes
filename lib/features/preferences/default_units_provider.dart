import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/recipes_provider.dart';

const _kDefaultUnitsKey = 'snap_recipe_default_units_is_us';

// ---------------------------------------------------------------------------
// DefaultUnitsNotifier
// ---------------------------------------------------------------------------

class DefaultUnitsNotifier extends StateNotifier<bool> {
  final SharedPreferences _prefs;

  DefaultUnitsNotifier(this._prefs)
      : super(_prefs.getBool(_kDefaultUnitsKey) ?? false);

  /// true = US, false = Metric
  bool get isUS => state;

  Future<void> setIsUS(bool value) async {
    state = value;
    await _prefs.setBool(_kDefaultUnitsKey, value);
  }

  Future<void> toggle() => setIsUS(!state);
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final defaultUnitsProvider =
    StateNotifierProvider<DefaultUnitsNotifier, bool>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return DefaultUnitsNotifier(prefs);
});

