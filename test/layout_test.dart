// WHAT THIS FILE IS FOR
// Checks situations that are easy to miss by hand: rotating the phone, very
// large text, the keyboard in landscape, and partly damaged saved data.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:snapchef/data/local_store.dart';
import 'package:snapchef/models/cook_setup.dart';
import 'package:snapchef/models/recipe.dart';
import 'package:snapchef/state/providers.dart';

import 'helpers.dart';

/// Storage that already contains "rice". On very short screens the text box is
/// scrolled out of view, so these tests cannot type an ingredient first.
Future<LocalStore> storeWithRice() async {
  final store = MemoryStore();
  await store.write(
    'setup',
    jsonEncode(const CookSetup(ingredients: ['rice']).toJson()),
  );
  return store;
}

void main() {
  testWidgets('rotating keeps the typed text and the running request', (
    tester,
  ) async {
    final answer = Completer<Recipe>();
    await startApp(tester, chef: FakeChef(onCook: () => answer.future));
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'half-typed');

    tester.view.physicalSize = const Size(850, 400); // turn to landscape
    await tester.pump();
    expect(find.text('half-typed'), findsOneWidget);
    expect(find.text('The chef is thinking...'), findsOneWidget);

    answer.complete(sampleRecipe());
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('landscape with keyboard and an error does not overflow', (
    tester,
  ) async {
    final chef = FakeChef(onCook: () async => throw Exception('network'));
    await startApp(
      tester,
      chef: chef,
      store: await storeWithRice(),
      size: const Size(700, 330),
    );
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 180); // keyboard
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('every screen fits a small phone with double-size text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await startApp(
      tester,
      store: await storeWithRice(),
      size: const Size(320, 640),
    );
    expect(tester.takeException(), isNull, reason: 'cook');

    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'recipe');

    await tester.tap(find.byTooltip('Save to favourites'));
    await tester.tap(find.text('Start cooking'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'cooking mode');
    await tester.tap(find.byIcon(Icons.timer_outlined));
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'running timer');

    await tester.tap(find.byTooltip('Stop timer'));
    await tester.pump(); // draw once, so that leaving is allowed again
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'recipes');
    await tester.tap(find.byIcon(Icons.shopping_basket_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'shopping');
  });

  test('one damaged recipe does not remove the others', () async {
    final store = MemoryStore();
    await store.write(
      'favourites',
      jsonEncode([
        sampleRecipe().toJson(),
        {'title': 'broken'},
      ]),
    );
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    expect(container.read(favouritesProvider).length, 1);
  });
}
