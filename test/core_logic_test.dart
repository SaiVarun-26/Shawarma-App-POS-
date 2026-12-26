import 'package:flutter_test/flutter_test.dart';
import 'package:shawarma_pos/features/analytics/domain/analytics.dart';
import 'package:shawarma_pos/features/analytics/domain/period_report.dart';
import 'package:shawarma_pos/features/analytics/services/sales_import_service.dart';
import 'package:shawarma_pos/core/data/local_store.dart';
import 'package:shawarma_pos/features/menu/data/menu_repositories.dart';
import 'package:shawarma_pos/features/menu/domain/menu_item.dart';
import 'package:shawarma_pos/features/menu/domain/menu_seed.dart';
import 'package:shawarma_pos/features/orders/domain/order.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shawarma_pos/features/shift/domain/shift.dart';
import 'package:shawarma_pos/features/shift/domain/shift_repository.dart';

Order _order({
  required String id,
  required OrderStatus status,
  required PaymentMethod payment,
  required DateTime at,
  String shiftId = 'shift_1',
  String source = OrderSources.pos,
  String name = "Craver's Special",
  String category = 'Rolls',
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
          name: 'Arabian Plate',
          category: 'Plates',
          unitPrice: 200,
        ),
        _order(
          id: '3',
          status: OrderStatus.newOrder,
          payment: PaymentMethod.cash,
          at: DateTime(2026, 12, 26, 14, 45),
          unitPrice: 90,
          name: 'Cone Shawarma',
          category: 'Quick Bites',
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
      expect(analytics.bestSellers.first.name, "Craver's Special");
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

  group('Menu seed', () {
    test('contains the exact 54-product menu with variants and prices', () {
      final menu = buildSeedMenu();
      expect(menu.length, 54);
      final counts = <String, int>{};
      for (final item in menu) {
        counts[item.category] = (counts[item.category] ?? 0) + 1;
      }
      expect(counts, {
        'Rolls': 16,
        'Plates': 16,
        'Grills': 3,
        'Tandoori': 3,
        'BBQ': 3,
        'Kebabs': 3,
        'Special Combos': 3,
        'Quick Bites': 3,
        'Mojitos': 4,
      });
      // Unique ids and unique display order positions.
      expect(menu.map((item) => item.id).toSet().length, 54);
      expect(menu.map((item) => item.displayOrder).toSet().length, 54);

      MenuItem find(String category, String name) => menu.firstWhere(
        (item) => item.category == category && item.name == name,
      );
      List<(String, double)> variants(String category, String name) => [
        for (final variant in find(category, name).variants)
          (variant.variantName, variant.price),
      ];

      // Rolls: two variants.
      for (final item in menu.where((i) => i.category == 'Rolls')) {
        expect(item.variants.map((v) => v.variantName).toList(), [
          'Regular Roll',
          'Full Meat Roll',
        ]);
      }
      expect(variants('Rolls', "Craver's Special"), [
        ('Regular Roll', 150),
        ('Full Meat Roll', 180),
      ]);
      expect(variants('Rolls', 'Arabian'), [('Regular Roll', 100), ('Full Meat Roll', 120)]);
      expect(variants('Rolls', 'Chipotle Southwest'), [
        ('Regular Roll', 140),
        ('Full Meat Roll', 160),
      ]);

      // Plates: four variants.
      for (final item in menu.where((i) => i.category == 'Plates')) {
        expect(item.variants.map((v) => v.variantName).toList(), [
          'Regular Plate',
          'Full Meat Plate',
          'Jumbo Regular Plate',
          'Jumbo Full Meat Plate',
        ]);
      }
      expect(variants('Plates', "Craver's Special"), [
        ('Regular Plate', 220),
        ('Full Meat Plate', 260),
        ('Jumbo Regular Plate', 260),
        ('Jumbo Full Meat Plate', 300),
      ]);
      expect(variants('Plates', 'BBQ'), [
        ('Regular Plate', 180),
        ('Full Meat Plate', 210),
        ('Jumbo Regular Plate', 220),
        ('Jumbo Full Meat Plate', 250),
      ]);

      // Grills, Tandoori, BBQ: Quarter / Half / Full.
      for (final category in ['Grills', 'Tandoori', 'BBQ']) {
        for (final item in menu.where((i) => i.category == category)) {
          expect(item.variants.map((v) => v.variantName).toList(), [
            'Quarter',
            'Half',
            'Full',
          ]);
        }
      }
      expect(variants('Grills', 'Craver Spl Grill'), [
        ('Quarter', 170),
        ('Half', 280),
        ('Full', 480),
      ]);
      expect(variants('Tandoori', 'Regular Tandoori'), [
        ('Quarter', 140),
        ('Half', 250),
        ('Full', 450),
      ]);
      expect(variants('BBQ', 'Craver Special BBQ'), [
        ('Quarter', 160),
        ('Half', 270),
        ('Full', 470),
      ]);

      // Single-variant products add with one tap.
      for (final category in ['Kebabs', 'Special Combos', 'Quick Bites', 'Mojitos']) {
        for (final item in menu.where((i) => i.category == category)) {
          expect(item.variants.length, 1, reason: '${item.name} needs one variant');
        }
      }
      expect(find('Kebabs', 'Hariyali Kebab').variants.single.price, 100);
      expect(find('Special Combos', 'Grill & Shawarma (¼ Grill + Regular Roll)').variants.single.price, 220);
      expect(find('Special Combos', 'Tandoori & Shawarma (¼ Tandoori + Regular Roll)').variants.single.price, 210);
      expect(find('Quick Bites', 'Shawarma Loaded Nachos').variants.single.price, 150);
      expect(find('Quick Bites', "Lay's Shawarma").variants.single.price, 50);
      expect(find('Mojitos', 'Blue Lagoon').variants.single.price, 50);

      // Firestore document shape.
      final json = find('Rolls', 'Arabian').toJson();
      expect(json.keys.toSet(), {
        'id',
        'category',
        'name',
        'description',
        'imageUrl',
        'available',
        'displayOrder',
        'variants',
      });
      final variantJson = (json['variants'] as List).first as Map<String, dynamic>;
      expect(variantJson.keys.toSet(), {'variantName', 'price'});
    });

    test('replaces an old placeholder menu once and keeps owner edits', () async {
      SharedPreferences.setMockInitialValues({
        StoreKeys.menu: '[{"id":"rolls-old","name":"Old Roll","category":"rolls","variants":[{"id":"v","label":"Regular","price":99}]}]',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = LocalStore(prefs);
      final repo = LocalMenuRepository(store);

      await repo.ensureSeeded(buildSeedMenu(), version: menuSeedVersion);
      final rows = store.readList(StoreKeys.menu);
      expect(rows.length, 54);
      expect(rows.any((row) => row['id'] == 'rolls-old'), isFalse);
      expect(rows.any((row) => row['category'] == 'Rolls' && row['name'] == 'Arabian'), isTrue);

      // Owner edits a price; the next seed run must not overwrite it.
      final arabian = MenuItem.fromJson(
        rows.firstWhere((row) => row['id'] == 'rolls-arabian'),
      );
      await repo.upsertItem(
        arabian.copyWith(
          variants: const [
            MenuVariant(variantName: 'Regular Roll', price: 110),
            MenuVariant(variantName: 'Full Meat Roll', price: 130),
          ],
        ),
      );
      await repo.ensureSeeded(buildSeedMenu(), version: menuSeedVersion);
      final after = store.readList(StoreKeys.menu);
      expect(after.length, 54);
      final saved = MenuItem.fromJson(
        after.firstWhere((row) => row['id'] == 'rolls-arabian'),
      );
      expect(saved.variants.first.price, 110);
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
          "2026-12-26 13:05,A-1001,Craver's Special,Rolls,Regular Roll,2,150,300,UPI,No onion\n"
          '2026-12-26 13:05,A-1001,Cone Shawarma,Quick Bites,Regular,1,50,50,UPI,\n'
          '2026-12-26 14:10,B-1002,Arabian,Plates,Jumbo Regular Plate,1,210,210,cash,\n';

      final sales = SalesImportService.parseCsv(csv);
      expect(sales.length, 2);

      final first = sales.first;
      expect(first.reference, 'A-1001');
      expect(first.paymentMethod, PaymentMethod.upi);
      expect(first.declaredTotal, 350);
      expect(first.lines.length, 2);
      expect(first.lines.first.name, "Craver's Special");
      expect(first.lines.first.category, 'Rolls');
      expect(first.lines.first.quantity, 2);
      expect(first.lines.first.note, 'No onion');
      expect(first.timestamp, DateTime(2026, 12, 26, 13, 5));

      final second = sales.last;
      expect(second.paymentMethod, PaymentMethod.cash);
      expect(second.lines.single.category, 'Plates');
      expect(second.declaredTotal, 210);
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
