// WHAT THIS FILE IS FOR
// Small building blocks used by more than one screen.

import 'package:material_ui/material_ui.dart';

import '../models/recipe.dart';

/// Centres the content and limits its width, so text lines do not become
/// uncomfortably long on tablets and desktop screens.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child});

  final Widget child; // the content to limit

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: child,
      ),
    );
  }
}

/// The fixed area at the bottom that holds the main button.
class PageWidthBar extends StatelessWidget {
  const PageWidthBar({
    super.key,
    this.maxHeight = double.infinity, // no limit unless a screen sets one
    required this.children,
  });

  final double maxHeight; // the bar scrolls if it would be taller than this
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: 1, // only as tall as its content
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 720, maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch, // full-width button
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Icon, title and hint, shown when a list has nothing in it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message; // tells the user how to fill the list

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      // Scrollable, so it still fits when the keyboard covers half the screen.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min, // only as tall as its content
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16), // a SizedBox is simply empty space
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant, // softer text
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A coloured box for errors and warnings, with an optional Retry button.
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry; // null hides the button

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true, // screen readers announce it as soon as it appears
      child: Card(
        color: colors.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: colors.onErrorContainer),
              const SizedBox(width: 12),
              // Expanded gives the text all remaining width, so it wraps.
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
              // `if` inside a list adds the widget only when it is needed.
              if (onRetry != null)
                TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

/// "30 min  |  Serves 2  |  Easy" with icons.
class RecipeFacts extends StatelessWidget {
  const RecipeFacts({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    // A small helper, because the same icon + text pair is needed three times.
    Widget fact(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 4),
        // Flexible lets very large text wrap instead of running off the card.
        Flexible(
          child: Text(text, style: TextStyle(color: color)),
        ),
      ],
    );

    // Wrap moves items to the next line when the screen is narrow.
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        if (recipe.minutes > 0) fact(Icons.schedule, '${recipe.minutes} min'),
        fact(Icons.people_outline, 'Serves ${recipe.servings}'),
        if (recipe.difficulty.isNotEmpty)
          fact(Icons.bar_chart, recipe.difficulty),
      ],
    );
  }
}

/// Shows a short message at the bottom, replacing any older one. [action] is
/// the text of an optional button, and [onAction] is what that button does.
void showMessage(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar() // `..` calls several methods on the same object
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false, // always disappears, even when it has a button
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}
