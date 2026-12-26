import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../analytics/domain/analytics.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/domain/shift.dart';
import '../../shift/presentation/shift_providers.dart';
import 'shift_actions_ui.dart';
import 'widgets/charts.dart';
import 'widgets/kpi_card.dart';

/// Owner landing page: current shift performance at a glance.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final analytics = ref.watch(shiftAnalyticsProvider);
    final recentShifts = ref.watch(recentShiftsProvider).value ?? const <Shift>[];
    final shiftOrders =
        ref.watch(activeShiftOrdersProvider).value ?? const <Order>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 900;
        final phone = AppInsets.isPhone(context);
        return ListView(
          padding: AppInsets.page(context),
          children: [
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Dashboard',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shift == null
                          ? 'The shop is closed. Open the shop to start a new shift.'
                          : 'Shift open since ${formatDateTime(shift.openedAt)} by ${shift.openedByName}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                if (shift != null)
                  StatusBadge(
                    label: 'Shift duration ${formatDuration(analytics.shiftDuration)}',
                    foreground: AppColors.green,
                    background: AppColors.greenSoft,
                    icon: Icons.schedule_outlined,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (shift == null)
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Shop is closed',
                  message:
                      'Revenue, orders and analytics are counted per shift. Open the shop to start the day.',
                  action: AppButton(
                    label: 'Open Shop',
                    icon: Icons.storefront_outlined,
                    onPressed: () => openShopFlow(context, ref),
                  ),
                ),
              )
            else ...[
              KpiGrid(
                children: [
                  KpiCard(
                    label: 'Current shift revenue',
                    value: formatMoney(analytics.revenue),
                    helper: 'From collected orders',
                    icon: Icons.currency_rupee,
                  ),
                  KpiCard(
                    label: 'Orders',
                    value: '${analytics.ordersCount}',
                    helper:
                        '${analytics.completedCount} completed · ${analytics.pendingCount} pending',
                    icon: Icons.receipt_long_outlined,
                  ),
                  KpiCard(
                    label: 'Completed orders',
                    value: '${analytics.completedCount}',
                    helper: 'Collected by cashier',
                    icon: Icons.check_circle_outline,
                  ),
                  KpiCard(
                    label: 'Pending orders',
                    value: '${analytics.pendingCount}',
                    helper: 'In kitchen or ready',
                    icon: Icons.pending_actions_outlined,
                  ),
                  KpiCard(
                    label: 'Shawarmas sold',
                    value: '${analytics.shawarmasSold}',
                    helper: 'Rolls and plates',
                    icon: Icons.lunch_dining_outlined,
                  ),
                  KpiCard(
                    label: 'Average order value',
                    value: formatMoney(analytics.averageOrderValue),
                    helper: 'Per completed order',
                    icon: Icons.calculate_outlined,
                  ),
                  KpiCard(
                    label: 'Cash revenue',
                    value: formatMoney(analytics.cashRevenue),
                    helper: '${formatPercent(analytics.cashPercent)} of revenue',
                    icon: Icons.payments_outlined,
                  ),
                  KpiCard(
                    label: 'UPI revenue',
                    value: formatMoney(analytics.upiRevenue),
                    helper: '${formatPercent(analytics.upiPercent)} of revenue',
                    icon: Icons.qr_code_2,
                  ),
                  KpiCard(
                    label: 'Shift duration',
                    value: formatDuration(analytics.shiftDuration),
                    helper: 'Opened at ${formatTime(shift.openedAt)}',
                    icon: Icons.schedule_outlined,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (twoColumns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _paymentPanel(analytics)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(flex: 7, child: _topSellersPanel(context, analytics)),
                  ],
                )
              else ...[
                _paymentPanel(analytics),
                const SizedBox(height: AppSpacing.md),
                _topSellersPanel(context, analytics),
              ],
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      title: 'Recent orders',
                      trailing: TextButton(
                        onPressed: () => onOpenTab(2),
                        child: const Text('Open reports'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (shiftOrders.isEmpty)
                      const Text(
                        'No orders in this shift yet.',
                        style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      )
                    else
                      for (final order in shiftOrders.reversed.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 56,
                                child: Text(
                                  order.displayNumber,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${order.itemCount} ${order.itemCount == 1 ? 'item' : 'items'} · ${order.paymentMethod.label} · ${order.status.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ),
                              if (!phone) ...[
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  formatTime(order.createdAt),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.inkFaint,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                              const SizedBox(width: AppSpacing.md),
                              Text(
                                formatMoney(order.total),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: 'Recent closed shifts'),
                  const SizedBox(height: AppSpacing.sm),
                  if (recentShifts.isEmpty)
                    const Text(
                      'No closed shifts yet. Closing a shift archives its summary here.',
                      style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                    )
                  else
                    for (final closed in recentShifts.take(6))
                      _ShiftRow(shift: closed),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _paymentPanel(ShiftAnalytics analytics) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'Cash vs UPI'),
          const SizedBox(height: AppSpacing.md),
          PaymentSplitBar(cash: analytics.cashRevenue, upi: analytics.upiRevenue),
        ],
      ),
    );
  }

  Widget _topSellersPanel(BuildContext context, ShiftAnalytics analytics) {
    final best = analytics.bestSellers.take(5).toList();
    final top = best.isEmpty ? 1 : best.first.quantity;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Top sellers this shift',
            trailing: TextButton(
              onPressed: () => onOpenTab(1),
              child: const Text('View analytics'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (best.isEmpty)
            const Text(
              'No collected sales yet.',
              style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
            )
          else
            RankedBarList(
              items: [
                for (final item in best)
                  RankedBar(
                    label: item.name,
                    fraction: item.quantity / top,
                    trailing: '${item.quantity} sold',
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({required this.shift});

  final Shift shift;

  @override
  Widget build(BuildContext context) {
    final summary = shift.summary;
    final date = Text(
      formatDate(shift.openedAt),
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    final total = Text(
      formatMoney(summary?.totalRevenue ?? 0),
      textAlign: TextAlign.right,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    final range = Text(
      '${formatTime(shift.openedAt)} – ${formatTime(shift.closedAt ?? shift.openedAt)}'
      '${shift.openedByName.isEmpty ? '' : ' · ${shift.openedByName}'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
    );
    final orders = Text(
      '${summary?.completedOrders ?? 0} orders',
      style: const TextStyle(
        fontSize: 13,
        color: AppColors.inkMuted,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            // Phone: two short lines instead of squeezed columns.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [Expanded(child: date), total]),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(child: range),
                    const SizedBox(width: AppSpacing.sm),
                    orders,
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              SizedBox(width: 112, child: date),
              Expanded(child: range),
              const SizedBox(width: AppSpacing.sm),
              orders,
              const SizedBox(width: AppSpacing.md),
              SizedBox(width: 76, child: total),
            ],
          );
        },
      ),
    );
  }
}
