import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'app/app.dart';

// ✅ If you have this file, uncomment the next line and the options block below.
// import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MellanApp());


  // Catch Flutter framework errors
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exception}');
  };

  runZonedGuarded(() async {
    try {
      await Firebase.initializeApp(
        // ✅ If you have firebase_options.dart, use this:
        // options: DefaultFirebaseOptions.currentPlatform,
      );

      runApp(const MellanApp());
    } catch (e, st) {
      debugPrint('Firebase init failed: $e\n$st');

      // Show an error UI instead of staying stuck on splash/logo
      runApp(MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Startup failed:\n$e\n\n'
                    'Check Firebase initialization / firebase_options.dart',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ));
    }
  }, (e, st) {
    debugPrint('Uncaught zone error: $e\n$st');
  });
}
