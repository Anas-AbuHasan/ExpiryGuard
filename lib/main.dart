import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app.dart';
import 'core/theme.dart';
import 'firebase_options.dart';
import 'screens/auth/setup_required_screen.dart';

/// Development only: `--dart-define=USE_EMULATOR=true` talks to the local
/// Firebase Emulator Suite instead of a real project (see README).
const _useEmulator = bool.fromEnvironment('USE_EMULATOR');
const _emulatorHost = String.fromEnvironment('EMULATOR_HOST');
Future<void> main() => runExpiryGuard();

Future<void> runExpiryGuard({FirebaseOptions? firebaseOptions}) async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones(); // needed for the Asia/Hebron business date

  String? storageEmulatorHost;
  try {
    if (_useEmulator) {
      final host = _emulatorHost.isNotEmpty
          ? _emulatorHost
          : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : 'localhost';
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'demo-key',
          appId: '1:000000000000:web:demo',
          messagingSenderId: '000000000000',
          projectId: 'demo-expiryguard',
          storageBucket: 'demo-expiryguard.appspot.com',
        ),
      );
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      await FirebaseStorage.instance.useStorageEmulator(host, 9199);
      storageEmulatorHost = host;
    } else {
      await Firebase.initializeApp(
        options: firebaseOptions ?? DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
    runApp(const _SetupApp());
    return;
  }

  runApp(ExpiryGuardApp(storageEmulatorHost: storageEmulatorHost));
}

/// Minimal RTL app shown when Firebase has not been configured.
class _SetupApp extends StatelessWidget {
  const _SetupApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    builder: (context, child) => DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.backdrop),
      child: child!,
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const SetupRequiredScreen(),
  );
}
