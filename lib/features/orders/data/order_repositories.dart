import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../../../core/data/local_store.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/ids.dart';
import '../../shift/domain/shift_repository.dart';
import '../domain/order.dart';
import '../domain/order_repository.dart';

Map<String, dynamic> _orderToFirestore(Order order) => {
  ...order.toJson(),
  'createdAt': Timestamp.fromDate(order.createdAt),
  'acceptedAt': order.acceptedAt == null
      ? null
      : Timestamp.fromDate(order.acceptedAt!),
  'readyAt': order.readyAt == null
      ? null
      : Timestamp.fromDate(order.readyAt!),
  'collectedAt': order.collectedAt == null
      ? null
      : Timestamp.fromDate(order.collectedAt!),
};

class LocalOrderRepository implements OrderRepository {
  LocalOrderRepository(this._store, this._shifts);

  final LocalStore _store;
  final ShiftRepository _shifts;
  final Map<String, int> _lastSequence = {};

  @override
  Stream<List<Order>> watchShiftOrders(String shiftId) {
    return _store.watchList(StoreKeys.orders).map((rows) {
      return rows
          .map((row) => Order.fromJson(row))
          .where((order) => order.shiftId == shiftId)
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    });
  }

  @override
  Stream<List<Order>> watchOrdersSince(DateTime since) {
    return _store.watchList(StoreKeys.orders).map((rows) {
      return rows
          .map((row) => Order.fromJson(row))
          .where((order) => !order.businessTime.isBefore(since))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  @override
  Future<Order> placeOrder(OrderDraft draft) async {
    if (draft.items.isEmpty) {
      throw const AppFailure('Cannot place an empty order.');
    }
    final now = DateTime.now();
    final sequence =
        math.max(draft.baseSequence, _lastSequence[draft.shiftId] ?? 0) + 1;
    _lastSequence[draft.shiftId] = sequence;
    final order = Order(
      id: newId('ord'),
      orderNumber: sequence,
      shiftId: draft.shiftId,
      createdAt: now,
      items: draft.items,
      paymentMethod: draft.paymentMethod,
      status: OrderStatus.newOrder,
      notes: draft.notes,
      createdBy: draft.createdBy,
      createdByName: draft.createdByName,
      source: OrderSources.pos,
      subtotal: draft.itemsTotal,
      total: draft.itemsTotal,
    );
    final rows = _store.readList(StoreKeys.orders)..add(order.toJson());
    await _store.writeList(StoreKeys.orders, rows);
    await _shifts.recordOrderPlaced(draft.shiftId, sequence);
    return order;
  }

  @override
  Future<void> acceptOrder(Order order) =>
      _advance(order, OrderStatus.inProgress);

  @override
  Future<void> markOrderReady(Order order) => _advance(order, OrderStatus.ready);

  @override
  Future<void> collectOrder(Order order) =>
      _advance(order, OrderStatus.collected);

  /// Only forward transitions are allowed, so an order is never prepared twice.
  Future<void> _advance(Order order, OrderStatus target) async {
    final rows = _store.readList(StoreKeys.orders);
    final index = rows.indexWhere((row) => row['id'] == order.id);
    if (index == -1) throw const AppFailure('Order not found.');
    final current = Order.fromJson(rows[index]);
    final now = DateTime.now();
    final updated = switch (target) {
      OrderStatus.inProgress when current.status == OrderStatus.newOrder =>
        current.copyWith(status: OrderStatus.inProgress, acceptedAt: now),
      OrderStatus.ready when current.status == OrderStatus.inProgress =>
        current.copyWith(status: OrderStatus.ready, readyAt: now),
      OrderStatus.collected when current.status == OrderStatus.ready =>
        current.copyWith(status: OrderStatus.collected, collectedAt: now),
      _ => throw AppFailure(
        'Order ${current.displayNumber} cannot move to ${target.label}.',
      ),
    };
    rows[index] = updated.toJson();
    await _store.writeList(StoreKeys.orders, rows);
    await _shifts.touchActivity(current.shiftId);
  }

  @override
  Future<int> importOrders(List<OrderDraft> drafts) async {
    if (drafts.isEmpty) return 0;
    final rows = _store.readList(StoreKeys.orders);
    final now = DateTime.now();
    for (final draft in drafts) {
      final at = draft.importedAt ?? now;
      final total = draft.importedTotal ?? draft.itemsTotal;
      final order = Order(
        id: newId('imp'),
        orderNumber: 0,
        shiftId: draft.shiftId,
        createdAt: at,
        items: draft.items,
        paymentMethod: draft.paymentMethod,
        status: OrderStatus.collected,
        notes: draft.notes,
        createdBy: draft.createdBy,
        createdByName: draft.createdByName,
        source: OrderSources.import,
        collectedAt: at,
        subtotal: total,
        total: total,
      );
      rows.add(order.toJson());
    }
    await _store.writeList(StoreKeys.orders, rows);
    return drafts.length;
  }
}

class FirebaseOrderRepository implements OrderRepository {
  FirebaseOrderRepository(this._firestore, this._shifts);

  final FirebaseFirestore _firestore;
  final ShiftRepository _shifts;
  final Map<String, int> _lastSequence = {};

  CollectionReference<Map<String, dynamic>> get _orders =>
      _firestore.collection('orders');

  @override
  Stream<List<Order>> watchShiftOrders(String shiftId) {
    return _orders.where('shiftId', isEqualTo: shiftId).snapshots().map((snap) {
      return snap.docs
          .map((doc) => Order.fromJson(doc.data(), id: doc.id))
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    });
  }

  @override
  Stream<List<Order>> watchOrdersSince(DateTime since) {
    return _orders
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .snapshots()
        .map((snap) {
          return snap.docs
              .map((doc) => Order.fromJson(doc.data(), id: doc.id))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        });
  }

  @override
  Future<Order> placeOrder(OrderDraft draft) async {
    if (draft.items.isEmpty) {
      throw const AppFailure('Cannot place an empty order.');
    }
    final sequence =
        math.max(draft.baseSequence, _lastSequence[draft.shiftId] ?? 0) + 1;
    _lastSequence[draft.shiftId] = sequence;
    final doc = _orders.doc();
    final order = Order(
      id: doc.id,
      orderNumber: sequence,
      shiftId: draft.shiftId,
      createdAt: DateTime.now(),
      items: draft.items,
      paymentMethod: draft.paymentMethod,
      status: OrderStatus.newOrder,
      notes: draft.notes,
      createdBy: draft.createdBy,
      createdByName: draft.createdByName,
      source: OrderSources.pos,
      subtotal: draft.itemsTotal,
      total: draft.itemsTotal,
    );
    await doc.set(_orderToFirestore(order));
    await _shifts.recordOrderPlaced(draft.shiftId, sequence);
    return order;
  }

  @override
  Future<void> acceptOrder(Order order) => _advance(order, OrderStatus.inProgress);

  @override
  Future<void> markOrderReady(Order order) => _advance(order, OrderStatus.ready);

  @override
  Future<void> collectOrder(Order order) =>
      _advance(order, OrderStatus.collected);

  Future<void> _advance(Order order, OrderStatus target) async {
    final now = DateTime.now();
    final update = switch (target) {
      OrderStatus.inProgress => {
        'status': OrderStatus.inProgress.name,
        'acceptedAt': Timestamp.fromDate(now),
      },
      OrderStatus.ready => {
        'status': OrderStatus.ready.name,
        'readyAt': Timestamp.fromDate(now),
      },
      OrderStatus.collected => {
        'status': OrderStatus.collected.name,
        'collectedAt': Timestamp.fromDate(now),
      },
      OrderStatus.newOrder => throw const AppFailure('Invalid status change.'),
    };
    await _orders.doc(order.id).update(update);
    await _shifts.touchActivity(order.shiftId);
  }

  @override
  Future<int> importOrders(List<OrderDraft> drafts) async {
    if (drafts.isEmpty) return 0;
    final now = DateTime.now();
    var batch = _firestore.batch();
    var inBatch = 0;
    var count = 0;
    for (final draft in drafts) {
      final at = draft.importedAt ?? now;
      final total = draft.importedTotal ?? draft.itemsTotal;
      final doc = _orders.doc();
      final order = Order(
        id: doc.id,
        orderNumber: 0,
        shiftId: draft.shiftId,
        createdAt: at,
        items: draft.items,
        paymentMethod: draft.paymentMethod,
        status: OrderStatus.collected,
        notes: draft.notes,
        createdBy: draft.createdBy,
        createdByName: draft.createdByName,
        source: OrderSources.import,
        collectedAt: at,
        subtotal: total,
        total: total,
      );
      batch.set(doc, _orderToFirestore(order));
      inBatch++;
      count++;
      if (inBatch >= 400) {
        await batch.commit();
        batch = _firestore.batch();
        inBatch = 0;
      }
    }
    if (inBatch > 0) await batch.commit();
    return count;
  }
}
