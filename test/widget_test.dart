// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snapchef/main.dart';

void main() {
  testWidgets('SnapChef home screen renders and validates empty input', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SnapChefApp());

    expect(find.text('SnapChef'), findsOneWidget);
    expect(find.text('What do you have?'), findsOneWidget);
    expect(find.text('rice, egg, onion'), findsOneWidget);
    expect(find.text('Cook'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsOneWidget);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Cook'));
    await tester.pump();

    expect(
      find.text('Please enter at least one ingredient.'),
      findsOneWidget,
    );
  });
}
