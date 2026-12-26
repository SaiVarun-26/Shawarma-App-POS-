import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/app_card.dart';
import '../features/auth/domain/app_user.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/cashier/presentation/order_status_screen.dart';
import '../features/cashier/presentation/pos_screen.dart';
import '../features/kitchen/presentation/kitchen_screen.dart';
import '../features/owner/presentation/owner_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen(currentUserProvider, (_, _) => refresh.value++);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(currentUserProvider);
      final location = state.matchedLocation;
      if (auth.isLoading && !auth.hasValue) return null;
      final user = auth.value;
      if (user == null || !user.active) {
        return location == '/login' ? null : '/login';
      }
      switch (user.role) {
        case UserRole.owner:
          return location.startsWith('/owner') ? null : '/owner';
        case UserRole.cashier:
          return location.startsWith('/pos') ? null : '/pos';
        case UserRole.chef:
          return location == '/kitchen' ? null : '/kitchen';
      }
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const _LaunchGate()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/owner', builder: (context, state) => const OwnerShell()),
      GoRoute(path: '/pos', builder: (context, state) => const PosScreen()),
      GoRoute(
        path: '/pos/orders',
        builder: (context, state) => const OrderStatusScreen(),
      ),
      GoRoute(
        path: '/kitchen',
        builder: (context, state) => const KitchenScreen(),
      ),
    ],
    errorBuilder: (context, state) => const _LaunchGate(),
  );
});

/// Short loading gate while the saved session is restored.
class _LaunchGate extends StatelessWidget {
  const _LaunchGate();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 44),
            SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
