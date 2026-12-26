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

/// Phone-first checks at a common Android phone size (390 x 844 logical px).
void main() {
  late LocalStore store;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> pumpPhoneApp(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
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
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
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

  Future<void> pumpFrames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets(
    'phone: cashier orders via floating View Cart, chef works the tabs, owner opens and closes',
    (tester) async {
      await pumpPhoneApp(tester);

      // Owner opens the shop from the compact app bar.
      await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);
      expect(find.text('CURRENT SHIFT REVENUE'), findsNothing);
      expect(find.text('Shop is closed'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('CURRENT SHIFT REVENUE'), findsOneWidget);
      await signOut(tester);

      // Cashier: no floating cart on an empty cart.
      await signIn(tester, LocalSeed.cashierEmail, LocalSeed.cashierPassword);
      expect(find.text('Point of Sale'), findsOneWidget);
      expect(find.text('Rolls'), findsWidgets);
      expect(find.text('View Cart'), findsNothing);

      // Rolls -> Craver's Special -> Full Meat Roll.
      expect(find.text("Craver's Special"), findsOneWidget);
      await tester.tap(find.text("Craver's Special"));
      await tester.pumpAndSettle();
      expect(find.text('Choose a variant'), findsOneWidget);
      await tester.tap(find.text('Full Meat Roll'));
      await tester.pumpAndSettle();

      // Floating View Cart appears with count and total.
      expect(find.text('View Cart'), findsOneWidget);
      expect(find.text('1 item · ₹180'), findsOneWidget);

      // Another category is one tap away: Plates shows its own product card.
      await tester.tap(find.text('Plates').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Craver's Special"));
      await tester.pumpAndSettle();
      expect(find.text('Jumbo Full Meat Plate'), findsOneWidget);
      await tester.tap(find.text('Jumbo Regular Plate'));
      await tester.pumpAndSettle();
      expect(find.text('2 items · ₹440'), findsOneWidget);

      // Open the cart sheet, pick UPI and place the order.
      await tester.tap(find.text('View Cart'));
      await tester.pumpAndSettle();
      expect(find.text('Current order'), findsOneWidget);
      expect(find.text('PLACE ORDER'), findsOneWidget);
      await tester.tap(find.text('UPI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PLACE ORDER'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sent to kitchen'), findsOneWidget);
      expect(find.text('Current order'), findsNothing);
      expect(find.text('View Cart'), findsNothing);

      // Live Orders button on the phone app bar.
      await tester.tap(find.byTooltip('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Order status'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text("1 x Craver's Special (Full Meat Roll)"), findsOneWidget);
      expect(find.text("1 x Craver's Special (Jumbo Regular Plate)"), findsOneWidget);
      await signOut(tester);

      // Chef: section tabs with live counts.
      await signIn(
        tester,
        LocalSeed.chefEmail,
        LocalSeed.chefPassword,
        settle: false,
      );
      expect(find.text('Kitchen Display'), findsOneWidget);
      for (final label in ['NEW ORDERS', 'IN PROGRESS', 'READY']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('#1'), findsOneWidget);
      await tester.tap(find.text('Accept order'));
      await pumpFrames(tester);
      expect(find.text('Accept order'), findsNothing);

      // Switch to IN PROGRESS and mark the order ready.
      await tester.tap(find.text('IN PROGRESS'));
      await pumpFrames(tester);
      expect(find.widgetWithText(FilledButton, 'Ready'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Ready'));
      await pumpFrames(tester);
      await tester.tap(find.text('READY'));
      await pumpFrames(tester);
      expect(find.text('Waiting for cashier to collect'), findsOneWidget);
      await signOut(tester);

      // Cashier collects from the ready list.
      await signIn(tester, LocalSeed.cashierEmail, LocalSeed.cashierPassword);
      await tester.tap(find.byTooltip('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Ready for pickup'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Collected'));
      await tester.pumpAndSettle();
      expect(find.text('No active orders'), findsOneWidget);
      await signOut(tester);

      // Owner sees the revenue and closes the shop with the compact lock button.
      await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);
      expect(find.text('CURRENT SHIFT REVENUE'), findsOneWidget);
      expect(find.textContaining('₹440'), findsWidgets);
      await tester.tap(find.byTooltip('Close shop'));
      await tester.pumpAndSettle();
      expect(find.text('Close shop?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Close shop'));
      await tester.pumpAndSettle();
      expect(find.text('Shop is closed'), findsOneWidget);

      // Phone navigation bar reaches every owner area.
      for (final tab in ['Analytics', 'Reports', 'Menu', 'Staff', 'Settings', 'Dashboard']) {
        final item = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        );
        await tester.tap(item);
        await tester.pumpAndSettle();
      }
      expect(find.text('Dashboard'), findsWidgets);

      final orders = store.readList(StoreKeys.orders);
      expect(orders.length, 1);
      expect(orders.first['status'], OrderStatus.collected.name);
      expect(orders.first['paymentMethod'], PaymentMethod.upi.name);
      expect(orders.first['total'], 440);

      await finish(tester);
    },
  );

  testWidgets('phone: owner pages render without overflow on a small phone', (
    tester,
  ) async {
    await pumpPhoneApp(tester, size: const Size(360, 740));
    await signIn(tester, LocalSeed.ownerEmail, LocalSeed.ownerPassword);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Visit every owner tab; LayoutBuilder pages scroll through their content.
    for (final tab in ['Analytics', 'Reports', 'Menu', 'Staff', 'Settings']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Menu management: open the editor sheet on the phone and edit a price.
    await tester.tap(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('Menu')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Menu management'), findsOneWidget);
    await tester.tap(find.text("Craver's Special"));
    await tester.pumpAndSettle();
    expect(find.text('Edit menu item'), findsOneWidget);
    final priceFields = find.widgetWithText(TextField, 'Price');
    await tester.enterText(priceFields.first, '160');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    final saved = store.readList(StoreKeys.menu).firstWhere(
      (row) => row['id'] == 'rolls-cravers-special',
    );
    expect(((saved['variants'] as List).first as Map)['price'], 160);
    expect(tester.takeException(), isNull);

    await finish(tester);
  });
}
