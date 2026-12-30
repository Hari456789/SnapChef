// WHAT THIS FILE IS FOR
// Shared tools for the tests: a fake chef that needs no internet, a sample
// recipe, and a function that starts the app with both.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'; // Size and UniqueKey
import 'package:snapchef/ai/chef_ai.dart';
import 'package:snapchef/data/local_store.dart';
import 'package:snapchef/main.dart';
import 'package:snapchef/models/cook_setup.dart';
import 'package:snapchef/models/recipe.dart';
import 'package:snapchef/state/providers.dart';

/// A recipe with one missing ingredient and one step that has a timer.
Recipe sampleRecipe({String id = '1', String title = 'Egg Fried Rice'}) =>
    Recipe(
      id: id,
      title: title,
      minutes: 15,
      servings: 2,
      ingredients: const [
        RecipeIngredient(name: 'rice', quantity: '2 cups'),
        RecipeIngredient(name: 'soy sauce', quantity: '1 tbsp', have: false),
      ],
      steps: const [
        RecipeStep(text: 'Boil the rice.', minutes: 10),
        RecipeStep(text: 'Fry everything.'),
      ],
    );

/// Answers with whatever the test puts in [onCook].
class FakeChef implements ChefService {
  FakeChef({Future<Recipe> Function()? onCook})
    : onCook = onCook ?? (() async => sampleRecipe());

  Future<Recipe> Function() onCook;
  int calls = 0; // how often a recipe was requested
  CookSetup? lastSetup; // what the app asked for
  List<String> lastAvoid = const []; // the titles it asked to skip

  @override
  Future<Recipe> createRecipe(
    CookSetup setup, {
    List<String> avoidTitles = const [],
  }) {
    calls++;
    lastSetup = setup;
    lastAvoid = avoidTitles;
    return onCook();
  }

  @override
  Future<List<String>> detectIngredients(Uint8List photo) async => ['Carrot'];
}

/// Starts the app on a phone-sized screen.
Future<void> startApp(
  WidgetTester tester, {
  FakeChef? chef,
  LocalStore? store,
  String? startupError,
  Size size = const Size(400, 850),
}) async {
  tester.view.devicePixelRatio = 1; // makes `size` mean logical pixels
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset); // back to normal for the next test
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(), // a new key gives a true restart, with no old state
      overrides: [
        localStoreProvider.overrideWithValue(store ?? MemoryStore()),
        chefProvider.overrideWithValue(chef ?? FakeChef()),
      ],
      child: SnapChefApp(startupError: startupError),
    ),
  );
}
