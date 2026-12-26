import 'package:firebase_auth/firebase_auth.dart';

/// Turns Firebase Auth errors into short messages a staff member can act on.
String mapAuthError(FirebaseAuthException error) {
  return switch (error.code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' ||
    'invalid-email' => 'Incorrect email or password.',
    'email-already-in-use' => 'This email address is already registered.',
    'weak-password' => 'Password must have at least 6 characters.',
    'user-disabled' => 'This account is disabled. Contact the owner.',
    'network-request-failed' => 'No internet connection. Try again.',
    'too-many-requests' => 'Too many attempts. Try again in a moment.',
    'permission-denied' => 'Permission denied. Check the Firestore security rules.',
    'operation-not-allowed' =>
      'Email sign-in is disabled in Firebase Authentication.',
    _ => error.message ?? 'Sign-in failed. Try again.',
  };
}

/// Turns Firestore errors into short messages a staff member can act on.
String mapFirebaseError(FirebaseException error) {
  return switch (error.code) {
    'permission-denied' => 'Permission denied. Check the Firestore security rules.',
    'unavailable' => 'You are offline. The app will sync when the connection returns.',
    'failed-precondition' => 'The database needs an index. Check the Firebase console.',
    'unauthenticated' => 'Your session expired. Sign in again.',
    _ => error.message ?? 'Something went wrong. Try again.',
  };
}
