import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shawarma_pos/app/app.dart';
import 'package:shawarma_pos/core/data/local_seed.dart';
import 'package:shawarma_pos/core/data/local_store.dart';
import 'package:shawarma_pos/core/providers/core_providers.dart';
import 'package:shawarma_pos/features/orders/domain/order.dart';

import 'test_fonts.dart';

void main() {
  late LocalStore store;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    store = LocalStore(prefs);
    await LocalSeed.ensure(store);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localStoreProvider.overrideWithValue(store),
          backendModeProvider.overrideWithValue(BackendMode.local),
        ],
        child: const ShawarmaPosApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signIn(
    WidgetTester tester,
    String email,
    String password, {
    bool settle = true,
  }) async {
    await tester.enterText(find.widgetWithText(TextField, 'Email'), email);
    await tester.enterText(find.widgetWithText(TextField, 'Password'), password);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      // Kitchen cards pulse while NEW, so pump fixed frames instead of settling.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }
  }

  Future<void> signOut(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsWidgets);
  }

  /// Kitchen cards pulse while NEW, so pump fixed frames instead of settling.
  Future<void> pumpFrames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets(
    'full order lifecycle: owner opens shop, cashier places order, chef prepares, cashier collects, owner closes shift',
    (tester) async {
      await pumpApp(tester);
      expect(find.text('Sign in'), findsWidgets);

      // Owner opens the shop.
      await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Shop is closed'), findsOneWidget);
      await tester.tap(find.text('Open Shop').first);
      await tester.pumpAndSettle();
      expect(find.text('CURRENT SHIFT REVENUE'), findsOneWidget);
      await signOut(tester);

      // Cashier takes an order with a variant and UPI.
      await signIn(tester, LocalSeed.cashierEmail, LocalSeed.cashierPassword);
      expect(find.text('Point of Sale'), findsOneWidget);
      // Rolls is the default category and shows the seeded menu.
      expect(find.text('Rolls'), findsWidgets);
      await tester.tap(find.text("Craver's Special"));
      await tester.pumpAndSettle();
      expect(find.text('Choose a variant'), findsOneWidget);
      expect(find.text('Regular Roll'), findsOneWidget);
      expect(find.text('Full Meat Roll'), findsOneWidget);
      await tester.tap(find.text('Regular Roll'));
      await tester.pumpAndSettle();
      expect(find.text('Current order'), findsOneWidget);
      expect(find.text('Next #1'), findsOneWidget);
      expect(find.text('₹150'), findsWidgets);
      await tester.tap(find.text('UPI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PLACE ORDER'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sent to kitchen'), findsOneWidget);
      expect(find.text('No items yet'), findsOneWidget);
      expect(find.text('Next #2'), findsOneWidget);

      // Cashier sees the order status.
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Order status'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Preparing'), findsOneWidget);
      expect(find.text("1 x Craver's Special (Regular Roll)"), findsOneWidget);
      await signOut(tester);

      // Chef accepts the order and marks it ready.
      await signIn(
        tester,
        LocalSeed.chefEmail,
        LocalSeed.chefPassword,
        settle: false,
      );
      expect(find.text('Kitchen Display'), findsOneWidget);
      expect(find.text('NEW ORDERS'), findsOneWidget);
      expect(find.text('IN PROGRESS'), findsOneWidget);
      expect(find.text('READY'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Accept order'), findsOneWidget);
      await tester.tap(find.text('Accept order'));
      await pumpFrames(tester);
      expect(find.text('Accept order'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Ready'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Ready'));
      await pumpFrames(tester);
      expect(find.text('Waiting for cashier to collect'), findsOneWidget);
      await signOut(tester);

      // Cashier collects the READY order.
      await signIn(tester, LocalSeed.cashierEmail, LocalSeed.cashierPassword);
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Ready for pickup'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Collected'));
      await tester.pumpAndSettle();
      expect(find.text('No active orders'), findsOneWidget);
      await signOut(tester);

      // Owner sees the collected revenue and closes the shift.
      await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);
      expect(find.text('CURRENT SHIFT REVENUE'), findsOneWidget);
      expect(find.textContaining('₹150'), findsWidgets);
      expect(find.text("1. Craver's Special"), findsOneWidget);
      await tester.tap(find.text('Analytics').first);
      await tester.pumpAndSettle();
      expect(find.text('Peak hours'), findsOneWidget);
      expect(find.text('Category sales'), findsOneWidget);
      expect(find.text('Cash vs UPI'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.text('Best sellers'), findsOneWidget);

      await tester.tap(find.text('Close Shop'));
      await tester.pumpAndSettle();
      expect(find.text('Close shop?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Close shop'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dashboard').first);
      await tester.pumpAndSettle();
      expect(find.text('Shop is closed'), findsOneWidget);
      expect(find.text('Recent closed shifts'), findsOneWidget);

      // Verify the stored records that analytics and reports depend on.
      final orders = store.readList(StoreKeys.orders);
      expect(orders.length, 1);
      expect(orders.first['status'], OrderStatus.collected.name);
      expect(orders.first['paymentMethod'], PaymentMethod.upi.name);
      expect(orders.first['orderNumber'], 1);
      expect(orders.first['total'], 150);
      final storedItems = orders.first['items'] as List;
      expect((storedItems.first as Map)['variantLabel'], 'Regular Roll');
      expect((storedItems.first as Map)['category'], 'Rolls');
      final shifts = store.readList(StoreKeys.shifts);
      expect(shifts.length, 1);
      expect(shifts.first['status'], 'closed');
      final summary = shifts.first['summary'] as Map<String, dynamic>;
      expect(summary['totalRevenue'], 150);
      expect(summary['completedOrders'], 1);

      // Let snackbar timers finish and dispose the app.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets('menu management lets the owner edit an item price and variants', (
    tester,
  ) async {
    await pumpApp(tester);
    await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);

    // The exact 54-product menu is seeded; no placeholder item remains.
    final seeded = store.readList(StoreKeys.menu);
    expect(seeded.length, 54);
    expect(seeded.any((row) => row['name'] == 'Chicken Shawarma Roll'), isFalse);

    await tester.tap(find.text('Menu').first);
    await tester.pumpAndSettle();
    expect(find.text('Menu management'), findsOneWidget);
    expect(find.text('54 items · tap an item to edit its price, variants or category'), findsOneWidget);
    // The first visible item is the Rolls product with display order 1.
    expect(find.text("Craver's Special"), findsOneWidget);
    expect(find.textContaining('Rolls · order 1'), findsWidgets);
    await tester.tap(find.text("Craver's Special"));
    await tester.pumpAndSettle();
    expect(find.text('Edit menu item'), findsOneWidget);
    await tester.tap(find.text('Add variant'));
    await tester.pumpAndSettle();

    // The new variant row is empty. Fill its name and price.
    final nameFields = find.widgetWithText(TextField, 'Variant name');
    final priceFields = find.widgetWithText(TextField, 'Price');
    await tester.enterText(nameFields.last, 'Family Pack');
    await tester.enterText(priceFields.last, '249');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    final saved = store.readList(StoreKeys.menu).firstWhere(
      (row) => row['id'] == 'rolls-cravers-special',
    );
    expect(saved['category'], 'Rolls');
    expect(saved['available'], true);
    expect(saved['displayOrder'], 1);
    expect(saved['description'], isA<String>());
    expect(saved['imageUrl'], isA<String>());
    final variants = saved['variants'] as List;
    expect(variants.length, 3);
    expect((variants.last as Map)['variantName'], 'Family Pack');
    expect((variants.last as Map)['price'], 249);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
