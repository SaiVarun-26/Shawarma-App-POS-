import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/presentation/shift_providers.dart';
import 'widgets/charts.dart';
import 'widgets/kpi_card.dart';

/// Full analytics of the current shift with charts.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final analytics = ref.watch(shiftAnalyticsProvider);

    if (shift == null) {
      return const EmptyState(
        icon: Icons.insights_outlined,
        title: 'No open shift',
        message:
            'Open the shop to track revenue, categories, best sellers and peak hours for the shift.',
      );
    }

    final best = analytics.bestSellers;
    final topQuantity = best.isEmpty ? 1 : best.first.quantity;
    final hourBars = [
      for (var hour = 0; hour < 24; hour++)
        BarDatum(
          '$hour',
          analytics.hourlyOrders[hour],
          tooltip: '${formatHourLabel(hour)}: ${analytics.hourlyOrders[hour]} orders',
        ),
    ];

    final categoryBars = [
      for (final sale in analytics.categorySales)
        BarDatum(
          sale.label,
          sale.revenue,
          tooltip: '${sale.label}: ${formatMoney(sale.revenue)} · ${sale.quantity} sold',
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 900;
        final narrow = constraints.maxWidth < 560;
        final topCategoryRevenue = analytics.categorySales.isEmpty
            ? 0.0
            : analytics.categorySales
                  .map((sale) => sale.revenue)
                  .reduce((a, b) => a > b ? a : b);
        final peakChart = _chartCard(
          title: 'Peak hours',
          subtitle: 'Orders placed per hour (24-hour clock)',
          child: BarChart(
            data: hourBars,
            labelEvery: 3,
            height: narrow ? 170 : 200,
            color: AppColors.primary,
          ),
        );
        final categoryChart = _chartCard(
          title: 'Category sales',
          subtitle: 'Revenue by menu category, collected orders',
          // Phones get a ranked list so category names stay readable.
          child: narrow
              ? (analytics.categorySales.isEmpty
                    ? const Text(
                        'No collected sales yet.',
                        style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      )
                    : RankedBarList(
                        color: AppColors.ink,
                        items: [
                          for (final sale in analytics.categorySales)
                            RankedBar(
                              label: sale.label,
                              fraction: topCategoryRevenue <= 0
                                  ? 0
                                  : sale.revenue / topCategoryRevenue,
                              trailing:
                                  '${sale.quantity} sold · ${formatMoney(sale.revenue)}',
                            ),
                        ],
                      ))
              : BarChart(
                  data: categoryBars,
                  height: 200,
                  color: AppColors.ink,
                ),
        );
        final bestSellers = _chartCard(
          title: 'Best sellers',
          subtitle: 'Top items by quantity sold in this shift',
          child: best.isEmpty
              ? const Text(
                  'No collected sales yet.',
                  style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                )
              : RankedBarList(
                  items: [
                    for (final item in best)
                      RankedBar(
                        label: item.name,
                        fraction: item.quantity / topQuantity,
                        trailing:
                            '${item.quantity} sold · ${formatMoney(item.revenue)}',
                      ),
                  ],
                ),
        );
        final payments = _chartCard(
          title: 'Cash vs UPI',
          subtitle: 'Revenue split of collected orders',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaymentSplitBar(
                cash: analytics.cashRevenue,
                upi: analytics.upiRevenue,
              ),
              const SizedBox(height: AppSpacing.md),
              _KeyValue(
                label: 'Cash revenue',
                value:
                    '${formatMoney(analytics.cashRevenue)} (${formatPercent(analytics.cashPercent)})',
              ),
              _KeyValue(
                label: 'UPI revenue',
                value:
                    '${formatMoney(analytics.upiRevenue)} (${formatPercent(analytics.upiPercent)})',
              ),
              _KeyValue(
                label: 'Average order value',
                value: formatMoney(analytics.averageOrderValue),
              ),
              _KeyValue(
                label: 'Shift duration',
                value: formatDuration(analytics.shiftDuration),
              ),
            ],
          ),
        );

        return ListView(
          padding: AppInsets.page(context),
          children: [
            Text('Analytics', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(
              'Current shift · opened ${formatDateTime(shift.openedAt)} by ${shift.openedByName}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            KpiGrid(
              minTileWidth: 200,
              children: [
                KpiCard(
                  label: 'Shift revenue',
                  value: formatMoney(analytics.revenue),
                  helper: '${analytics.completedCount} completed orders',
                  icon: Icons.currency_rupee,
                ),
                KpiCard(
                  label: 'Average order value',
                  value: formatMoney(analytics.averageOrderValue),
                  helper: 'Revenue ÷ completed orders',
                  icon: Icons.calculate_outlined,
                ),
                KpiCard(
                  label: 'Orders',
                  value: '${analytics.ordersCount}',
                  helper: '${analytics.pendingCount} pending',
                  icon: Icons.receipt_long_outlined,
                ),
                KpiCard(
                  label: 'Shawarmas sold',
                  value: '${analytics.shawarmasSold}',
                  helper: 'Rolls and plates',
                  icon: Icons.lunch_dining_outlined,
                ),
                KpiCard(
                  label: 'Cash share',
                  value: formatPercent(analytics.cashPercent),
                  helper: formatMoney(analytics.cashRevenue),
                  icon: Icons.payments_outlined,
                ),
                KpiCard(
                  label: 'UPI share',
                  value: formatPercent(analytics.upiPercent),
                  helper: formatMoney(analytics.upiRevenue),
                  icon: Icons.qr_code_2,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            peakChart,
            const SizedBox(height: AppSpacing.md),
            if (twoColumns)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: categoryChart),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: payments),
                ],
              )
            else ...[
              categoryChart,
              const SizedBox(height: AppSpacing.md),
              payments,
            ],
            const SizedBox(height: AppSpacing.md),
            bestSellers,
            const SizedBox(height: AppSpacing.lg),
          ],
        );
      },
    );
  }

  Widget _chartCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: AppColors.inkMuted),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
