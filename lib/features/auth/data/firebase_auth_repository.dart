import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/firebase_error_mapper.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<AppUser?> watchCurrentUser() {
    final controller = StreamController<AppUser?>.broadcast();
    StreamSubscription<User?>? authSub;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? profileSub;

    controller.onListen = () {
      authSub = _auth.authStateChanges().listen((fbUser) {
        profileSub?.cancel();
        if (fbUser == null) {
          controller.add(null);
          return;
        }
        // Realtime profile listener so role and active changes reach the app.
        profileSub = _firestore
            .collection('users')
            .doc(fbUser.uid)
            .snapshots()
            .listen(
              (snapshot) {
                final data = snapshot.data();
                controller.add(
                  data == null ? null : AppUser.fromJson(data, uid: fbUser.uid),
                );
              },
              onError: (Object _) => controller.add(null),
            );
      });
    };

    controller.onCancel = () async {
      await authSub?.cancel();
      await profileSub?.cancel();
    };

    return controller.stream;
  }

  @override
  Stream<bool> watchOwnerConfigured() {
    return _firestore
        .collection('settings')
        .doc('bootstrap')
        .snapshots()
        .map((snapshot) => snapshot.data()?['ownerConfigured'] == true);
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final uid = cred.user!.uid;
      Map<String, dynamic>? data;
      try {
        final doc = await _firestore.collection('users').doc(uid).get();
        data = doc.data();
      } on FirebaseException catch (error) {
        if (error.code == 'unavailable') {
          // Fresh device, offline: the profile has never been cached.
          rethrow;
        }
        rethrow;
      }
      if (data == null) {
        await _auth.signOut();
        throw const AppFailure(
          'This login has no staff profile. Ask the owner to add you.',
        );
      }
      final user = AppUser.fromJson(data, uid: uid);
      if (!user.active) {
        await _auth.signOut();
        throw const AppFailure('This account is disabled. Contact the owner.');
      }
      return user;
    } on FirebaseAuthException catch (error) {
      throw AppFailure(mapAuthError(error));
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') {
        throw const AppFailure(
          'Could not load your profile. Connect to the internet and try again.',
        );
      }
      throw AppFailure(mapFirebaseError(error));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<AppUser> createInitialOwner({
    required String name,
    required String email,
    required String password,
  }) async {
    UserCredential? cred;
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final fbUser = cred.user!;
      final now = DateTime.now();
      final user = AppUser(
        uid: fbUser.uid,
        name: cleanName,
        email: cleanEmail,
        role: UserRole.owner,
        active: true,
        createdAt: now,
      );
      try {
        await fbUser.updateDisplayName(cleanName);
      } catch (_) {
        // Display name is optional.
      }
      await _firestore.collection('users').doc(user.uid).set({
        ...user.toJson(),
        'createdAt': Timestamp.fromDate(now),
      });
      await _firestore.collection('settings').doc('bootstrap').set({
        'ownerConfigured': true,
        'ownerUid': user.uid,
        'configuredAt': Timestamp.fromDate(now),
      });
      return user;
    } on FirebaseAuthException catch (error) {
      await _rollback(cred);
      throw AppFailure(mapAuthError(error));
    } on FirebaseException catch (error) {
      await _rollback(cred);
      throw AppFailure(mapFirebaseError(error));
    } on AppFailure {
      await _rollback(cred);
      rethrow;
    }
  }

  Future<void> _rollback(UserCredential? cred) async {
    try {
      await cred?.user?.delete();
    } catch (_) {
      // Best effort cleanup.
    }
    try {
      await _auth.signOut();
    } catch (_) {
      // Best effort cleanup.
    }
  }
}
