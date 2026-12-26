import 'package:firebase_core/firebase_core.dart' show FirebaseException;

import 'app_failure.dart';
import 'firebase_error_mapper.dart';

/// Converts any thrown error into a short message for staff.
String describeError(Object error) {
  if (error is AppFailure) return error.message;
  if (error is FirebaseException) return mapFirebaseError(error);
  return 'Something went wrong. Try again.';
}
