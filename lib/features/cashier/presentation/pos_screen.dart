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
class PosScreen extends ConsumerWidget {
  const PosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final activeOrders = ref.watch(activeOrdersProvider).length;
    final settings = ref.watch(businessSettingsValueProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppLogo(size: 32),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  settings.restaurantName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
                const Text(
                  'Point of Sale',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const BackendModeChip(),
          const SizedBox(width: AppSpacing.sm),
          _ShiftIndicator(shift: shift),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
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
          const SizedBox(width: AppSpacing.sm),
          const AccountMenu(),
          const SizedBox(width: AppSpacing.sm),
        ],
        bottom: appBarDivider(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1080;
          if (wide) {
            return Row(
              children: [
                Expanded(child: _MenuArea(shift: shift)),
                const VerticalDivider(width: 1),
                const SizedBox(width: 400, child: CartPanel()),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: _MenuArea(shift: shift)),
              const Divider(height: 1),
              _BottomCartBar(onOpen: () => _openCartSheet(context)),
            ],
          );
        },
      ),
    );
  }

  void _openCartSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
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
}

class _ShiftIndicator extends StatelessWidget {
  const _ShiftIndicator({required this.shift});

  final Shift? shift;

  @override
  Widget build(BuildContext context) {
    if (shift == null) {
      return const StatusBadge(
        label: 'Shop closed',
        foreground: AppColors.red,
        background: AppColors.redSoft,
      );
    }
    return const StatusBadge(
      label: 'Shift open',
      foreground: AppColors.green,
      background: AppColors.greenSoft,
      icon: Icons.storefront_outlined,
    );
  }
}

class _MenuArea extends StatelessWidget {
  const _MenuArea({required this.shift});

  final Shift? shift;

  @override
  Widget build(BuildContext context) {
    return Column(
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
        Expanded(child: _ProductGrid(enabled: shift != null)),
      ],
    );
  }
}

class _ProductGrid extends ConsumerWidget {
  const _ProductGrid({required this.enabled});

  final bool enabled;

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
    if (category == null || items.isEmpty) {
      return EmptyState(
        icon: Icons.restaurant_menu,
        title: category == null
            ? 'The menu is empty'
            : 'No items in $category',
        message:
            'Add items or turn on availability in Menu Management (Owner).',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisExtent: 148,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) =>
          ProductCard(item: items[index], enabled: enabled),
    );
  }
}

/// Bottom bar for narrow screens. Always shows the running total.
class _BottomCartBar extends ConsumerWidget {
  const _BottomCartBar({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            12,
            AppSpacing.md,
            12,
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onOpen,
                icon: Badge(
                  isLabelVisible: cart.itemCount > 0,
                  label: Text('${cart.itemCount}'),
                  child: const Icon(Icons.shopping_cart_outlined, size: 19),
                ),
                label: Text(cart.isEmpty ? 'Cart' : 'View cart'),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Grand total',
                      style: TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
                    ),
                    Text(
                      formatMoney(cart.grandTotal),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
