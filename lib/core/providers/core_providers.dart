import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/firebase_auth_repository.dart';
import '../../features/auth/data/local_auth_repository.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/menu/data/menu_repositories.dart';
import '../../features/menu/domain/menu_repository.dart';
import '../../features/notifications/notification_service.dart';
import '../../features/orders/data/order_repositories.dart';
import '../../features/orders/domain/order_repository.dart';
import '../../features/settings/data/settings_repositories.dart';
import '../../features/settings/domain/business_settings.dart';
import '../../features/shift/data/shift_repositories.dart';
import '../../features/shift/domain/shift_repository.dart';
import '../../features/staff/data/staff_repositories.dart';
import '../../features/staff/domain/staff_repository.dart';
import '../data/local_store.dart';

/// Data backend of the app.
///
/// - [firebase]: Firestore + Firebase Auth + Cloud Messaging (production).
/// - [local]: device storage only, used when no Firebase project is configured
///   so the POS still runs on one device.
enum BackendMode { local, firebase }

final backendModeProvider = Provider<BackendMode>((ref) => BackendMode.local);

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider is overridden in main.');
});

final localStoreProvider = Provider<LocalStore>((ref) {
  throw UnimplementedError('localStoreProvider is overridden in main.');
});

bool _isFirebase(Ref ref) =>
    ref.read(backendModeProvider) == BackendMode.firebase;

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (_isFirebase(ref)) {
    return FirebaseAuthRepository(FirebaseAuth.instance, FirebaseFirestore.instance);
  }
  return LocalAuthRepository(ref.watch(localStoreProvider));
});

final menuRepositoryProvider = Provider<MenuRepository>((ref) {
  if (_isFirebase(ref)) {
    return FirebaseMenuRepository(FirebaseFirestore.instance);
  }
  return LocalMenuRepository(ref.watch(localStoreProvider));
});

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  if (_isFirebase(ref)) {
    return FirebaseShiftRepository(FirebaseFirestore.instance);
  }
  return LocalShiftRepository(ref.watch(localStoreProvider));
});

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final shiftRepository = ref.watch(shiftRepositoryProvider);
  if (_isFirebase(ref)) {
    return FirebaseOrderRepository(FirebaseFirestore.instance, shiftRepository);
  }
  return LocalOrderRepository(ref.watch(localStoreProvider), shiftRepository);
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  if (_isFirebase(ref)) {
    return FirebaseSettingsRepository(FirebaseFirestore.instance);
  }
  return LocalSettingsRepository(ref.watch(localStoreProvider));
});

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  if (_isFirebase(ref)) {
    return FirebaseStaffRepository(FirebaseFirestore.instance);
  }
  return LocalStaffRepository(ref.watch(localStoreProvider));
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(
    ref.watch(sharedPreferencesProvider),
    firebaseEnabled: ref.watch(backendModeProvider) == BackendMode.firebase,
  );
});

/// Settings with a synchronous default so widgets never block on loading.
final businessSettingsProvider = StreamProvider<BusinessSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});

final businessSettingsValueProvider = Provider<BusinessSettings>((ref) {
  return ref.watch(businessSettingsProvider).value ?? const BusinessSettings();
});
