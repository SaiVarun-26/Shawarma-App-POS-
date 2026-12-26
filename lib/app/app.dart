import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/menu/presentation/menu_providers.dart';
import 'app_router.dart';

class ShawarmaPosApp extends ConsumerStatefulWidget {
  const ShawarmaPosApp({super.key});

  @override
  ConsumerState<ShawarmaPosApp> createState() => _ShawarmaPosAppState();
}

class _ShawarmaPosAppState extends ConsumerState<ShawarmaPosApp> {
  String? _bootstrappedUid;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final user = ref.watch(currentUserProvider).value;

    // Seed the menu once per signed-in session when this build has no seed
    // of the current menu version yet.
    if (user != null && _bootstrappedUid != user.uid) {
      _bootstrappedUid = user.uid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        seedMenuIfNeeded(ref);
      });
    }

    // A disabled account is signed out as soon as the change reaches the app.
    ref.listen(currentUserProvider, (previous, next) {
      final current = next.value;
      if (current != null && !current.active) {
        ref.read(authActionsProvider).signOut();
      }
    });

    return MaterialApp.router(
      title: 'Shawarma Craver POS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
