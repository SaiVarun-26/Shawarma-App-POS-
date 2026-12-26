import '../../orders/domain/order.dart';
import 'analytics.dart';

enum ReportPeriod {
  daily,
  weekly,
  monthly;

  String get label => switch (this) {
    ReportPeriod.daily => 'Daily',
    ReportPeriod.weekly => 'Weekly',
    ReportPeriod.monthly => 'Monthly',
  };

  /// Number of calendar days covered, including today.
  int get days => switch (this) {
    ReportPeriod.daily => 1,
    ReportPeriod.weekly => 7,
    ReportPeriod.monthly => 30,
  };
}

class DaySales {
  const DaySales({required this.date, required this.orders, required this.revenue});

  final DateTime date;
  final int orders;
  final double revenue;
}

/// Sales and analytics summary of a daily, weekly or monthly report.
class PeriodReport {
  const PeriodReport({
    required this.period,
    required this.start,
    required this.end,
    required this.revenue,
    required this.ordersCount,
    required this.cashRevenue,
    required this.upiRevenue,
    required this.itemsSold,
    required this.shawarmasSold,
    required this.categorySales,
    required this.bestSellers,
    required this.hourlyOrders,
    required this.dailyBreakdown,
  });

  final ReportPeriod period;
  final DateTime start;
  final DateTime end;
  final double revenue;
  final int ordersCount;
  final double cashRevenue;
  final double upiRevenue;
  final int itemsSold;
  final int shawarmasSold;
  final List<CategorySale> categorySales;
  final List<ItemSale> bestSellers;

  /// Completed order count per hour of day (0-23).
  final List<int> hourlyOrders;
  final List<DaySales> dailyBreakdown;

  double get averageOrderValue =>
      ordersCount == 0 ? 0 : revenue / ordersCount;

  double get cashPercent => revenue <= 0 ? 0 : cashRevenue / revenue * 100;

  double get upiPercent => revenue <= 0 ? 0 : upiRevenue / revenue * 100;

  /// Hour with the most completed orders, or null when there are no orders.
  int? get peakHour {
    int? best;
    for (var hour = 0; hour < hourlyOrders.length; hour++) {
      if (hourlyOrders[hour] == 0) continue;
      if (best == null || hourlyOrders[hour] > hourlyOrders[best]) best = hour;
    }
    return best;
  }
}

abstract final class PeriodReportCalculator {
  static PeriodReport compute({
    required List<Order> orders,
    required ReportPeriod period,
    required DateTime now,
  }) {
    final local = now.toLocal();
    final today = DateTime(local.year, local.month, local.day);
    final start = today.subtract(Duration(days: period.days - 1));
    final end = local;

    final collected = orders
        .where(
          (order) =>
              order.status == OrderStatus.collected &&
              !order.businessTime.toLocal().isBefore(start) &&
              !order.businessTime.toLocal().isAfter(end),
        )
        .toList();

    var revenue = 0.0;
    var cash = 0.0;
    var upi = 0.0;
    var itemsSold = 0;
    var shawarmas = 0;
    final hourly = List<int>.filled(24, 0);
    final categories = <String, _Counter>{};
    final items = <String, _Counter>{};

    for (final order in collected) {
      final time = order.businessTime.toLocal();
      revenue += order.total;
      if (order.paymentMethod == PaymentMethod.cash) {
        cash += order.total;
      } else {
        upi += order.total;
      }
      hourly[time.hour] += 1;
      for (final item in order.items) {
        itemsSold += item.quantity;
        final categoryName = item.category?.trim() ?? '';
        if (AnalyticsCalculator.shawarmaCategories.contains(
          categoryName.toLowerCase(),
        )) {
          shawarmas += item.quantity;
        }
        final categoryLabel = categoryName.isEmpty ? 'Other' : categoryName;
        categories
            .putIfAbsent(categoryLabel, () => _Counter(categoryLabel))
            .add(item.quantity, item.lineTotal);
        items
            .putIfAbsent(item.name, () => _Counter(item.name))
            .add(item.quantity, item.lineTotal);
      }
    }

    final daily = <DaySales>[];
    for (var i = 0; i < period.days; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      final next = DateTime(day.year, day.month, day.day + 1);
      var dayRevenue = 0.0;
      var dayOrders = 0;
      for (final order in collected) {
        final time = order.businessTime.toLocal();
        if (!time.isBefore(day) && time.isBefore(next)) {
          dayOrders++;
          dayRevenue += order.total;
        }
      }
      daily.add(DaySales(date: day, orders: dayOrders, revenue: dayRevenue));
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

    return PeriodReport(
      period: period,
      start: start,
      end: end,
      revenue: revenue,
      ordersCount: collected.length,
      cashRevenue: cash,
      upiRevenue: upi,
      itemsSold: itemsSold,
      shawarmasSold: shawarmas,
      categorySales: categorySales,
      bestSellers: bestSellers.take(10).toList(),
      hourlyOrders: hourly,
      dailyBreakdown: daily,
    );
  }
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
