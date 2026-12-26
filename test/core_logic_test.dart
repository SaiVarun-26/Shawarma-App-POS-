import 'package:flutter_test/flutter_test.dart';
import 'package:shawarma_pos/features/analytics/domain/analytics.dart';
import 'package:shawarma_pos/features/analytics/domain/period_report.dart';
import 'package:shawarma_pos/features/analytics/services/sales_import_service.dart';
import 'package:shawarma_pos/features/menu/domain/menu_item.dart';
import 'package:shawarma_pos/features/orders/domain/order.dart';
import 'package:shawarma_pos/features/shift/domain/shift.dart';
import 'package:shawarma_pos/features/shift/domain/shift_repository.dart';

Order _order({
  required String id,
  required OrderStatus status,
  required PaymentMethod payment,
  required DateTime at,
  String shiftId = 'shift_1',
  String source = OrderSources.pos,
  String name = 'Chicken Shawarma Roll',
  MenuCategory category = MenuCategory.rolls,
  double unitPrice = 100,
  int quantity = 1,
}) {
  final total = unitPrice * quantity;
  return Order(
    id: id,
    orderNumber: 1,
    shiftId: shiftId,
    createdAt: at,
    items: [
      OrderItem(
        menuItemId: 'item',
        name: name,
        category: category,
        variantLabel: 'Regular',
        unitPrice: unitPrice,
        quantity: quantity,
      ),
    ],
    paymentMethod: payment,
    status: status,
    source: source,
    collectedAt: status == OrderStatus.collected ? at : null,
    subtotal: total,
    total: total,
  );
}

void main() {
  final now = DateTime(2026, 12, 26, 15, 0);

  group('AnalyticsCalculator', () {
    test('counts revenue only from collected orders and splits payments', () {
      final shift = Shift(
        id: 'shift_1',
        openedAt: DateTime(2026, 12, 26, 10, 0),
        openedBy: 'owner',
        openedByName: 'Owner',
        lastActivityAt: DateTime(2026, 12, 26, 14, 0),
        orderSequence: 3,
      );
      final orders = [
        _order(
          id: '1',
          status: OrderStatus.collected,
          payment: PaymentMethod.cash,
          at: DateTime(2026, 12, 26, 12, 15),
          quantity: 2,
        ),
        _order(
          id: '2',
          status: OrderStatus.collected,
          payment: PaymentMethod.upi,
          at: DateTime(2026, 12, 26, 13, 30),
          name: 'Chicken Shawarma Plate',
          category: MenuCategory.plates,
          unitPrice: 200,
        ),
        _order(
          id: '3',
          status: OrderStatus.newOrder,
          payment: PaymentMethod.cash,
          at: DateTime(2026, 12, 26, 14, 45),
          unitPrice: 90,
          name: 'French Fries',
          category: MenuCategory.quickBites,
        ),
      ];

      final analytics = AnalyticsCalculator.forShift(
        orders: orders,
        shift: shift,
        now: now,
      );

      expect(analytics.revenue, 400);
      expect(analytics.ordersCount, 3);
      expect(analytics.completedCount, 2);
      expect(analytics.pendingCount, 1);
      expect(analytics.cashRevenue, 200);
      expect(analytics.upiRevenue, 200);
      expect(analytics.cashPercent, 50);
      expect(analytics.upiPercent, 50);
      expect(analytics.averageOrderValue, 200);
      expect(analytics.shawarmasSold, 3);
      expect(analytics.shiftDuration, const Duration(hours: 5));
      expect(analytics.hourlyOrders[14], 1);
      expect(analytics.categorySales.first.label, 'Rolls');
      expect(analytics.bestSellers.first.name, 'Chicken Shawarma Roll');
      expect(analytics.bestSellers.first.quantity, 2);
    });

    test('returns zeros without collected orders', () {
      final orders = [
        _order(
          id: '1',
          status: OrderStatus.inProgress,
          payment: PaymentMethod.upi,
          at: now,
        ),
      ];
      final analytics = AnalyticsCalculator.forShift(
        orders: orders,
        shift: null,
        now: now,
      );
      expect(analytics.revenue, 0);
      expect(analytics.cashPercent, 0);
      expect(analytics.averageOrderValue, 0);
      expect(analytics.pendingCount, 1);
    });
  });

  group('PeriodReportCalculator', () {
    test('includes only collected orders inside the period', () {
      final orders = [
        _order(
          id: 'today',
          status: OrderStatus.collected,
          payment: PaymentMethod.cash,
          at: DateTime(2026, 12, 26, 11, 0),
        ),
        _order(
          id: 'three-days-ago',
          status: OrderStatus.collected,
          payment: PaymentMethod.upi,
          at: DateTime(2026, 12, 23, 19, 0),
          unitPrice: 250,
        ),
        _order(
          id: 'last-month',
          status: OrderStatus.collected,
          payment: PaymentMethod.upi,
          at: DateTime(2026, 11, 1, 19, 0),
          unitPrice: 500,
        ),
        _order(
          id: 'pending-today',
          status: OrderStatus.ready,
          payment: PaymentMethod.cash,
          at: DateTime(2026, 12, 26, 12, 0),
          unitPrice: 300,
        ),
      ];

      final daily = PeriodReportCalculator.compute(
        orders: orders,
        period: ReportPeriod.daily,
        now: now,
      );
      expect(daily.revenue, 100);
      expect(daily.ordersCount, 1);
      expect(daily.dailyBreakdown.length, 1);

      final weekly = PeriodReportCalculator.compute(
        orders: orders,
        period: ReportPeriod.weekly,
        now: now,
      );
      expect(weekly.revenue, 350);
      expect(weekly.ordersCount, 2);
      expect(weekly.cashRevenue, 100);
      expect(weekly.upiRevenue, 250);
      expect(weekly.dailyBreakdown.length, 7);

      final monthly = PeriodReportCalculator.compute(
        orders: orders,
        period: ReportPeriod.monthly,
        now: now,
      );
      expect(monthly.revenue, 350);
      expect(monthly.ordersCount, 2);
      expect(monthly.peakHour, 11);
    });
  });

  group('ShiftRules', () {
    Shift openShift({required Duration sinceActivity}) {
      return Shift(
        id: 'shift',
        openedAt: now.subtract(const Duration(hours: 20)),
        openedBy: 'owner',
        openedByName: 'Owner',
        lastActivityAt: now.subtract(sinceActivity),
      );
    }

    test('detects long inactivity on an open shift', () {
      expect(
        ShiftRules.isStale(
          openShift(sinceActivity: const Duration(hours: 13)),
          now: now,
          threshold: const Duration(hours: 12),
        ),
        isTrue,
      );
    });

    test('does not flag an active shift or a closed shift', () {
      expect(
        ShiftRules.isStale(
          openShift(sinceActivity: const Duration(hours: 2)),
          now: now,
          threshold: const Duration(hours: 12),
        ),
        isFalse,
      );
      final closed = openShift(
        sinceActivity: const Duration(hours: 30),
      ).copyWith(status: ShiftStatus.closed, closedAt: now);
      expect(
        ShiftRules.isStale(
          closed,
          now: now,
          threshold: const Duration(hours: 12),
        ),
        isFalse,
      );
    });
  });

  group('SalesImportService', () {
    test('groups CSV rows with the same order_ref into one sale', () {
      const csv = 'date,order_ref,item,category,variant,quantity,unit_price,total,payment_method,note\n'
          '2026-12-26 13:05,A-1001,Chicken Shawarma Roll,Rolls,Regular,2,129,258,UPI,No onion\n'
          '2026-12-26 13:05,A-1001,French Fries,Quick Bites,Regular,1,89,89,UPI,\n'
          '2026-12-26 14:10,B-1002,Paneer Shawarma Plate,Plates,Jumbo,1,259,259,cash,\n';

      final sales = SalesImportService.parseCsv(csv);
      expect(sales.length, 2);

      final first = sales.first;
      expect(first.reference, 'A-1001');
      expect(first.paymentMethod, PaymentMethod.upi);
      expect(first.declaredTotal, 347);
      expect(first.lines.length, 2);
      expect(first.lines.first.name, 'Chicken Shawarma Roll');
      expect(first.lines.first.category, MenuCategory.rolls);
      expect(first.lines.first.quantity, 2);
      expect(first.lines.first.note, 'No onion');
      expect(first.timestamp, DateTime(2026, 12, 26, 13, 5));

      final second = sales.last;
      expect(second.paymentMethod, PaymentMethod.cash);
      expect(second.lines.single.category, MenuCategory.plates);
      expect(second.declaredTotal, 259);
    });

    test('rejects a file without an item column', () {
      expect(
        () => SalesImportService.parseCsv('date,price\n2026-12-26,100\n'),
        throwsA(isA<Exception>()),
      );
    });

    test('builds a parseable CSV template', () {
      final sales = SalesImportService.parseCsv(SalesImportService.csvTemplate());
      expect(sales.length, 1);
      expect(sales.single.lines.length, 2);
      expect(sales.single.paymentMethod, PaymentMethod.upi);
    });
  });
}
