import '../../firebase_options.dart';

/// Tells whether a real Firebase project is configured.
///
/// The app falls back to Local Mode when no values are present so that the
/// POS stays usable on a single device without any cloud setup.
abstract final class FirebaseConfig {
  static bool get isConfigured {
    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      return options.apiKey.isNotEmpty &&
          options.projectId.isNotEmpty &&
          options.appId.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
