# Shawarma Craver POS & Kitchen Display

Restaurant point of sale, kitchen display and owner analytics for a shawarma restaurant.

Tech stack: Flutter (Material 3), Riverpod, GoRouter, Firebase Authentication, Cloud Firestore (offline persistence), Firebase Cloud Messaging, SharedPreferences, plus PDF, CSV, Excel and file picking for reports and imports.

## Run it now (Local Mode)

Local Mode starts automatically when no Firebase project is configured. Data is stored on the device with SharedPreferences, so you can try every role on one device.

```
flutter pub get
flutter run -d chrome       # or -d android / -d windows
```

Demo logins (Local Mode only):

| Role    | Email                        | Password     |
|---------|------------------------------|--------------|
| Owner   | owner@shawarmacraver.com     | owner123     |
| Cashier | cashier@shawarmacraver.com   | cashier123   |
| Chef    | chef@shawarmacraver.com      | chef123      |

## Connect Firebase (production)

1. Create a Firebase project, enable **Email/Password** Authentication and create a **Cloud Firestore** database.
2. From the project root run `flutterfire configure` and pick the platforms you need. It overwrites `lib/firebase_options.dart` with real values. Enable the Email/Password provider and, for Android, add the generated `google-services.json` as FlutterFire instructs.
3. Deploy the security rules: `firebase deploy --only firestore:rules`.
4. Start the app. On the first run the login screen shows **Create owner account**. This creates the first Owner and marks the project as configured. Add Cashier and Chef accounts later from **Staff Management**.
5. Optional push: FCM registers each device, stores its token in `users/{uid}.fcmToken` and subscribes chefs to the topic `kitchen`. Live new-order alerts on the kitchen screen work without any server because the kitchen listens to Firestore directly. Background push needs a sender for topic `kitchen`.

Without `flutterfire configure` you can also pass `--dart-define=FIREBASE_API_KEY=...` and the other values listed in `lib/firebase_options.dart`.

## Roles

- **Owner**: Dashboard, Analytics, Reports (PDF export, import, backup), Menu Management, Staff Management, Settings. Only the Owner can **Open Shop** and **Close Shop**.
- **Cashier**: opens directly into the ordering screen. Takes orders, edits the cart, chooses Cash or UPI, places orders, views order status and marks READY orders **Collected**. No revenue, reports, analytics or settings.
- **Chef**: only the kitchen screen. Accept (NEW → IN PROGRESS), Ready (IN PROGRESS → READY). Cannot edit orders, see money or open settings.

Sessions stay signed in. Disabled accounts are signed out and blocked.

## Business rules

- **Shifts, not midnight.** Every order, payment, counter and analytic belongs to a shift. Opening a shift resets only that shift's numbers. A shift stays open until the Owner closes it.
- **Close Shop** archives the shift summary (`shifts/{id}` and `analytics/{id}`). It is blocked while orders are still active in the kitchen so a kitchen card is never lost.
- **Previous Shift Detected.** A shift that is open with no order activity for the configured inactivity hours (default 12, Settings) shows a prompt to the Owner on the next launch of the Owner account: **Close Previous Shift** or **Continue Previous Shift**.
- **Order numbering.** Sequential per shift: `#1`, `#2`, ... The kitchen shows `#n`, the cashier screen previews the next number.
- **Order lifecycle.** NEW → IN PROGRESS → READY → COLLECTED. Forward-only transitions prevent an order from being prepared twice. **Collected** is the archive step.
- **Analytics.** Revenue, payment split, category sales, best sellers and completed count use collected orders only. Pending orders = NEW + IN PROGRESS + READY. **Shawarmas Sold** counts quantities in Rolls and Plates. Peak hours group placed orders by hour (0–23). Reports cover the calendar period (Daily = today, Weekly = last 7 days, Monthly = last 30 days) by collection time.
- **Import.** CSV, Excel (.xlsx) and JSON (row list or JSON backup) add sales to the current shift as collected orders with source `import`. PDF is not supported. Columns: `date, order_ref, item, category, variant, quantity, unit_price, total, payment_method, note`. Only `item` is required; rows with the same `order_ref` become one order.

## Menu

`lib/features/menu/domain/menu_seed.dart` holds the exact Shawarma Craver menu: **54 products in 9 categories** (Rolls 16, Plates 16, Grills 3, Tandoori 3, BBQ 3, Kebabs 3, Special Combos 3, Quick Bites 3, Mojitos 4). Rolls have Regular Roll / Full Meat Roll, Plates have Regular Plate / Full Meat Plate / Jumbo Regular Plate / Jumbo Full Meat Plate, Grills, Tandoori and BBQ have Quarter / Half / Full, and the rest are single-variant products that add with one tap.

Each document in the Firestore `menu` collection has `id`, `category`, `name`, `description`, `imageUrl`, `available`, `displayOrder` and `variants` (`[{variantName, price}]`). Nothing is hardcoded in the UI: categories, chips, cards, prices and variant sheets are built from the menu data. On sign-in the app compares the seed version with `settings/menuSeed` (in Local Mode a stored version key); when the stored version is lower, the whole `menu` collection is replaced with the current seed (this removed the earlier placeholder menu), and `version` is saved. While the version is current, Owner edits in **Menu Management** (name, description, category, display order, variants and prices, availability, delete, add) are never overwritten.

## Mobile-first UI

The app is designed for Android phones (one-handed use, 390–412 dp wide) and still adapts to tablets and desktops for testing.

- **Cashier (POS)**: compact app bar with shop status, live Orders button and account menu. Sticky category chips, two-column product grid with large ADD buttons, bottom sheet for variants, and a floating "View Cart" pill that appears only when the cart has items. The cart opens as a tall bottom sheet with quantity controls (44 dp), customization, Cash/UPI and the single PLACE ORDER button (56 dp); the sheet closes itself after the order is sent. Products with one variant add immediately.
- **Kitchen**: phones show three large section tabs (NEW ORDERS red, IN PROGRESS amber, READY green) with live counts and fade/slide switching; wide screens keep the three fixed columns. NEW cards still pulse until accepted.
- **Owner**: compact app bar with the Open / Close shop action ("Open" button or lock icon with green dot) and bottom navigation (icons only for the selected tab on narrow phones). KPI cards use a two-column grid; category sales switch to a ranked list on phones; long rows (recent orders, closed shifts) reflow instead of squeezing.
- **Shared**: forms (menu editor, add staff, customization prompt) open as bottom sheets; spacing uses the 8-point grid (16 dp page padding on phones); touch targets are 44–56 dp; animations use Material 3 fades and slides of 200–300 ms (category switch, cart pill, kitchen tab switch, KPI value change).

## Architecture

Clean Architecture with a feature-first layout and the repository pattern:

```
lib/
  core/        theme, providers (DI), local store, errors, formatters, shared widgets
  app/         MaterialApp, GoRouter with role redirects
  features/
    auth/      AppUser, AuthRepository, Local + Firebase implementations, login
    shift/     Shift, ShiftRules, ShiftRepository, Open/Close Shop actions
    menu/      MenuItem/MenuVariant, seed menu, menu repository
    cart/      CartState + CartController (Riverpod Notifier)
    orders/    Order, OrderRepository, order providers and actions
    cashier/   POS ordering screen, cart panel, order status screen
    kitchen/   Kitchen Display: three columns on wide screens, three section tabs on phones
    analytics/ Shift analytics, period reports, PDF service, sales import service
    owner/     OwnerShell, dashboard, analytics, reports, menu, staff, settings
    staff/     Staff repository and actions
    settings/  BusinessSettings repository
    notifications/ NotificationService (sound, vibration, FCM)
```

Every repository is an interface in `domain/` with two implementations in `data/`: `firebase` (Firestore / Firebase Auth) and `local` (device storage). `BackendMode` in `core/providers/core_providers.dart` chooses the implementation at startup. UI depends only on domain interfaces and Riverpod providers.

Firestore collections: `users`, `menu`, `orders`, `shifts`, `analytics`, `settings` (`settings/bootstrap`, `settings/business`, `settings/menuSeed`).

Future features (inventory, receipt printing, loyalty, multi-branch, expenses, online ordering, kitchen printer) fit by adding a new feature folder with its own repository interface and keeping UI behind providers.

## Notes

- PDF reports use the built-in Helvetica font, so amounts are printed as `Rs. 1,250`.
- On phones (and any screen below 1080 px) the cart opens as a bottom sheet from the floating "View Cart" pill. Screens 1080 px and wider still show the side cart panel.
- `flutter test` covers the 54-product menu seed and seed replacement, analytics, period reports, shift rules, CSV import, the wide order lifecycle, menu management, and two phone flows at 390 × 844 and 360 × 740.
