import 'app_user.dart';

abstract interface class AuthRepository {
  /// The signed-in user with a live role/active state, or null if signed out.
  Stream<AppUser?> watchCurrentUser();

  /// True when an Owner account exists. False only on a fresh Firebase project.
  Stream<bool> watchOwnerConfigured();

  Future<AppUser> signIn({required String email, required String password});

  Future<void> signOut();

  /// Creates the first Owner on a fresh Firebase project.
  Future<AppUser> createInitialOwner({
    required String name,
    required String email,
    required String password,
  });
}
