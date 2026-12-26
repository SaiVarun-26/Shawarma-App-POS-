import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/core_providers.dart';
import '../../analytics/domain/analytics.dart';
import '../../auth/domain/app_user.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/order_providers.dart';
import '../domain/shift.dart';
import '../domain/shift_repository.dart';

final activeShiftProvider = StreamProvider<Shift?>((ref) {
  return ref.watch(shiftRepositoryProvider).watchActiveShift();
});

final recentShiftsProvider = StreamProvider<List<Shift>>((ref) {
  return ref.watch(shiftRepositoryProvider).watchRecentShifts();
});

/// Clock used for shift duration, elapsed times and stale-shift detection.
final nowProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 20), (_) => DateTime.now());
});

/// The open shift when it looks like a previous shift, otherwise null.
final staleShiftProvider = Provider<Shift?>((ref) {
  final shift = ref.watch(activeShiftProvider).value;
  if (shift == null) return null;
  final settings = ref.watch(businessSettingsValueProvider);
  final now = ref.watch(nowProvider).value ?? DateTime.now();
  return ShiftRules.isStale(
    shift,
    now: now,
    threshold: settings.inactivityThreshold,
  )
      ? shift
      : null;
});

/// Shift ids for which the Owner already answered the previous-shift prompt.
class DismissedStaleShiftController extends Notifier<String?> {
  @override
  String? build() => null;

  void dismiss(String shiftId) => state = shiftId;
}

final dismissedStaleShiftProvider =
    NotifierProvider<DismissedStaleShiftController, String?>(
      DismissedStaleShiftController.new,
    );

/// Open Shop / Close Shop use cases. Both are Owner-only business rules.
class ShiftActions {
  ShiftActions(this._ref);

  final Ref _ref;

  Future<Shift> openShop({required AppUser owner}) async {
    if (!owner.isOwner) {
      throw const AppFailure('Only the owner can open the shop.');
    }
    return _ref.read(shiftRepositoryProvider).openShift(openedBy: owner);
  }

  Future<void> closeShift({
    required Shift shift,
    required AppUser owner,
  }) async {
    if (!owner.isOwner) {
      throw const AppFailure('Only the owner can close the shop.');
    }
    final orders = _ref.read(shiftOrdersProvider(shift.id)).value ?? const <Order>[];
    final analytics = AnalyticsCalculator.forShift(
      orders: orders,
      shift: shift,
      now: DateTime.now(),
    );
    await _ref.read(shiftRepositoryProvider).closeShift(
      shift: shift,
      closedBy: owner,
      summary: ShiftCloseSummary(
        totalRevenue: analytics.revenue,
        totalOrders: analytics.ordersCount,
        completedOrders: analytics.completedCount,
      ),
    );
  }
}

final shiftActionsProvider = Provider<ShiftActions>(ShiftActions.new);
