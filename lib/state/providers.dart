// WHAT THIS FILE IS FOR
// Holds the data shared by several screens, using the Riverpod package.
// How it works:
//   - A "Notifier" owns one piece of data in its `state` field.
//   - Giving `state` a new value redraws every widget that watches it.
//   - Widgets read data with ref.watch(someProvider) and change it with
//     ref.read(someProvider.notifier).someMethod().

import 'dart:async'; // unawaited
import 'dart:convert'; // jsonEncode and jsonDecode

import 'package:flutter/foundation.dart'; // debugPrint
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../ai/chef_ai.dart';
import '../data/local_store.dart';
import '../models/cook_setup.dart';
import '../models/recipe.dart';
import '../models/shopping_item.dart';

/// Where data is saved. main.dart replaces this with the real HiveStore.
final localStoreProvider = Provider<LocalStore>((ref) => MemoryStore());

/// The AI chef. Tests replace this with a fake one that needs no internet.
final chefProvider = Provider<ChefService>((ref) => GeminiChef());

/// Loads and decodes a saved value; returns [fallback] if there is none.
T _load<T>(
  LocalStore store,
  String key,
  T fallback,
  T Function(dynamic json) decode,
) {
  final text = store.read(key);
  if (text == null) return fallback; // first launch: nothing saved yet
  try {
    return decode(jsonDecode(text)); // text -> maps and lists -> our objects
  } catch (e) {
    // Damaged data must never stop the app from opening.
    debugPrint('Ignoring unreadable "$key": $e');
    return fallback;
  }
}

/// Decodes a saved list one entry at a time, so that a single damaged entry is
/// skipped instead of making the whole list disappear.
List<T> _decodeEach<T>(
  dynamic json,
  T Function(Map<String, dynamic>) fromJson,
) {
  final result = <T>[];
  for (final entry in json as List) {
    try {
      result.add(fromJson(Map<String, dynamic>.from(entry as Map)));
    } catch (e) {
      debugPrint('Skipping a damaged entry: $e');
    }
  }
  return result;
}

/// Encodes and saves a value. `unawaited` = continue without waiting for disk.
void _save(LocalStore store, String key, Object value) {
  unawaited(store.write(key, jsonEncode(value)));
}

// ---------------------------------------------------------------------------
// Cook tab choices
// ---------------------------------------------------------------------------

final cookSetupProvider = NotifierProvider<CookSetupNotifier, CookSetup>(
  CookSetupNotifier.new, // tells Riverpod how to create the notifier
);

class CookSetupNotifier extends Notifier<CookSetup> {
  // build() runs once, the first time someone needs this data.
  @override
  CookSetup build() => _load(
    ref.read(localStoreProvider),
    'setup',
    const CookSetup(),
    (json) => CookSetup.fromJson(Map<String, dynamic>.from(json)),
  );

  /// Replaces all choices at once and saves them.
  void update(CookSetup setup) {
    state = setup; // redraws the screen
    _save(ref.read(localStoreProvider), 'setup', setup.toJson());
  }

  /// Adds ingredients, skipping blanks and duplicates. Returns how many were
  /// really added, so the screen can tell the user.
  int addIngredients(Iterable<String> names) {
    final list = [...state.ingredients]; // a copy that we may change
    // A Set answers "is it already there?" quickly; lower case ignores capitals.
    final seen = list.map((e) => e.toLowerCase()).toSet();
    for (final raw in names) {
      final name = raw.trim();
      // Set.add returns false when the value was already in the set.
      if (name.isNotEmpty && seen.add(name.toLowerCase())) list.add(name);
    }
    final added = list.length - state.ingredients.length;
    if (added > 0) update(state.copyWith(ingredients: list));
    return added;
  }

  void removeIngredient(String name) {
    update(
      state.copyWith(
        // Keep every ingredient except the one being removed.
        ingredients: state.ingredients.where((e) => e != name).toList(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Recipe lists: favourites and recent
// ---------------------------------------------------------------------------

/// Recipes the user marked with a heart.
final favouritesProvider = NotifierProvider<RecipeListNotifier, List<Recipe>>(
  () => RecipeListNotifier('favourites'),
);

/// The last 30 recipes the chef made, saved automatically.
final recentProvider = NotifierProvider<RecipeListNotifier, List<Recipe>>(
  () => RecipeListNotifier('recent', limit: 30),
);

/// One class serves both lists; only the storage key and the limit differ.
class RecipeListNotifier extends Notifier<List<Recipe>> {
  RecipeListNotifier(this.storageKey, {this.limit});

  final String storageKey; // the name this list is saved under
  final int? limit; // maximum length; null means unlimited

  @override
  List<Recipe> build() => _load(
    ref.read(localStoreProvider),
    storageKey,
    const <Recipe>[],
    (json) => _decodeEach(json, Recipe.fromJson),
  );

  void _set(List<Recipe> recipes) {
    state = recipes;
    _save(
      ref.read(localStoreProvider),
      storageKey,
      recipes.map((e) => e.toJson()).toList(),
    );
  }

  /// Puts a recipe at [index]; the default 0 is the top (newest first).
  void insert(Recipe recipe, [int index = 0]) {
    // Remove an older copy first so the same recipe never appears twice.
    final list = state.where((e) => e.id != recipe.id).toList();
    // clamp keeps the position valid if the list became shorter meanwhile.
    list.insert(index.clamp(0, list.length), recipe);
    // take() drops the oldest recipes that go over the limit.
    _set(limit == null ? list : list.take(limit!).toList());
  }

  void remove(String id) => _set(state.where((e) => e.id != id).toList());

  /// Heart button: remove the recipe if it is present, otherwise add it.
  void toggle(Recipe recipe) {
    final exists = state.any((e) => e.id == recipe.id);
    exists ? remove(recipe.id) : insert(recipe);
  }
}

// ---------------------------------------------------------------------------
// Shopping list
// ---------------------------------------------------------------------------

final shoppingProvider = NotifierProvider<ShoppingNotifier, List<ShoppingItem>>(
  ShoppingNotifier.new,
);

class ShoppingNotifier extends Notifier<List<ShoppingItem>> {
  @override
  List<ShoppingItem> build() => _load(
    ref.read(localStoreProvider),
    'shopping',
    const <ShoppingItem>[],
    (json) => _decodeEach(json, ShoppingItem.fromJson),
  );

  /// Replaces the whole list. Also used by the "Undo" buttons.
  void set(List<ShoppingItem> items) {
    state = items;
    _save(
      ref.read(localStoreProvider),
      'shopping',
      items.map((e) => e.toJson()).toList(),
    );
  }

  /// Adds items that are not on the list yet and returns how many were added.
  int add(Iterable<ShoppingItem> items) {
    // Something already bought may be needed again, so only unticked items
    // count as "already on the list".
    final list = [...state];
    var added = 0;
    for (final item in items) {
      if (item.key.isEmpty) continue; // ignore blank names
      if (list.any((e) => e.key == item.key && !e.done)) continue;
      list.removeWhere((e) => e.key == item.key); // drop the old ticked copy
      list.add(item);
      added++;
    }
    if (added > 0) set(list);
    return added;
  }

  void toggle(ShoppingItem item) => set([
    // Rebuild the list, changing only the tapped item.
    for (final e in state) e.key == item.key ? e.toggled() : e,
  ]);

  void remove(ShoppingItem item) =>
      set(state.where((e) => e.key != item.key).toList());

  void clearDone() => set(state.where((e) => !e.done).toList());
}

// ---------------------------------------------------------------------------
// Light or dark appearance
// ---------------------------------------------------------------------------

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => _load(
    ref.read(localStoreProvider),
    'theme',
    ThemeMode.system, // follow the phone's setting until the user chooses
    (json) => ThemeMode.values.byName(json as String),
  );

  void set(ThemeMode mode) {
    state = mode;
    _save(ref.read(localStoreProvider), 'theme', mode.name);
  }
}
