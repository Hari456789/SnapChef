import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:snapchef/screens/home_screens.dart';

import 'data/local_store.dart';
import 'firebase_options.dart';
import 'state/providers.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? startupError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await _activateAppCheck();
  } catch (e, stack) {
    debugPrint('Firebase initialization error: $e\n$stack');
    startupError =
        'Could not initialize Firebase. Please check your connection and restart the app.';
  }

  // Open the database before the first screen, so saved recipes show at once.
  LocalStore store;
  String? storageWarning;
  try {
    store = await HiveStore.open();
  } catch (e, stack) {
    debugPrint('Storage error: $e\n$stack');
    store = MemoryStore(); // the app still works, but forgets on closing
    storageWarning =
        'Storage is not available, so recipes and lists will be lost when '
        'you close the app.';
  }

  runApp(
    ProviderScope(
      // Every screen that asks for localStoreProvider now gets this store.
      overrides: [localStoreProvider.overrideWithValue(store)],
      child: SnapChefApp(
        startupError: startupError,
        storageWarning: storageWarning,
      ),
    ),
  );
}

Future<void> _activateAppCheck() async {
  const webDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  final isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  try {
    if (kIsWeb && kDebugMode) {
      await FirebaseAppCheck.instance.activate(
        providerWeb: WebDebugProvider(
          debugToken: webDebugToken.isNotEmpty ? webDebugToken : null,
        ),
      );
    } else if (isMobile) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestProvider(),
      );
    }
  } catch (e, stack) {
    // Allow the app to open even if App Check activation fails transiently.
    debugPrint('Firebase App Check activation error: $e\n$stack');
  }
}

/// The root of the app. It is a ConsumerWidget so that it can watch the chosen
/// light/dark appearance and redraw when it changes.
class SnapChefApp extends ConsumerWidget {
  const SnapChefApp({super.key, this.startupError, this.storageWarning});

  final String? startupError; // passed on to the Cook tab
  final String? storageWarning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'SnapChef',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      home: HomeScreen(
        startupError: startupError,
        storageWarning: storageWarning,
      ),
    );
  }
}
