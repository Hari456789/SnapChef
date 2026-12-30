// WHAT THIS FILE IS FOR
// The frame of the app: the top bar and the navigation between three tabs.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/providers.dart';
import 'cook_screen.dart';
import 'recipes_screen.dart';
import 'shopping_screen.dart';

// ConsumerStatefulWidget = a widget with its own state (the open tab) that can
// also read Riverpod providers through `ref`.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.startupError, this.storageWarning});

  /// Set when Firebase could not start, so the AI is not available.
  final String? startupError;

  /// Set when the database could not be opened, so nothing will be kept.
  final String? storageWarning;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _tab = 0; // 0 = Cook, 1 = Recipes, 2 = Shopping

  // Rotating the phone switches between the bottom bar and the side rail,
  // which moves the pages to another place in the widget tree. A GlobalKey
  // lets Flutter move them with their state instead of creating them again.
  final _pagesKey = GlobalKey();

  void _openTab(int index) {
    FocusScope.of(context).unfocus(); // close the keyboard
    setState(() => _tab = index); // setState redraws this widget
  }

  @override
  Widget build(BuildContext context) {
    // Wide windows get a side rail; phones get a bar at the bottom.
    final wide = MediaQuery.sizeOf(context).width >= 720;
    // Number of things still to buy, shown as a badge on the tab icon.
    final toBuy = ref.watch(shoppingProvider).where((e) => !e.done).length;

    // (label, icon when closed, icon when open) - used by both layouts.
    final tabs = [
      ('Cook', const Icon(Icons.restaurant), const Icon(Icons.restaurant)),
      (
        'Recipes',
        const Icon(Icons.menu_book_outlined),
        const Icon(Icons.menu_book),
      ),
      (
        'Shopping',
        Badge.count(
          count: toBuy,
          isLabelVisible: toBuy > 0, // no badge when the list is finished
          child: const Icon(Icons.shopping_basket_outlined),
        ),
        const Icon(Icons.shopping_basket),
      ),
    ];

    // IndexedStack keeps all three tabs alive and shows one, so typed text and
    // the scroll position survive when the user switches tabs.
    final pages = IndexedStack(
      key: _pagesKey,
      index: _tab,
      children: [
        CookScreen(
          active: _tab == 0,
          startupError: widget.startupError,
          storageWarning: widget.storageWarning,
        ),
        const RecipesScreen(),
        const ShoppingScreen(),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('SnapChef'),
        actions: const [_ThemeMenu()],
      ),
      body: !wide
          ? pages
          : Row(
              children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: _openTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    // Takes the three values out of each entry above.
                    for (final (label, icon, selected) in tabs)
                      NavigationRailDestination(
                        icon: icon,
                        selectedIcon: selected,
                        label: Text(label),
                      ),
                  ],
                ),
                Expanded(child: pages), // the page fills the remaining width
              ],
            ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _openTab,
              destinations: [
                for (final (label, icon, selected) in tabs)
                  NavigationDestination(
                    icon: icon,
                    selectedIcon: selected,
                    label: label,
                  ),
              ],
            ),
    );
  }
}

/// The top-right menu for choosing the light or dark appearance.
class _ThemeMenu extends ConsumerWidget {
  const _ThemeMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Appearance',
      icon: const Icon(Icons.brightness_6_outlined),
      initialValue: ref.watch(themeModeProvider), // highlights the current one
      onSelected: ref.read(themeModeProvider.notifier).set,
      itemBuilder: (context) => const [
        PopupMenuItem(value: ThemeMode.system, child: Text('Use device theme')),
        PopupMenuItem(value: ThemeMode.light, child: Text('Light')),
        PopupMenuItem(value: ThemeMode.dark, child: Text('Dark')),
      ],
    );
  }
}
