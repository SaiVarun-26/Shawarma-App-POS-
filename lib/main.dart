import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/firebase_config.dart';
import 'core/data/local_seed.dart';
import 'core/data/local_store.dart';
import 'core/providers/core_providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = LocalStore(prefs);
  await LocalSeed.ensure(store);

  var mode = BackendMode.local;
  if (FirebaseConfig.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      try {
        // Offline persistence: orders keep working without a connection and
        // sync as soon as the device is back online.
        FirebaseFirestore.instance.settings = const Settings(
          persistenceEnabled: true,
          cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
        );
      } catch (error) {
        debugPrint('Firestore persistence settings skipped: $error');
      }
      mode = BackendMode.firebase;
    } catch (error) {
      debugPrint('Firebase init failed, starting in Local Mode: $error');
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localStoreProvider.overrideWithValue(store),
        backendModeProvider.overrideWithValue(mode),
      ],
      child: const ShawarmaPosApp(),
    ),
  );
}
