import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/mode_chip.dart';
import '../../auth/presentation/widgets/account_menu.dart';
import '../../cart/domain/cart.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../menu/domain/menu_item.dart';
import '../../menu/presentation/menu_providers.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/domain/shift.dart';
import '../../shift/presentation/shift_providers.dart';
import 'widgets/cart_panel.dart';
import 'widgets/category_bar.dart';
import 'widgets/product_card.dart';

/// Cashier ordering screen. The app opens here directly for a Cashier.
///
/// Phone layout (one-handed use):
/// - compact app bar with shop status, live Orders button and account menu
/// - sticky category chips, two-column product grid
/// - floating "View cart" pill that appears only when the cart has items
/// - cart, payment choice and PLACE ORDER inside a bottom sheet
/// Wide screens keep the side cart panel.
class PosScreen extends ConsumerWidget {
  const PosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final activeOrders = ref.watch(activeOrdersProvider).length;
    final settings = ref.watch(businessSettingsValueProvider);
    final phone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            AppLogo(size: phone ? 28 : 32),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    settings.restaurantName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const Text(
                    'Point of Sale',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!phone) ...[
            const BackendModeChip(),
            const SizedBox(width: AppSpacing.sm),
            _ShiftIndicator(shift: shift, compact: false),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                side: const BorderSide(color: AppColors.borderStrong),
              ),
              onPressed: () => context.push('/pos/orders'),
              icon: Badge(
                isLabelVisible: activeOrders > 0,
                label: Text('$activeOrders'),
                child: const Icon(Icons.receipt_long_outlined, size: 18),
              ),
              label: const Text('Orders'),
            ),
          ] else ...[
            _ShiftIndicator(shift: shift, compact: true),
            IconButton(
              tooltip: 'Orders',
              onPressed: () => context.push('/pos/orders'),
              icon: Badge(
                isLabelVisible: activeOrders > 0,
                label: Text('$activeOrders'),
                child: const Icon(Icons.receipt_long_outlined, size: 22),
              ),
            ),
          ],
          AccountMenu(compact: phone),
          if (!phone) const SizedBox(width: AppSpacing.sm),
        ],
        bottom: appBarDivider(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1080;
          if (wide) {
            return Row(
              children: [
                Expanded(child: _MenuArea(shift: shift, floatingCart: false)),
                const VerticalDivider(width: 1),
                const SizedBox(width: 400, child: CartPanel()),
              ],
            );
          }
          return _MenuArea(shift: shift, floatingCart: true);
        },
      ),
    );
  }
}

/// Opens the cart as a tall bottom sheet (phone layout).
void _openCartSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.9,
        child: CartPanel(
          compact: true,
          onClose: () => Navigator.of(sheetContext).pop(),
        ),
      ),
    ),
  );
}

class _ShiftIndicator extends StatelessWidget {
  const _ShiftIndicator({required this.shift, required this.compact});

  final Shift? shift;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (shift == null) {
      return StatusBadge(
        label: compact ? 'Closed' : 'Shop closed',
        foreground: AppColors.red,
        background: AppColors.redSoft,
      );
    }
    return StatusBadge(
      label: compact ? 'Open' : 'Shift open',
      foreground: AppColors.green,
      background: AppColors.greenSoft,
      icon: compact ? null : Icons.storefront_outlined,
    );
  }
}

class _MenuArea extends ConsumerWidget {
  const _MenuArea({required this.shift, required this.floatingCart});

  final Shift? shift;
  final bool floatingCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    final showFloatingCart = floatingCart && !cart.isEmpty;

    return Stack(
      children: [
        Column(
          children: [
            const CategoryBar(),
            if (shift == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: NoticeBox(
                  icon: Icons.lock_outline,
                  message:
                      'The shop is closed. Ask the owner to open the shop to start taking orders.',
                  foreground: AppColors.amber,
                  background: AppColors.amberSoft,
                  border: Color(0xFFFDE68A),
                ),
              ),
            Expanded(
              child: _ProductGrid(
                enabled: shift != null,
                bottomInset: showFloatingCart ? 88 : 0,
              ),
            ),
          ],
        ),
        if (floatingCart)
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.md,
            child: SafeArea(
              top: false,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.6),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: cart.isEmpty
                    ? const SizedBox.shrink(key: ValueKey('cart-hidden'))
                    : _FloatingCartButton(
                        key: const ValueKey('cart-visible'),
                        cart: cart,
                        onTap: () => _openCartSheet(context),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProductGrid extends ConsumerWidget {
  const _ProductGrid({required this.enabled, this.bottomInset = 0});

  final bool enabled;
  final double bottomInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(activeCategoryProvider);
    final items = category == null
        ? const <MenuItem>[]
        : ref.watch(menuByCategoryProvider(category));
    final menuAsync = ref.watch(menuProvider);

    if (menuAsync.isLoading && !menuAsync.hasValue) {
      return const AppLoading();
    }
    if (menuAsync.hasError && !menuAsync.hasValue) {
      return AppErrorView(
        message: 'Could not load the menu.',
        onRetry: () => ref.invalidate(menuProvider),
      );
    }
    final Widget content;
    if (category == null || items.isEmpty) {
      content = EmptyState(
        key: const ValueKey('menu-empty'),
        icon: Icons.restaurant_menu,
        title: category == null
            ? 'The menu is empty'
            : 'No items in $category',
        message: 'Add items or turn on availability in Menu Management (Owner).',
      );
    } else {
      content = LayoutBuilder(
        key: ValueKey('menu-$category'),
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width < 600
              ? 2
              : width < 900
              ? 3
              : width < 1200
              ? 4
              : 5;
          final phone = width < 600;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              12,
              AppSpacing.md,
              AppSpacing.md + bottomInset,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: phone ? 132 : 148,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) =>
                ProductCard(item: items[index], enabled: enabled),
          );
        },
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.02, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [...previous, ?current],
      ),
      child: content,
    );
  }
}

/// Floating pill above the grid. Built only while the cart has items, so it
/// never covers the menu when the cart is empty.
class _FloatingCartButton extends StatelessWidget {
  const _FloatingCartButton({
    super.key,
    required this.cart,
    required this.onTap,
  });

  final CartState cart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        onPressed: onTap,
        child: Row(
          children: [
            const Icon(Icons.shopping_bag_outlined, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '${cart.itemCount} ${cart.itemCount == 1 ? 'item' : 'items'} · ${formatMoney(cart.grandTotal)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text(
              'View Cart',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
