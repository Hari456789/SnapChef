// WHAT THIS FILE IS FOR
// The Shopping tab: a checklist of things to buy. Items are typed here or
// added from a recipe's missing ingredients.

import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/shopping_item.dart';
import '../state/providers.dart';
import '../widgets/common.dart';

class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key});

  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  final _input = TextEditingController(); // the text being typed

  // Shortcut to the object that changes the list.
  ShoppingNotifier get _notifier => ref.read(shoppingProvider.notifier);

  @override
  void dispose() {
    _input.dispose(); // release the controller with the screen
    super.dispose();
  }

  void _add() {
    // "milk, bread" becomes two items.
    final items = _input.text
        .split(',')
        .map((e) => ShoppingItem(name: e.trim()));
    _notifier.add(items); // skips blanks and duplicates
    _input.clear();
  }

  /// Changes the list and offers Undo, which restores [before].
  void _removeWithUndo(
    List<ShoppingItem> before,
    String message,
    VoidCallback change,
  ) {
    final notifier = _notifier; // keep it for when Undo is pressed later
    change();
    showMessage(
      context,
      message,
      action: 'Undo',
      onAction: () => notifier.set(before),
    );
  }

  Future<void> _copy(List<ShoppingItem> items) async {
    // One line per unticked item, ready to paste into a chat.
    final text = items
        .where((e) => !e.done)
        .map((e) => '- ${e.quantity} ${e.name}'.replaceAll('  ', ' '))
        .join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showMessage(context, 'Shopping list copied');
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(shoppingProvider);
    // Things still to buy come first, ticked things move to the bottom.
    final sorted = [
      ...items.where((e) => !e.done), // `...` inserts all items of a list
      ...items.where((e) => e.done),
    ];
    final hasDone = items.any((e) => e.done);
    final hasOpen = items.any((e) => !e.done);

    return PageWidth(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _add(),
              onEditingComplete: () {}, // keeps the keyboard open
              decoration: InputDecoration(
                labelText: 'Add to shopping list',
                hintText: 'e.g. milk, bread',
                suffixIcon: IconButton(
                  tooltip: 'Add item',
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                ),
              ),
            ),
          ),
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // Wrap moves the second button below when the screen is narrow
              // or the user has chosen very large text.
              child: Wrap(
                alignment: WrapAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: hasOpen ? () => _copy(items) : null,
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy list'),
                  ),
                  TextButton.icon(
                    onPressed: hasDone
                        ? () => _removeWithUndo(
                            items,
                            'Ticked items removed',
                            _notifier.clearDone,
                          )
                        : null,
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Clear ticked'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? const EmptyState(
                    icon: Icons.shopping_basket_outlined,
                    title: 'Nothing to buy',
                    message:
                        'Add items above, or add missing ingredients from '
                        'a recipe.',
                  )
                : ListView.builder(
                    itemCount: sorted.length,
                    itemBuilder: (context, i) {
                      final item = sorted[i];
                      return CheckboxListTile(
                        // The key lets Flutter follow an item when it moves.
                        key: ValueKey(item.key),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: item.done,
                        onChanged: (_) => _notifier.toggle(item),
                        title: Text(
                          item.name,
                          style: item.done
                              ? const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                )
                              : null, // null = the normal style
                        ),
                        subtitle: item.quantity.isEmpty
                            ? null
                            : Text(item.quantity),
                        secondary: IconButton(
                          tooltip: 'Remove ${item.name}',
                          icon: const Icon(Icons.close),
                          onPressed: () => _removeWithUndo(
                            items,
                            '${item.name} removed',
                            () => _notifier.remove(item),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
