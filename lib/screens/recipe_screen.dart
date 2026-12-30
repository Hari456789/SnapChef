// WHAT THIS FILE IS FOR
// Shows one complete recipe, with buttons to save it, copy it, add missing
// ingredients to the shopping list, and start the step-by-step cooking mode.

import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recipe.dart';
import '../models/shopping_item.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'cooking_mode_screen.dart';

/// Opens a recipe on top of the current screen; the back button returns.
void openRecipe(BuildContext context, Recipe recipe) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => RecipeScreen(recipe: recipe)));
}

class RecipeScreen extends ConsumerWidget {
  const RecipeScreen({super.key, required this.recipe});

  final Recipe recipe; // the recipe to show

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: recipe.toPlainText()));
    // The user may have left while we waited, so check before using context.
    if (context.mounted) showMessage(context, 'Recipe copied');
  }

  void _addMissing(BuildContext context, WidgetRef ref) {
    // Turn recipe ingredients into shopping items.
    final added = ref
        .read(shoppingProvider.notifier)
        .add(
          recipe.missing.map(
            (e) => ShoppingItem(name: e.name, quantity: e.quantity),
          ),
        );
    showMessage(
      context,
      added == 0
          ? 'Already on your shopping list'
          : 'Added $added to your shopping list',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Watching the list redraws the heart when the recipe is saved or removed.
    final saved = ref.watch(favouritesProvider).any((e) => e.id == recipe.id);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Copy recipe',
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy),
          ),
          IconButton(
            tooltip: saved ? 'Remove from favourites' : 'Save to favourites',
            onPressed: () =>
                ref.read(favouritesProvider.notifier).toggle(recipe),
            icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
            color: saved ? theme.colorScheme.primary : null,
          ),
        ],
      ),
      // A fixed bar below the page, so the button never covers the recipe.
      bottomNavigationBar: SafeArea(
        child: PageWidthBar(
          children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CookingModeScreen(recipe: recipe),
                ),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start cooking'),
            ),
          ],
        ),
      ),
      body: SelectionArea(
        // SelectionArea lets the user select and copy any text.
        child: PageWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(recipe.title, style: theme.textTheme.headlineMedium),
              if (recipe.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(recipe.description, style: theme.textTheme.bodyLarge),
              ],
              const SizedBox(height: 12),
              RecipeFacts(recipe: recipe),
              const SizedBox(height: 24),
              Text('Ingredients', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final item in recipe.ingredients)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      // Tick = you have it, basket = you need to buy it.
                      Icon(
                        item.have
                            ? Icons.check_circle
                            : Icons.shopping_basket_outlined,
                        size: 20,
                        color: item.have
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                        semanticLabel: item.have ? 'You have' : 'To buy',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.label,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              if (recipe.missing.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _addMissing(context, ref),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(
                    'Add ${recipe.missing.length} missing to shopping list',
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Text('Steps', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              // `.indexed` gives the position (from 0) together with the step.
              for (final (index, step) in recipe.steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(radius: 14, child: Text('${index + 1}')),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          step.text,
                          // height adds space between lines for easy reading
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (recipe.tip.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.lightbulb_outline),
                    title: const Text("Chef's tip"),
                    subtitle: Text(recipe.tip),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // AI can be wrong, and with food that can matter for health.
              Text(
                'Written by AI. Check for allergens and make sure meat, fish '
                'and eggs are fully cooked.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
