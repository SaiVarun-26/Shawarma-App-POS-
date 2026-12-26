import '../../auth/domain/app_user.dart';
import 'shift.dart';

abstract interface class ShiftRepository {
  /// The open shift, or null when the shop is closed.
  Stream<Shift?> watchActiveShift();

  /// Closed shifts, newest first.
  Stream<List<Shift>> watchRecentShifts({int limit = 10});

  /// Opens a new shift. Only the Owner can call this; the UI enforces the role.
  Future<Shift> openShift({required AppUser openedBy});

  /// Closes a shift, archives its summary in the analytics collection and
  /// returns the closed shift. Only the Owner can call this.
  Future<Shift> closeShift({
    required Shift shift,
    required AppUser closedBy,
    required ShiftCloseSummary summary,
  });

  /// Marks activity on the shift (order placed or order status changed).
  Future<void> touchActivity(String shiftId);

  /// Stores the last issued kitchen order number for the shift.
  Future<void> recordOrderPlaced(String shiftId, int sequence);
}

/// Business rule for the "Previous Shift Detected" prompt.
///
/// A shift is stale when it is still open but nobody touched an order for at
/// least [threshold]. The Owner then chooses to close it or to continue it.
abstract final class ShiftRules {
  static const Duration defaultInactivityThreshold = Duration(hours: 12);

  static bool isStale(
    Shift shift, {
    required DateTime now,
    required Duration threshold,
  }) {
    if (!shift.isOpen) return false;
    final effectiveThreshold = threshold <= Duration.zero
        ? defaultInactivityThreshold
        : threshold;
    return now.difference(shift.lastActivityAt) >= effectiveThreshold;
  }
}
