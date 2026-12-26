import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/mode_chip.dart';
import '../../auth/presentation/widgets/account_menu.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/order_providers.dart';
import '../../orders/presentation/order_status_badge.dart';
import '../../shift/presentation/shift_providers.dart';

/// Live order status for the cashier. Collected is available only on READY
/// orders; collecting archives the order and updates analytics.
class OrderStatusScreen extends ConsumerWidget {
  const OrderStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final orders = ref.watch(activeOrdersProvider);
    final analytics = ref.watch(shiftAnalyticsProvider);
    final ready = orders.where((o) => o.status == OrderStatus.ready).toList();
    final preparing = orders
        .where((o) => o.status != OrderStatus.ready)
        .toList();
    final phone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to ordering',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/pos');
            }
          },
        ),
        titleSpacing: 0,
        title: const Text('Order status'),
        actions: [
          if (!phone) ...[
            const BackendModeChip(),
            const SizedBox(width: AppSpacing.sm),
          ],
          AccountMenu(compact: phone),
          if (!phone) const SizedBox(width: AppSpacing.sm),
        ],
        bottom: appBarDivider(),
      ),
      body: shift == null
          ? const EmptyState(
              icon: Icons.storefront_outlined,
              title: 'Shop is closed',
              message: 'No live orders while the shop is closed.',
            )
          : orders.isEmpty
          ? EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No active orders',
              message:
                  'New orders appear here until they are collected. Collected this shift: ${analytics.completedCount}.',
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (ready.isNotEmpty) ...[
                  _SectionLabel(
                    title: 'Ready for pickup',
                    count: ready.length,
                    color: AppColors.green,
                  ),
                  for (final order in ready)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CashierOrderCard(order: order, showCollect: true),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (preparing.isNotEmpty) ...[
                  _SectionLabel(
                    title: 'Preparing',
                    count: preparing.length,
                    color: AppColors.amber,
                  ),
                  for (final order in preparing)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CashierOrderCard(order: order, showCollect: false),
                    ),
                ],
              ],
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _CashierOrderCard extends ConsumerStatefulWidget {
  const _CashierOrderCard({required this.order, required this.showCollect});

  final Order order;
  final bool showCollect;

  @override
  ConsumerState<_CashierOrderCard> createState() => _CashierOrderCardState();
}

class _CashierOrderCardState extends ConsumerState<_CashierOrderCard> {
  bool _busy = false;

  Future<void> _collect() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(orderActionsProvider).collect(widget.order);
      if (mounted) {
        showAppSnack(context, 'Order ${widget.order.displayNumber} collected');
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(context, describeError(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                order.displayNumber,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(width: AppSpacing.sm),
              OrderStatusBadge(status: order.status),
              const Spacer(),
              Text(
                formatMoney(order.total),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${formatTime(order.createdAt)} · ${order.paymentMethod.label}'
            '${order.createdByName == null ? '' : ' · ${order.createdByName}'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${item.quantity} x ${item.name} (${item.variantLabel})'
                '${item.note == null ? '' : ' — ${item.note}'}',
                style: const TextStyle(fontSize: 14, height: 1.35),
              ),
            ),
          if (order.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note: ${order.notes}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.amber,
              ),
            ),
          ],
          if (widget.showCollect) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Collected',
              icon: Icons.check_circle_outline,
              tone: AppButtonTone.success,
              expand: true,
              isLoading: _busy,
              onPressed: _collect,
            ),
          ],
        ],
      ),
    );
  }
}
