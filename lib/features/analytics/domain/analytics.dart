import '../../menu/domain/menu_item.dart';
import '../../orders/domain/order.dart';
import '../../shift/domain/shift.dart';

class CategorySale {
  const CategorySale({
    required this.label,
    required this.quantity,
    required this.revenue,
  });

  final String label;
  final int quantity;
  final double revenue;
}

class ItemSale {
  const ItemSale({
    required this.name,
    required this.quantity,
    required this.revenue,
  });

  final String name;
  final int quantity;
  final double revenue;
}

/// Analytics of one business shift.
///
/// Revenue, payment split, item counts and completed count include collected
/// (archived) orders only. Orders still in the kitchen count as pending.
class ShiftAnalytics {
  const ShiftAnalytics({
    required this.revenue,
    required this.ordersCount,
    required this.completedCount,
    required this.pendingCount,
    required this.shawarmasSold,
    required this.cashRevenue,
    required this.upiRevenue,
    required this.categorySales,
    required this.bestSellers,
    required this.hourlyOrders,
    required this.shiftDuration,
  });

  final double revenue;
  final int ordersCount;
  final int completedCount;
  final int pendingCount;
  final int shawarmasSold;
  final double cashRevenue;
  final double upiRevenue;
  final List<CategorySale> categorySales;
  final List<ItemSale> bestSellers;

  /// Order count per hour of day (0-23).
  final List<int> hourlyOrders;
  final Duration shiftDuration;

  double get averageOrderValue => completedCount == 0 ? 0 : revenue / completedCount;

  double get cashPercent => revenue <= 0 ? 0 : cashRevenue / revenue * 100;

  double get upiPercent => revenue <= 0 ? 0 : upiRevenue / revenue * 100;

  static const empty = ShiftAnalytics(
    revenue: 0,
    ordersCount: 0,
    completedCount: 0,
    pendingCount: 0,
    shawarmasSold: 0,
    cashRevenue: 0,
    upiRevenue: 0,
    categorySales: [],
    bestSellers: [],
    hourlyOrders: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    shiftDuration: Duration.zero,
  );
}

class _Counter {
  _Counter(this.label);

  final String label;
  int quantity = 0;
  double revenue = 0;

  void add(int qty, double amount) {
    quantity += qty;
    revenue += amount;
  }
}

abstract final class AnalyticsCalculator {
  /// Items in these categories count as "Shawarmas Sold".
  static const Set<MenuCategory> shawarmaCategories = {
    MenuCategory.rolls,
    MenuCategory.plates,
  };

  static ShiftAnalytics forShift({
    required List<Order> orders,
    required Shift? shift,
    required DateTime now,
  }) {
    final collected = orders
        .where((order) => order.status == OrderStatus.collected)
        .toList();
    final pending = orders
        .where((order) => order.status != OrderStatus.collected)
        .length;

    var revenue = 0.0;
    var cash = 0.0;
    var upi = 0.0;
    var shawarmas = 0;
    final hourly = List<int>.filled(24, 0);
    final categories = <String, _Counter>{};
    final items = <String, _Counter>{};

    for (final order in orders) {
      hourly[order.createdAt.toLocal().hour] += 1;
    }

    for (final order in collected) {
      revenue += order.total;
      if (order.paymentMethod == PaymentMethod.cash) {
        cash += order.total;
      } else {
        upi += order.total;
      }
      for (final item in order.items) {
        if (item.category != null &&
            shawarmaCategories.contains(item.category)) {
          shawarmas += item.quantity;
        }
        final categoryLabel = item.category?.label ?? 'Other';
        categories
            .putIfAbsent(categoryLabel, () => _Counter(categoryLabel))
            .add(item.quantity, item.lineTotal);
        items
            .putIfAbsent(item.name, () => _Counter(item.name))
            .add(item.quantity, item.lineTotal);
      }
    }

    final categorySales = categories.values
        .map(
          (c) => CategorySale(
            label: c.label,
            quantity: c.quantity,
            revenue: c.revenue,
          ),
        )
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    final bestSellers = items.values
        .map(
          (c) => ItemSale(name: c.label, quantity: c.quantity, revenue: c.revenue),
        )
        .toList()
      ..sort((a, b) {
        final byQuantity = b.quantity.compareTo(a.quantity);
        return byQuantity != 0 ? byQuantity : b.revenue.compareTo(a.revenue);
      });

    return ShiftAnalytics(
      revenue: revenue,
      ordersCount: orders.length,
      completedCount: collected.length,
      pendingCount: pending,
      shawarmasSold: shawarmas,
      cashRevenue: cash,
      upiRevenue: upi,
      categorySales: categorySales,
      bestSellers: bestSellers.take(10).toList(),
      hourlyOrders: hourly,
      shiftDuration: shift == null ? Duration.zero : shift.durationAt(now),
    );
  }
}
