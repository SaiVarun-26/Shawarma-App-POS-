import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/mode_chip.dart';
import '../../auth/presentation/widgets/account_menu.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/presentation/shift_providers.dart';
import 'widgets/kitchen_order_card.dart';

/// Kitchen Display System with three fixed sections:
/// NEW ORDERS (red), IN PROGRESS (amber) and READY (green).
class KitchenScreen extends ConsumerStatefulWidget {
  const KitchenScreen({super.key});

  @override
  ConsumerState<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends ConsumerState<KitchenScreen> {
  final Set<String> _seenOrderIds = {};
  bool _armed = false;

  @override
  void initState() {
    super.initState();
    // Orders already on the board when the screen opens are not "new arrivals".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _seenOrderIds.addAll(
        ref.read(activeOrdersProvider).map((order) => order.id),
      );
      _armed = true;
    });
  }

  void _onOrdersChanged(List<Order> orders) {
    final arrivals = orders.where(
      (order) =>
          order.status == OrderStatus.newOrder &&
          !_seenOrderIds.contains(order.id),
    );
    final hasArrival = arrivals.isNotEmpty;
    for (final order in orders) {
      _seenOrderIds.add(order.id);
    }
    if (hasArrival && _armed) {
      ref.read(notificationServiceProvider).alertNewOrder();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeOrdersProvider, (previous, next) => _onOrdersChanged(next));
    final orders = ref.watch(activeOrdersProvider);
    final shift = ref.watch(activeShiftProvider).value;

    final newOrders = orders
        .where((order) => order.status == OrderStatus.newOrder)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final inProgress = orders
        .where((order) => order.status == OrderStatus.inProgress)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final ready = orders
        .where((order) => order.status == OrderStatus.ready)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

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
                  ref.watch(businessSettingsValueProvider).restaurantName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
                const Text(
                  'Kitchen Display',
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
          StatusBadge(
            label: shift == null ? 'Shop closed' : 'Shift open',
            foreground: shift == null ? AppColors.red : AppColors.green,
            background: shift == null ? AppColors.redSoft : AppColors.greenSoft,
          ),
          const SizedBox(width: AppSpacing.sm),
          const AccountMenu(),
          const SizedBox(width: AppSpacing.sm),
        ],
        bottom: appBarDivider(),
      ),
      body: shift == null && orders.isEmpty
          ? const EmptyState(
              icon: Icons.soup_kitchen_outlined,
              title: 'Kitchen is idle',
              message:
                  'The shop is closed. New orders appear here as soon as the owner opens the shop.',
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _KitchenColumn(
                    title: 'NEW ORDERS',
                    headerColor: AppColors.red,
                    orders: newOrders,
                    emptyText: 'No new orders',
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _KitchenColumn(
                    title: 'IN PROGRESS',
                    headerColor: AppColors.amber,
                    orders: inProgress,
                    emptyText: 'Nothing on the grill',
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _KitchenColumn(
                    title: 'READY',
                    headerColor: AppColors.green,
                    orders: ready,
                    emptyText: 'No ready orders',
                  ),
                ),
              ],
            ),
    );
  }
}

class _KitchenColumn extends StatelessWidget {
  const _KitchenColumn({
    required this.title,
    required this.headerColor,
    required this.orders,
    required this.emptyText,
  });

  final String title;
  final Color headerColor;
  final List<Order> orders;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: headerColor,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${orders.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: orders.isEmpty
                ? Center(
                    child: Text(
                      emptyText,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkFaint,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return Padding(
                        key: ValueKey('slot-${order.id}'),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _InsertFadeSlide(
                          key: ValueKey(order.id),
                          child: KitchenOrderCard(order: order),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Short fade + slide for newly inserted cards (240 ms).
class _InsertFadeSlide extends StatefulWidget {
  const _InsertFadeSlide({super.key, required this.child});

  final Widget child;

  @override
  State<_InsertFadeSlide> createState() => _InsertFadeSlideState();
}

class _InsertFadeSlideState extends State<_InsertFadeSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}
