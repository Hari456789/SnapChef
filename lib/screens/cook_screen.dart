// WHAT THIS FILE IS FOR
// The Cook tab. The user adds ingredients (photo, typing or one tap), sets the
// preferences and presses "Cook" to get a recipe from the AI chef.

import 'package:flutter/foundation.dart'; // Uint8List, kIsWeb and more
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart'; // camera and gallery
import 'package:material_ui/material_ui.dart';

import '../ai/chef_ai.dart';
import '../models/cook_setup.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'recipe_screen.dart';

// Common items offered as one-tap buttons.
const _quickAdd = [
  'Rice', 'Egg', 'Onion', 'Tomato', 'Potato', //
  'Coconut', 'Chicken', 'Lentils', 'Garlic', 'Curry leaves',
];

class CookScreen extends ConsumerStatefulWidget {
  const CookScreen({
    super.key,
    this.active = true,
    this.startupError,
    this.storageWarning,
  });

  final bool active; // false while another tab is open
  final String? startupError;
  final String? storageWarning;

  @override
  ConsumerState<CookScreen> createState() => _CookScreenState();
}

class _CookScreenState extends ConsumerState<CookScreen> {
  final _input = TextEditingController(); // text in the ingredient box
  late final TextEditingController _avoid; // text in the "avoid" box
  final _picker = ImagePicker();

  Uint8List? _photo; // the last chosen photo, shown as a preview
  bool _scanning = false; // true while the AI looks at the photo
  bool _cooking = false; // true while the AI writes a recipe
  String? _inputError; // message under the ingredient box
  String? _error; // message in the red card
  VoidCallback? _retry; // what the Retry button repeats

  // Every request gets a number. If the user cancels, the number moves on and
  // the late answer is recognised as old and ignored.
  int _cookRequest = 0;
  int _scanRequest = 0;

  // Shortcut, because the notifier is needed in many places below.
  CookSetupNotifier get _setupNotifier => ref.read(cookSetupProvider.notifier);

  // Runs once, when the screen is created.
  @override
  void initState() {
    super.initState();
    // Start with the "avoid" text saved last time.
    _avoid = TextEditingController(text: ref.read(cookSetupProvider).avoid);
    _recoverLostPhoto();
  }

  // Runs once, when the screen is destroyed. Controllers must be released.
  @override
  void dispose() {
    _input.dispose();
    _avoid.dispose();
    super.dispose();
  }

  /// Android may close the app while the camera is open to free memory. This
  /// collects the photo when the app starts again.
  Future<void> _recoverLostPhoto() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final lost = await _picker.retrieveLostData();
      final file = lost.file;
      if (file != null) await _scan(await file.readAsBytes());
    } catch (e) {
      debugPrint('No photo to recover: $e'); // nothing useful to tell the user
    }
  }

  /// Opens the camera or the gallery, then scans the chosen photo.
  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1280, // smaller photos upload faster and are clear enough
        maxHeight: 1280,
        imageQuality: 80,
        requestFullMetadata: false, // we do not need location or other details
      );
      if (file == null) return; // the user closed the camera or gallery
      await _scan(await file.readAsBytes());
    } catch (e) {
      debugPrint('Photo error: $e');
      if (!mounted) return; // the screen is gone, so it cannot be updated
      setState(() {
        _error =
            'Could not open the photo. Check the camera and photo '
            'permissions, or type your ingredients instead.';
        _retry = null;
      });
    }
  }

  /// Asks the AI which ingredients are in the photo and adds them.
  Future<void> _scan(Uint8List photo) async {
    if (!mounted) return;
    final request = ++_scanRequest; // this scan's number
    setState(() {
      _photo = photo;
      _error = widget.startupError; // null when Firebase started correctly
      _retry = null;
    });
    if (widget.startupError != null) return; // the AI is not available

    setState(() => _scanning = true);
    try {
      final found = await ref.read(chefProvider).detectIngredients(photo);
      if (!mounted || request != _scanRequest) return; // cancelled meanwhile
      final added = _setupNotifier.addIngredients(found);
      setState(() => _inputError = null);
      showMessage(
        context,
        found.isEmpty
            ? 'No ingredients found. Try a closer, brighter photo.'
            : added == 0
            ? 'Everything in the photo is already on your list.'
            : 'Added $added from your photo. Remove any that are wrong.',
      );
    } catch (e) {
      if (!mounted || request != _scanRequest) return;
      setState(() {
        _error = chefErrorMessage(e);
        _retry = () => _scan(photo); // try the same photo again
      });
    } finally {
      // Runs after success and after failure: the spinner must always stop.
      if (mounted && request == _scanRequest) {
        setState(() => _scanning = false);
      }
    }
  }

  void _removePhoto() {
    _scanRequest++; // ignore the answer of a scan that is still running
    setState(() {
      _photo = null;
      _scanning = false;
    });
  }

  /// Moves the typed text into the ingredient list.
  void _addTyped() {
    // "rice, egg" becomes two ingredients; new lines also separate them.
    _setupNotifier.addIngredients(_input.text.split(RegExp(r'[,\n]')));
    _input.clear();
    setState(() => _inputError = null);
  }

  /// Asks the AI for a recipe and opens it.
  Future<void> _cook() async {
    if (_cooking) return; // ignore a double tap
    FocusScope.of(context).unfocus();
    _addTyped(); // include text that was typed but not added yet

    final setup = ref.read(cookSetupProvider);
    if (setup.ingredients.isEmpty) {
      setState(() => _inputError = 'Please add at least one ingredient.');
      return;
    }
    if (widget.startupError != null) {
      setState(() => _error = widget.startupError);
      return;
    }

    final request = ++_cookRequest;
    setState(() {
      _cooking = true;
      _error = null;
    });

    try {
      // The last five titles, so pressing Cook again gives a new idea.
      final recentTitles = ref
          .read(recentProvider)
          .take(5)
          .map((e) => e.title)
          .toList();
      final recipe = await ref
          .read(chefProvider)
          .createRecipe(setup, avoidTitles: recentTitles);
      if (!mounted || request != _cookRequest) return; // cancelled

      ref.read(recentProvider.notifier).insert(recipe); // save it to history
      void open() => openRecipe(context, recipe);
      // Open the recipe only if the user is still on this tab. Otherwise do
      // not interrupt them; offer a button instead.
      if (widget.active && (ModalRoute.of(context)?.isCurrent ?? true)) {
        open();
      } else {
        showMessage(
          context,
          '${recipe.title} is ready',
          action: 'View',
          onAction: open,
        );
      }
    } catch (e) {
      if (!mounted || request != _cookRequest) return;
      setState(() {
        _error = chefErrorMessage(e);
        _retry = _cook;
      });
    } finally {
      if (mounted && request == _cookRequest) {
        setState(() => _cooking = false);
      }
    }
  }

  void _cancelCooking() {
    _cookRequest++; // the running request is now out of date
    setState(() => _cooking = false);
  }

  @override
  Widget build(BuildContext context) {
    // watch = redraw this screen whenever the choices change.
    final setup = ref.watch(cookSetupProvider);
    final theme = Theme.of(context);
    final gap = const SizedBox(height: 16);

    // Quick-add items that are not on the list yet.
    final chosen = setup.ingredients.map((e) => e.toLowerCase()).toSet();
    final suggestions = _quickAdd
        .where((e) => !chosen.contains(e.toLowerCase()))
        .toList();

    return LayoutBuilder(
      // LayoutBuilder tells us how much height is really available, which can
      // be very little in landscape with the keyboard open.
      builder: (context, space) => Column(
        children: [
          // The scrolling part.
          Expanded(
            child: PageWidth(
              child: ListView(
                padding: const EdgeInsets.all(16),
                // Dragging the page also closes the keyboard.
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (widget.storageWarning != null) ...[
                    NoticeCard(message: widget.storageWarning!),
                    gap,
                  ],
                  Text(
                    "What's in your kitchen?",
                    style: theme.textTheme.headlineSmall,
                  ),
                  gap,
                  _photoArea(theme),
                  gap,
                  TextField(
                    controller: _input,
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _addTyped(), // the keyboard's Done key
                    // An empty function here keeps the keyboard open after Done,
                    // so several ingredients can be typed one after another.
                    onEditingComplete: () {},
                    onChanged: (_) {
                      // Hide the error as soon as the user starts to fix it.
                      if (_inputError != null) {
                        setState(() => _inputError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Add ingredients',
                      hintText: 'e.g. rice, egg, onion',
                      errorText: _inputError,
                      suffixIcon: IconButton(
                        tooltip: 'Add ingredient',
                        onPressed: _addTyped,
                        icon: const Icon(Icons.add),
                      ),
                    ),
                  ),
                  gap,
                  if (setup.ingredients.isNotEmpty) ...[
                    // The chosen ingredients; each has an x to remove it.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final name in setup.ingredients)
                          InputChip(
                            label: Text(name),
                            deleteButtonTooltipMessage: 'Remove $name',
                            onDeleted: () =>
                                _setupNotifier.removeIngredient(name),
                          ),
                        TextButton(
                          onPressed: () => _clearAll(setup),
                          child: const Text('Clear all'),
                        ),
                      ],
                    ),
                    gap,
                  ],
                  if (suggestions.isNotEmpty) ...[
                    Text('Quick add', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final name in suggestions)
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: Text(name),
                            onPressed: () {
                              _setupNotifier.addIngredients([name]);
                              setState(() => _inputError = null);
                            },
                          ),
                      ],
                    ),
                    gap,
                  ],
                  _preferences(setup, theme),
                ],
              ),
            ),
          ),
          // The fixed part: always visible, so the main button is never lost.
          PageWidthBar(
            maxHeight: space.maxHeight,
            children: [
              if (_error != null) ...[
                NoticeCard(
                  message: _error!,
                  onRetry: _cooking || _scanning ? null : _retry,
                ),
                const SizedBox(height: 8),
              ],
              if (_cooking)
                Row(
                  children: [
                    const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(child: Text('The chef is thinking...')),
                    TextButton(
                      onPressed: _cancelCooking,
                      child: const Text('Cancel'),
                    ),
                  ],
                )
              else
                FilledButton.icon(
                  // null disables the button while a photo is being scanned.
                  onPressed: _scanning ? null : _cook,
                  icon: const Icon(Icons.restaurant_menu),
                  label: const Text('Cook'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Empties the ingredient list, with a way back.
  void _clearAll(CookSetup before) {
    _setupNotifier.update(before.copyWith(ingredients: []));
    showMessage(
      context,
      'Ingredients cleared',
      action: 'Undo',
      onAction: () => _setupNotifier.addIngredients(before.ingredients),
    );
  }

  /// The photo preview (if there is one) and the two photo buttons.
  Widget _photoArea(ThemeData theme) {
    // Desktop computers have no camera support in image_picker.
    final hasCamera = _picker.supportsImageSource(ImageSource.camera);
    return Column(
      children: [
        if (_photo != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              // Stack places widgets on top of each other.
              alignment: Alignment.center,
              children: [
                Image.memory(
                  _photo!,
                  height: 180,
                  width: double.infinity, // full width
                  fit: BoxFit.cover, // fill the area without stretching
                  semanticLabel: 'Your ingredient photo',
                  // Some browsers cannot show iPhone photos (HEIC).
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 180,
                    child: Center(child: Text('Preview not available')),
                  ),
                ),
                if (_scanning)
                  // A dark layer with a spinner over the photo.
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black54,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 12),
                          Text(
                            'Looking for ingredients...',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: 'Remove photo',
                    onPressed: _removePhoto,
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            if (hasCamera) ...[
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _scanning
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Take photo'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _scanning
                    ? null
                    : () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose photo'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The section that opens to show diet, cuisine, time, servings and avoid.
  Widget _preferences(CookSetup setup, ThemeData theme) {
    // Builds a title and a row of buttons where exactly one is selected.
    // <T> lets the same helper work with text and with numbers.
    Widget choices<T>(
      String title,
      List<T> options,
      T selected,
      String Function(T) label,
      CookSetup Function(T) change,
    ) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(label(option)),
                  selected: option == selected,
                  onSelected: (_) => _setupNotifier.update(change(option)),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      );
    }

    return Card(
      child: ExpansionTile(
        shape: const Border(), // removes the lines drawn when it is open
        leading: const Icon(Icons.tune),
        title: const Text('Preferences'),
        // A summary, so the user can check the choices without opening it.
        subtitle: Text(
          [
            if (setup.cuisine != 'Any') setup.cuisine,
            if (setup.diet != 'Any') setup.diet,
            'up to ${setup.maxMinutes} min',
            'serves ${setup.servings}',
            if (setup.avoid.trim().isNotEmpty) 'no ${setup.avoid.trim()}',
          ].join(', '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          choices(
            'Cuisine',
            kCuisines,
            setup.cuisine,
            (e) => e,
            (e) => setup.copyWith(cuisine: e),
          ),
          choices(
            'Diet',
            kDiets,
            setup.diet,
            (e) => e,
            (e) => setup.copyWith(diet: e),
          ),
          choices(
            'Time',
            kTimeLimits,
            setup.maxMinutes,
            (e) => '$e min',
            (e) => setup.copyWith(maxMinutes: e),
          ),
          Row(
            children: [
              Expanded(
                child: Text('Servings', style: theme.textTheme.labelLarge),
              ),
              IconButton(
                tooltip: 'Fewer servings',
                // null disables the button, so it cannot go below 1.
                onPressed: setup.servings <= 1
                    ? null
                    : () => _setupNotifier.update(
                        setup.copyWith(servings: setup.servings - 1),
                      ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('${setup.servings}', style: theme.textTheme.titleMedium),
              IconButton(
                tooltip: 'More servings',
                onPressed: setup.servings >= 12
                    ? null
                    : () => _setupNotifier.update(
                        setup.copyWith(servings: setup.servings + 1),
                      ),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _avoid,
            decoration: const InputDecoration(
              labelText: 'Allergies or foods to avoid',
              hintText: 'e.g. peanuts, prawns',
            ),
            onChanged: (text) =>
                _setupNotifier.update(setup.copyWith(avoid: text)),
          ),
        ],
      ),
    );
  }
}

/// The fixed area at the bottom that holds the main button.
class PageWidthBar extends StatelessWidget {
  const PageWidthBar({
    super.key,
    required this.maxHeight,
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
