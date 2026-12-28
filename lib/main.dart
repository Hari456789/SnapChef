import 'package:firebase_app_check/firebase_app_check.dart'; // NEW
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'; // NEW (kDebugMode, kIsWeb, platform)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapchef/screens/home_screens.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // App Check: debug provider on web (debug mode), Android, and iOS.
  const webDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  final isMobile = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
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

  runApp(const ProviderScope(child: SnapChefApp()));
}

class SnapChefApp extends StatelessWidget {
  const SnapChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SnapChef',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}