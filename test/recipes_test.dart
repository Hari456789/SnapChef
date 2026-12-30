// WHAT THIS FILE IS FOR
// Tests saving recipes, the shopping list, and the cooking mode timer.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:snapchef/data/local_store.dart';
import 'package:snapchef/screens/cooking_mode_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('favourites and shopping survive a restart; Undo works', (
    tester,
  ) async {
    final store = MemoryStore();
    await startApp(tester, store: store);
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save to favourites'));
    await tester.tap(find.text('Add 1 missing to shopping list'));
    await tester.pumpAndSettle();

    await startApp(tester, store: store); // "close and open" the app
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'rice'), findsOneWidget);

    await tester.tap(find.text('Shopping'));
    await tester.pumpAndSettle();
    expect(find.text('soy sauce'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear ticked'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing to buy'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('soy sauce'), findsOneWidget);

    await tester.tap(find.text('Recipes'));
    await tester.pumpAndSettle();
    expect(find.text('Egg Fried Rice'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Egg Fried Rice'));
    await tester.pumpAndSettle();
    expect(find.text('No favourites yet'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Egg Fried Rice'), findsOneWidget);

    await tester.tap(find.text('Recent')); // history is filled automatically
    await tester.pumpAndSettle();
    expect(find.text('Egg Fried Rice'), findsOneWidget);
  });

  testWidgets('cooking mode: timer runs across steps and Finish closes', (
    tester,
  ) async {
    var now = DateTime(2026); // a clock that the test moves by hand
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: CookingModeScreen(recipe: sampleRecipe(), now: () => now),
        ),
      ),
    );

    await tester.tap(find.text('Start 10 min timer'));
    await tester.pump();
    expect(find.text('10:00'), findsOneWidget);

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('09:00'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Fry everything.'), findsOneWidget);
    expect(find.text('Finish'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget); // still visible

    // Leaving with a running timer must ask first.
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Stop the timer?'), findsOneWidget);
    await tester.tap(find.text('Keep cooking'));
    await tester.pumpAndSettle();
    expect(find.text('09:00'), findsOneWidget);

    now = now.add(const Duration(minutes: 9));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Time is up for step 1!'), findsOneWidget);
    expect(find.byTooltip('Stop timer'), findsNothing);
  });
}
