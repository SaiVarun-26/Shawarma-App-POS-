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
///
/// Wide screens show the three sections side by side. On phones the three
/// sections are large tabs at the top (with live counts) and one list below,
/// so every card and action stays thumb-sized.
class KitchenScreen extends ConsumerStatefulWidget {
  const KitchenScreen({super.key});

  @override
  ConsumerState<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends ConsumerState<KitchenScreen> {
  final Set<String> _seenOrderIds = {};
  bool _armed = false;
  OrderStatus _phoneSection = OrderStatus.newOrder;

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
    final settings = ref.watch(businessSettingsValueProvider);
    final phone = MediaQuery.sizeOf(context).width < 700;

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
                    'Kitchen Display',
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
          ],
          StatusBadge(
            label: phone
                ? (shift == null ? 'Closed' : 'Open')
                : (shift == null ? 'Shop closed' : 'Shift open'),
            foreground: shift == null ? AppColors.red : AppColors.green,
            background: shift == null ? AppColors.redSoft : AppColors.greenSoft,
          ),
          AccountMenu(compact: phone),
          if (!phone) const SizedBox(width: AppSpacing.sm),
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
          : LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 820) {
                  return Row(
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
                  );
                }
                final lists = {
                  OrderStatus.newOrder: (newOrders, 'No new orders'),
                  OrderStatus.inProgress: (inProgress, 'Nothing on the grill'),
                  OrderStatus.ready: (ready, 'No ready orders'),
                };
                final current = lists[_phoneSection]!;
                return Column(
                  children: [
                    _KitchenSectionTabs(
                      selected: _phoneSection,
                      newCount: newOrders.length,
                      inProgressCount: inProgress.length,
                      readyCount: ready.length,
                      onSelected: (status) =>
                          setState(() => _phoneSection = status),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.03, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: _KitchenOrderList(
                          key: ValueKey(_phoneSection),
                          orders: current.$1,
                          emptyText: current.$2,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Three large section tabs for phones: red, amber and green.
class _KitchenSectionTabs extends StatelessWidget {
  const _KitchenSectionTabs({
    required this.selected,
    required this.newCount,
    required this.inProgressCount,
    required this.readyCount,
    required this.onSelected,
  });

  final OrderStatus selected;
  final int newCount;
  final int inProgressCount;
  final int readyCount;
  final ValueChanged<OrderStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: _SectionTab(
              label: 'NEW ORDERS',
              count: newCount,
              color: AppColors.red,
              selected: selected == OrderStatus.newOrder,
              pulse: newCount > 0,
              onTap: () => onSelected(OrderStatus.newOrder),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SectionTab(
              label: 'IN PROGRESS',
              count: inProgressCount,
              color: AppColors.amber,
              selected: selected == OrderStatus.inProgress,
              onTap: () => onSelected(OrderStatus.inProgress),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SectionTab(
              label: 'READY',
              count: readyCount,
              color: AppColors.green,
              selected: selected == OrderStatus.ready,
              onTap: () => onSelected(OrderStatus.ready),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
    this.pulse = false,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final bool pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = selected ? color : color.withValues(alpha: 0.10);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count orders',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: pulse && !selected
                    ? color.withValues(alpha: 0.55)
                    : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected ? Colors.white : color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count',
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : color.withValues(alpha: 0.9),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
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
          Expanded(child: _KitchenOrderList(orders: orders, emptyText: emptyText)),
        ],
      ),
    );
  }
}

class _KitchenOrderList extends StatelessWidget {
  const _KitchenOrderList({
    super.key,
    required this.orders,
    required this.emptyText,
  });

  final List<Order> orders;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: const TextStyle(fontSize: 13.5, color: AppColors.inkFaint),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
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
