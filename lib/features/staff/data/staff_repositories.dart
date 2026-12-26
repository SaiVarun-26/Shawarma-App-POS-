import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/local_store.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/errors/firebase_error_mapper.dart';
import '../../../core/utils/ids.dart';
import '../../auth/domain/app_user.dart';
import '../domain/staff_repository.dart';

class LocalStaffRepository implements StaffRepository {
  LocalStaffRepository(this._store);

  final LocalStore _store;

  @override
  Stream<List<AppUser>> watchStaff() {
    return _store.watchList(StoreKeys.users).map((rows) {
      return rows.map((row) => AppUser.fromJson(row)).toList()
        ..sort((a, b) => a.role.index.compareTo(b.role.index));
    });
  }

  @override
  Future<AppUser> createStaff({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (password.length < 6) {
      throw const AppFailure('Password must have at least 6 characters.');
    }
    final rows = _store.readList(StoreKeys.users);
    final exists = rows.any(
      (row) => (row['email'] as String? ?? '').toLowerCase() == normalized,
    );
    if (exists) {
      throw const AppFailure('This email address is already registered.');
    }
    final user = AppUser(
      uid: newId('user'),
      name: name.trim(),
      email: normalized,
      role: role,
      createdAt: DateTime.now(),
    );
    rows.add({...user.toJson(), 'password': password});
    await _store.writeList(StoreKeys.users, rows);
    return user;
  }

  @override
  Future<void> setStaffActive({required String uid, required bool active}) async {
    final rows = _store.readList(StoreKeys.users);
    final index = rows.indexWhere((row) => row['uid'] == uid);
    if (index == -1) throw const AppFailure('Staff member not found.');
    rows[index] = {...rows[index], 'active': active};
    await _store.writeList(StoreKeys.users, rows);
  }

  @override
  Future<void> updateFcmToken(String uid, String? token) async {
    // Local Mode has no push service.
  }
}

class FirebaseStaffRepository implements StaffRepository {
  FirebaseStaffRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<List<AppUser>> watchStaff() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => AppUser.fromJson(doc.data(), uid: doc.id))
          .toList()
        ..sort((a, b) => a.role.index.compareTo(b.role.index));
    });
  }

  /// Creates the sign-in account on a short-lived secondary Firebase app so the
  /// Owner stays signed in on the main app.
  @override
  Future<AppUser> createStaff({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    if (password.length < 6) {
      throw const AppFailure('Password must have at least 6 characters.');
    }
    final normalized = email.trim().toLowerCase();
    final cleanName = name.trim();
    FirebaseApp? secondaryApp;
    UserCredential? cred;
    try {
      secondaryApp = await Firebase.initializeApp(
        name: 'staff-provisioning-${DateTime.now().microsecondsSinceEpoch}',
        options: Firebase.app().options,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: normalized,
        password: password,
      );
      final uid = cred.user!.uid;
      try {
        await cred.user!.updateDisplayName(cleanName);
      } catch (_) {
        // Display name is optional.
      }
      final now = DateTime.now();
      final user = AppUser(
        uid: uid,
        name: cleanName,
        email: normalized,
        role: role,
        createdAt: now,
      );
      await _firestore.collection('users').doc(uid).set({
        ...user.toJson(),
        'createdAt': Timestamp.fromDate(now),
      });
      await secondaryAuth.signOut();
      return user;
    } on FirebaseAuthException catch (error) {
      await _deleteFreshUser(cred);
      throw AppFailure(mapAuthError(error));
    } on FirebaseException catch (error) {
      await _deleteFreshUser(cred);
      throw AppFailure(mapFirebaseError(error));
    } finally {
      try {
        await secondaryApp?.delete();
      } catch (_) {
        // Best effort cleanup.
      }
    }
  }

  Future<void> _deleteFreshUser(UserCredential? cred) async {
    try {
      await cred?.user?.delete();
    } catch (_) {
      // Best effort cleanup.
    }
  }

  @override
  Future<void> setStaffActive({required String uid, required bool active}) {
    return _firestore.collection('users').doc(uid).update({'active': active});
  }

  @override
  Future<void> updateFcmToken(String uid, String? token) async {
    try {
      await _firestore.collection('users').doc(uid).update({'fcmToken': token});
    } catch (_) {
      // Token storage is best effort.
    }
  }
}
