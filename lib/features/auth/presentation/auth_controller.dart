import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../cart/presentation/cart_controller.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

final currentUserProvider = StreamProvider<AppUser?>((ref) {
  return ref.watch(authRepositoryProvider).watchCurrentUser();
});

final ownerConfiguredProvider = StreamProvider<bool>((ref) {
  return ref.watch(authRepositoryProvider).watchOwnerConfigured();
});

/// Auth use cases. Keeps notification and cart state in sync with the session.
class AuthActions {
  AuthActions(this._ref);

  final Ref _ref;

  AuthRepository get _repository => _ref.read(authRepositoryProvider);

  Future<void> signIn({required String email, required String password}) async {
    final user = await _repository.signIn(email: email, password: password);
    _ref.read(cartControllerProvider.notifier).clear();
    await _ref
        .read(notificationServiceProvider)
        .onSignedIn(user, _ref.read(staffRepositoryProvider));
  }

  Future<void> createInitialOwner({
    required String name,
    required String email,
    required String password,
  }) async {
    final user = await _repository.createInitialOwner(
      name: name,
      email: email,
      password: password,
    );
    await _ref
        .read(notificationServiceProvider)
        .onSignedIn(user, _ref.read(staffRepositoryProvider));
  }

  Future<void> signOut() async {
    _ref.read(cartControllerProvider.notifier).clear();
    await _repository.signOut();
  }
}

final authActionsProvider = Provider<AuthActions>(AuthActions.new);
