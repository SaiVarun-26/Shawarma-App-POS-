import '../../../core/data/local_store.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

/// Auth backed by device storage. Used only in Local Mode.
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository(this._store);

  final LocalStore _store;

  @override
  Stream<AppUser?> watchCurrentUser() {
    return _store.watchMap(StoreKeys.session).map((session) {
      final uid = session?['uid'] as String?;
      if (uid == null) return null;
      for (final row in _store.readList(StoreKeys.users)) {
        if (row['uid'] == uid) return AppUser.fromJson(row);
      }
      return null;
    });
  }

  @override
  Stream<bool> watchOwnerConfigured() => Stream.value(true);

  @override
  Future<AppUser> signIn({required String email, required String password}) async {
    final normalized = email.trim().toLowerCase();
    Map<String, dynamic>? match;
    for (final row in _store.readList(StoreKeys.users)) {
      if ((row['email'] as String? ?? '').toLowerCase() == normalized) {
        match = row;
        break;
      }
    }
    if (match == null || match['password'] != password) {
      throw const AppFailure('Incorrect email or password.');
    }
    final user = AppUser.fromJson(match);
    if (!user.active) {
      throw const AppFailure('This account is disabled. Contact the owner.');
    }
    await _store.writeMap(StoreKeys.session, {'uid': user.uid});
    return user;
  }

  @override
  Future<void> signOut() => _store.remove(StoreKeys.session);

  @override
  Future<AppUser> createInitialOwner({
    required String name,
    required String email,
    required String password,
  }) {
    throw const AppFailure('Owner setup is not needed in Local Mode.');
  }
}
