import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/core_providers.dart';
import '../../analytics/domain/analytics.dart';
import '../../shift/presentation/shift_providers.dart';
import '../domain/order.dart';
import '../domain/order_repository.dart';

/// All orders of one shift, oldest first.
final shiftOrdersProvider = StreamProvider.family<List<Order>, String>((
  ref,
  shiftId,
) {
  return ref.watch(orderRepositoryProvider).watchShiftOrders(shiftId);
});

/// Orders of the open shift. Empty when the shop is closed.
final activeShiftOrdersProvider = Provider<AsyncValue<List<Order>>>((ref) {
  final shift = ref.watch(activeShiftProvider).value;
  if (shift == null) return const AsyncData<List<Order>>([]);
  return ref.watch(shiftOrdersProvider(shift.id));
});

/// Orders still in the kitchen (new, in progress or ready).
final activeOrdersProvider = Provider<List<Order>>((ref) {
  final orders = ref.watch(activeShiftOrdersProvider).value ?? const <Order>[];
  return orders.where((order) => order.status.isActive).toList();
});

/// Live analytics of the open shift.
final shiftAnalyticsProvider = Provider<ShiftAnalytics>((ref) {
  final shift = ref.watch(activeShiftProvider).value;
  final orders = ref.watch(activeShiftOrdersProvider).value ?? const <Order>[];
  final now = ref.watch(nowProvider).value ?? DateTime.now();
  return AnalyticsCalculator.forShift(orders: orders, shift: shift, now: now);
});

/// Orders from the last month, used by owner reports and shift history.
final recentOrdersProvider = StreamProvider<List<Order>>((ref) {
  final since = DateTime.now().subtract(const Duration(days: 31));
  return ref.watch(orderRepositoryProvider).watchOrdersSince(since);
});

/// Order lifecycle use cases used by the kitchen and cashier screens.
class OrderActions {
  OrderActions(this._ref);

  final Ref _ref;

  OrderRepository get _repository => _ref.read(orderRepositoryProvider);

  Future<void> accept(Order order) async {
    if (order.status != OrderStatus.newOrder) {
      throw const AppFailure('This order was already accepted.');
    }
    await _repository.acceptOrder(order);
  }

  Future<void> markReady(Order order) async {
    if (order.status != OrderStatus.inProgress) {
      throw const AppFailure('This order is not in progress.');
    }
    await _repository.markOrderReady(order);
  }

  Future<void> collect(Order order) async {
    if (order.status != OrderStatus.ready) {
      throw const AppFailure('This order is not ready yet.');
    }
    await _repository.collectOrder(order);
  }
}

final orderActionsProvider = Provider<OrderActions>(OrderActions.new);
