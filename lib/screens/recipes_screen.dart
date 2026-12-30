// WHAT THIS FILE IS FOR
// The Recipes tab: favourites and recent recipes, with search. Everything here
// is stored on the device, so it also works without internet.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recipe.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'recipe_screen.dart';

class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key});

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  bool _showRecent = false; // false = Favourites, true = Recent
  String _query = ''; // the search text

  // True when the search text appears in the title or in any ingredient.
  bool _matches(Recipe recipe) {
    final query = _query.trim().toLowerCase();
    return recipe.title.toLowerCase().contains(query) ||
        recipe.ingredients.any((e) => e.name.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    // Choose which of the two lists this screen works with.
    final provider = _showRecent ? recentProvider : favouritesProvider;
    final all = ref.watch(provider);
    final shown = all.where(_matches).toList();

    return PageWidth(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // The switch between the two lists.
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Favourites')),
                    ButtonSegment(value: true, label: Text('Recent')),
                  ],
                  selected: {_showRecent}, // {} is a Set with one value
                  onSelectionChanged: (value) =>
                      setState(() => _showRecent = value.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (text) => setState(() => _query = text),
                  decoration: const InputDecoration(
                    hintText: 'Search by dish or ingredient',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? _empty(nothingSaved: all.isEmpty)
                // builder creates only the visible rows, so long lists stay
                // smooth.
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _tile(shown[i], all),
                  ),
          ),
        ],
      ),
    );
  }

  /// Explains why the list is empty, and what to do about it.
  Widget _empty({required bool nothingSaved}) {
    if (!nothingSaved) {
      return const EmptyState(
        icon: Icons.search_off,
        title: 'No matches',
        message: 'Try another dish or ingredient.',
      );
    }
    return _showRecent
        ? const EmptyState(
            icon: Icons.history,
            title: 'No recipes yet',
            message: 'Recipes you make on the Cook tab appear here.',
          )
        : const EmptyState(
            icon: Icons.favorite_border,
            title: 'No favourites yet',
            message: 'Tap the heart on a recipe to keep it here.',
          );
  }

  /// One recipe row. [all] is the full list, needed to undo at the same place.
  Widget _tile(Recipe recipe, List<Recipe> all) {
    // Remember the notifier: Undo may be pressed after switching lists.
    final notifier = ref.read(
      (_showRecent ? recentProvider : favouritesProvider).notifier,
    );
    return Card(
      child: ListTile(
        onTap: () => openRecipe(context, recipe),
        title: Text(recipe.title),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: RecipeFacts(recipe: recipe),
        ),
        trailing: IconButton(
          tooltip: 'Remove ${recipe.title}',
          icon: const Icon(Icons.delete_outline),
          onPressed: () {
            final position = all.indexOf(recipe); // where Undo puts it back
            notifier.remove(recipe.id);
            showMessage(
              context,
              '${recipe.title} removed',
              action: 'Undo',
              onAction: () => notifier.insert(recipe, position),
            );
          },
        ),
      ),
    );
  }
}
