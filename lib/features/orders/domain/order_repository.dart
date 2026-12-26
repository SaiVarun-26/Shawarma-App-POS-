import 'order.dart';

abstract interface class OrderRepository {
  /// Every order of one shift (live, archived and imported), oldest first.
  Stream<List<Order>> watchShiftOrders(String shiftId);

  /// Orders created or collected since [since]. Used for owner reports.
  Stream<List<Order>> watchOrdersSince(DateTime since);

  /// Saves a POS order as NEW and sends it to the kitchen.
  Future<Order> placeOrder(OrderDraft draft);

  /// NEW -> IN PROGRESS. The kitchen accepts an order once.
  Future<void> acceptOrder(Order order);

  /// IN PROGRESS -> READY.
  Future<void> markOrderReady(Order order);

  /// READY -> COLLECTED. This archives the order and updates analytics.
  Future<void> collectOrder(Order order);

  /// Stores imported sales as collected orders of the given shift.
  Future<int> importOrders(List<OrderDraft> drafts);
}
