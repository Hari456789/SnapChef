// WHAT THIS FILE IS FOR
// Tests the logic that has no screen: reading JSON, the AI prompt and storage.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapchef/ai/chef_ai.dart';
import 'package:snapchef/data/local_store.dart';
import 'package:snapchef/models/cook_setup.dart';
import 'package:snapchef/models/recipe.dart';
import 'package:snapchef/models/shopping_item.dart';
import 'package:snapchef/state/providers.dart';

import 'helpers.dart';

void main() {
  test('a recipe is unchanged after saving and loading', () {
    final json = jsonEncode(sampleRecipe().toJson());
    final copy = Recipe.fromJson(jsonDecode(json) as Map<String, dynamic>);
    expect(jsonEncode(copy.toJson()), json);
    expect(copy.missing.single.name, 'soy sauce');
    expect(copy.toPlainText(), contains('1. Boil the rice.'));
  });

  test('an incomplete recipe is rejected', () {
    expect(
      () => Recipe.fromJson({'title': 'X', 'steps': []}, id: '1'),
      throwsFormatException,
    );
  });

  test('the prompt contains every restriction', () {
    final prompt = buildRecipePrompt(
      const CookSetup(
        ingredients: ['rice', 'egg'],
        diet: 'Vegetarian',
        avoid: 'peanuts',
      ),
      avoidTitles: ['Biryani'],
    );
    for (final text in ['rice, egg', 'Vegetarian', 'peanuts', 'Biryani']) {
      expect(prompt, contains(text));
    }
  });

  test('image types are recognised from the file content', () {
    Uint8List file(String start) => Uint8List.fromList(start.codeUnits);
    expect(imageMimeType(file('\u0089PNG....')), 'image/png');
    expect(imageMimeType(file('RIFF....WEBP')), 'image/webp');
    expect(imageMimeType(file('....ftypheic')), 'image/heic');
    expect(imageMimeType(Uint8List(0)), 'image/jpeg');
  });

  test('errors become friendly messages', () {
    expect(chefErrorMessage(TimeoutException('')), contains('timed out'));
    expect(chefErrorMessage(Exception('Quota hit')), contains('limit'));
    expect(
      chefErrorMessage(Exception('Firebase App Check token is invalid.')),
      contains('App Check'),
    );
    expect(
      chefErrorMessage(Exception('[firebase_app_check/unknown] code: 403')),
      contains('App Check'),
    );
    expect(chefErrorMessage(Exception('???')), contains('try again'));
  });

  test('damaged storage does not crash the app', () async {
    final store = MemoryStore();
    await store.write('favourites', '{broken');
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    expect(container.read(favouritesProvider), isEmpty);
  });

  test('shopping skips duplicates; recent keeps only 30', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final shopping = container.read(shoppingProvider.notifier);
    expect(
      shopping.add(const [
        ShoppingItem(name: 'Milk'),
        ShoppingItem(name: ' milk '),
        ShoppingItem(name: ''),
      ]),
      1,
    );

    final recent = container.read(recentProvider.notifier);
    for (var i = 0; i < 35; i++) {
      recent.insert(sampleRecipe(id: '$i'));
    }
    expect(container.read(recentProvider).length, 30);
    expect(container.read(recentProvider).first.id, '34'); // newest first
  });
}
