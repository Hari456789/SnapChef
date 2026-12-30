// WHAT THIS FILE IS FOR
// Tests the Cook tab: adding ingredients, loading, errors, retry and cancel.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:snapchef/models/recipe.dart';

import 'helpers.dart';

void main() {
  testWidgets('asks for an ingredient when the list is empty', (tester) async {
    final chef = FakeChef();
    await startApp(tester, chef: chef);

    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.tap(find.text('Cook').first);
    await tester.pump();

    expect(find.text('Please add at least one ingredient.'), findsOneWidget);
    expect(chef.calls, 0);
  });

  testWidgets('adds typed ingredients once and removes them', (tester) async {
    await startApp(tester);

    await tester.enterText(find.byType(TextField).first, 'Fish, lime, FISH');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.widgetWithText(InputChip, 'Fish'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'lime'), findsOneWidget);
    expect(find.byType(InputChip), findsNWidgets(2)); // FISH is a duplicate

    await tester.tap(find.byTooltip('Remove Fish'));
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsOneWidget);
  });

  testWidgets('shows loading, sends one request, opens the recipe', (
    tester,
  ) async {
    final answer = Completer<Recipe>(); // lets the test decide when it answers
    final chef = FakeChef(onCook: () => answer.future);
    await startApp(tester, chef: chef);

    // Typed but not added: Cook must include it anyway.
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pump();
    expect(find.text('The chef is thinking...'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant_menu), findsNothing); // no double tap
    expect(chef.calls, 1);
    expect(chef.lastSetup!.ingredients, ['rice']);

    answer.complete(sampleRecipe());
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsOneWidget);
    expect(find.text('Egg Fried Rice'), findsOneWidget);

    // Cooking again asks for something different.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    expect(chef.lastAvoid, ['Egg Fried Rice']);
  });

  testWidgets('shows a friendly error and Retry works', (tester) async {
    final chef = FakeChef(onCook: () async => throw Exception('network down'));
    await startApp(tester, chef: chef);
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    expect(
      find.text('No internet connection. Please reconnect and try again.'),
      findsOneWidget,
    );

    chef.onCook = () async => sampleRecipe(); // the internet is back
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('a cancelled request is ignored', (tester) async {
    final answer = Completer<Recipe>();
    await startApp(tester, chef: FakeChef(onCook: () => answer.future));
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    answer.complete(sampleRecipe()); // arrives too late
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsNothing);
    expect(find.byIcon(Icons.restaurant_menu), findsOneWidget);
  });

  testWidgets('a recipe does not interrupt another tab', (tester) async {
    final answer = Completer<Recipe>();
    await startApp(tester, chef: FakeChef(onCook: () => answer.future));
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pump();
    await tester.tap(find.text('Shopping'));
    await tester.pump();

    answer.complete(sampleRecipe());
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsNothing);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.text('Start cooking'), findsOneWidget);
  });

  testWidgets('explains when Firebase could not start', (tester) async {
    final chef = FakeChef();
    await startApp(tester, chef: chef, startupError: 'Firebase is down');
    await tester.enterText(find.byType(TextField).first, 'rice');
    await tester.tap(find.byIcon(Icons.restaurant_menu));
    await tester.pumpAndSettle();
    expect(find.text('Firebase is down'), findsOneWidget);
    expect(chef.calls, 0);
  });

  testWidgets('preferences reach the chef; wide and small screens fit', (
    tester,
  ) async {
    final chef = FakeChef();
    // Overflowing widgets make a test fail, so this also checks the layout.
    for (final size in const [Size(1200, 800), Size(320, 640)]) {
      await startApp(tester, chef: chef, size: size);
      await tester.enterText(find.byType(TextField).first, 'rice');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      final scroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Preferences'),
        150,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preferences'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Vegan'),
        100,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vegan'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.restaurant_menu));
      await tester.pumpAndSettle();
      expect(chef.lastSetup!.diet, 'Vegan');
    }
  });
}
