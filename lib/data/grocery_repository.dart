import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/grocery_item.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import 'grocery_catalog.dart';
import 'recipes_provider.dart';

const _kGroceryListKey = 'snap_recipe_grocery_list_v1';

class GroceryState {
  final List<GroceryItem> items;
  final GroceryItem? lastRemovedItem;

  const GroceryState({
    required this.items,
    this.lastRemovedItem,
  });

  GroceryState copyWith({
    List<GroceryItem>? items,
    GroceryItem? lastRemovedItem,
    bool clearLastRemoved = false,
  }) =>
      GroceryState(
        items: items ?? this.items,
        lastRemovedItem: clearLastRemoved ? null : (lastRemovedItem ?? this.lastRemovedItem),
      );
}

class GroceryNotifier extends StateNotifier<GroceryState> {
  final SharedPreferences _prefs;

  GroceryNotifier(this._prefs) : super(const GroceryState(items: [])) {
    _load();
  }

  void _load() {
    try {
      final jsonStr = _prefs.getString(_kGroceryListKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final list = (jsonDecode(jsonStr) as List)
            .map((m) => GroceryItem.fromMap(Map<String, dynamic>.from(m as Map)))
            .toList();
        state = state.copyWith(items: list);
      }
    } catch (_) {}
  }

  Future<void> _save(List<GroceryItem> items) async {
    state = state.copyWith(items: items);
    try {
      final jsonStr = jsonEncode(items.map((i) => i.toMap()).toList());
      await _prefs.setString(_kGroceryListKey, jsonStr);
    } catch (_) {}
  }

  // ── Methods ───────────────────────────────────────────────────────────────

  Future<void> addCustom({
    required String name,
    double? quantity,
    String? unit,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final (aisle, emoji, defaultUnit) = aisleAndEmojiFor(trimmed);
    final effectiveUnit = (unit != null && unit.trim().isNotEmpty) ? unit.trim() : defaultUnit;
    final normName = _normalizeName(trimmed);

    final existingIndex = state.items.indexWhere(
      (i) => _normalizeName(i.name) == normName && (i.unit ?? '').toLowerCase() == effectiveUnit.toLowerCase(),
    );

    List<GroceryItem> updated;
    if (existingIndex >= 0) {
      final existing = state.items[existingIndex];
      final newQty = (existing.quantity ?? 0) + (quantity ?? 1.0);
      updated = [...state.items];
      updated[existingIndex] = existing.copyWith(
        quantity: newQty > 0 ? newQty : null,
      );
    } else {
      final newItem = GroceryItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: trimmed,
        emoji: emoji,
        aisle: aisle,
        quantity: quantity,
        unit: effectiveUnit,
        addedAt: DateTime.now(),
      );
      updated = [newItem, ...state.items];
    }

    await _save(updated);
  }

  Future<void> addFromRecipe({
    required Recipe recipe,
    required int servings,
    required List<Ingredient> selectedIngredients,
    required bool isUS,
  }) async {
    var items = [...state.items];

    for (final ing in selectedIngredients) {
      final scale = servings / (recipe.servings > 0 ? recipe.servings : 1);
      final qty = isUS ? (ing.usAmount * scale) : (ing.metricAmount * scale);
      final unit = isUS ? ing.usUnit : ing.metricUnit;

      final (aisle, emoji, defaultUnit) = aisleAndEmojiFor(ing.name);
      final effectiveUnit = unit.isNotEmpty ? unit : defaultUnit;
      final normName = _normalizeName(ing.name);

      final source = GrocerySource(recipeId: recipe.id, recipeName: recipe.name);

      final existingIndex = items.indexWhere(
        (i) => _normalizeName(i.name) == normName && (i.unit ?? '').toLowerCase() == effectiveUnit.toLowerCase(),
      );

      if (existingIndex >= 0) {
        final existing = items[existingIndex];
        final newQty = (existing.quantity ?? 0) + (qty > 0 ? qty : 1.0);
        final sources = [...existing.sources];
        if (!sources.contains(source)) {
          sources.add(source);
        }
        items[existingIndex] = existing.copyWith(
          quantity: newQty > 0 ? newQty : null,
          sources: sources,
        );
      } else {
        final newItem = GroceryItem(
          id: '${DateTime.now().microsecondsSinceEpoch}_${ing.name.hashCode}',
          name: ing.name,
          emoji: emoji,
          aisle: aisle,
          quantity: qty > 0 ? qty : null,
          unit: effectiveUnit,
          sources: [source],
          addedAt: DateTime.now(),
        );
        items = [newItem, ...items];
      }
    }

    await _save(items);
  }

  Future<void> toggleChecked(String id) async {
    final updated = state.items.map((i) {
      if (i.id == id) {
        return i.copyWith(checked: !i.checked);
      }
      return i;
    }).toList();
    await _save(updated);
  }

  Future<void> updateItem({
    required String id,
    String? name,
    double? quantity,
    String? unit,
    GroceryAisle? aisle,
    bool? checked,
  }) async {
    final updated = state.items.map((i) {
      if (i.id == id) {
        return i.copyWith(
          name: name ?? i.name,
          quantity: quantity,
          unit: unit ?? i.unit,
          aisle: aisle ?? i.aisle,
          checked: checked ?? i.checked,
        );
      }
      return i;
    }).toList();
    await _save(updated);
  }

  Future<void> removeItem(String id) async {
    final index = state.items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    final removed = state.items[index];
    final updated = [...state.items]..removeAt(index);
    state = state.copyWith(items: updated, lastRemovedItem: removed);
    await _save(updated);
  }

  Future<void> undoRemove() async {
    final last = state.lastRemovedItem;
    if (last == null) return;
    final updated = [last, ...state.items];
    state = state.copyWith(items: updated, clearLastRemoved: true);
    await _save(updated);
  }

  Future<void> clearChecked() async {
    final updated = state.items.where((i) => !i.checked).toList();
    await _save(updated);
  }

  Future<void> uncheckAll() async {
    final updated = state.items.map((i) => i.copyWith(checked: false)).toList();
    await _save(updated);
  }

  Future<void> clearAll() async {
    if (state.items.isEmpty) return;
    final snapshot = [...state.items];
    state = state.copyWith(items: [], lastRemovedItem: snapshot.first);
    await _save([]);
  }
}

String _normalizeName(String name) {
  var s = name.toLowerCase().trim();
  if (s.endsWith('es') && s.length > 4) {
    s = s.substring(0, s.length - 2);
  } else if (s.endsWith('s') && s.length > 3 && !s.endsWith('ss')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final groceryProvider = StateNotifierProvider<GroceryNotifier, GroceryState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return GroceryNotifier(prefs);
});

/// Items grouped by fixed aisle order, with unchecked items first in each aisle.
final groceryItemsGroupedByAisleProvider = Provider<Map<GroceryAisle, List<GroceryItem>>>((ref) {
  final items = ref.watch(groceryProvider).items;

  final fixedAisles = [
    GroceryAisle.produce,
    GroceryAisle.dairyEggs,
    GroceryAisle.meatFish,
    GroceryAisle.grainsStaples,
    GroceryAisle.spicesPantry,
    GroceryAisle.bakerySnacks,
    GroceryAisle.frozen,
    GroceryAisle.drinks,
    GroceryAisle.household,
    GroceryAisle.other,
  ];

  final map = <GroceryAisle, List<GroceryItem>>{};
  for (final aisle in fixedAisles) {
    final aisleItems = items.where((i) => i.aisle == aisle).toList();
    aisleItems.sort((a, b) {
      if (a.checked == b.checked) {
        return b.addedAt.compareTo(a.addedAt);
      }
      return a.checked ? 1 : -1;
    });
    if (aisleItems.isNotEmpty) {
      map[aisle] = aisleItems;
    }
  }
  return map;
});

/// Progress ratio: checked items count / total items count.
final groceryProgressProvider = Provider<double>((ref) {
  final items = ref.watch(groceryProvider).items;
  if (items.isEmpty) return 0.0;
  final checked = items.where((i) => i.checked).length;
  return checked / items.length;
});

/// Count of unchecked items (for badge).
final uncheckedCountProvider = Provider<int>((ref) {
  final items = ref.watch(groceryProvider).items;
  return items.where((i) => !i.checked).length;
});

/// Generates WhatsApp-friendly share text.
String buildShareText(List<GroceryItem> items, {bool includeChecked = false}) {
  final filtered = includeChecked ? items : items.where((i) => !i.checked).toList();
  if (filtered.isEmpty) {
    return '*🛒 Monthly Grocery List*\n\n(No items)\n\nMade with Snap Recipe';
  }

  final fixedAisles = [
    GroceryAisle.produce,
    GroceryAisle.dairyEggs,
    GroceryAisle.meatFish,
    GroceryAisle.grainsStaples,
    GroceryAisle.spicesPantry,
    GroceryAisle.bakerySnacks,
    GroceryAisle.frozen,
    GroceryAisle.drinks,
    GroceryAisle.household,
    GroceryAisle.other,
  ];

  final map = <GroceryAisle, List<GroceryItem>>{};
  for (final item in filtered) {
    map.putIfAbsent(item.aisle, () => []).add(item);
  }

  final buffer = StringBuffer();
  buffer.writeln('*🛒 Monthly Grocery List*');
  buffer.writeln();

  for (final aisle in fixedAisles) {
    final aisleItems = map[aisle];
    if (aisleItems == null || aisleItems.isEmpty) continue;

    buffer.writeln('*${aisle.emoji} ${aisle.label}*');
    for (final item in aisleItems) {
      final qtyStr = item.quantity != null && item.quantity! > 0
          ? ' - ${_formatQuantity(item.quantity!)}${item.unit != null && item.unit!.isNotEmpty ? ' ${item.unit}' : ''}'
          : '';
      buffer.writeln('• ${item.emoji} ${item.name}$qtyStr');
    }
    buffer.writeln();
  }

  buffer.writeln('Made with Snap Recipe');
  return buffer.toString().trim();
}

String _formatQuantity(double value) {
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
}
