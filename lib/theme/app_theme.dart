// WHAT THIS FILE IS FOR
// One place for colours and shapes, so every screen looks the same.

import 'package:material_ui/material_ui.dart';

/// Builds the light or the dark theme, depending on [brightness].
ThemeData buildAppTheme(Brightness brightness) {
  // Flutter creates a full set of matching colours from this one colour.
  final colors = ColorScheme.fromSeed(
    seedColor: Colors.deepOrange,
    brightness: brightness,
  );
  final corners = BorderRadius.circular(16); // shared rounded corners

  return ThemeData(
    colorScheme: colors,
    // Cards: flat, softly tinted and rounded.
    cardTheme: CardThemeData(
      elevation: 0, // no shadow
      margin: EdgeInsets.zero, // each screen decides its own spacing
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: corners),
      clipBehavior: Clip.antiAlias, // tap ripples stay inside the corners
    ),
    // Text fields: filled boxes; the outline appears only when focused.
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: corners,
        borderSide: BorderSide.none,
      ),
    ),
    // Main buttons: 52 pixels high, so they are easy to tap while cooking.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
    ),
    // Floating messages do not cover the navigation bar.
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
