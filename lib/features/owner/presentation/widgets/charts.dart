import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';

class BarDatum {
  const BarDatum(this.label, this.value, {this.tooltip});

  final String label;
  final num value;
  final String? tooltip;
}

/// Minimal vertical bar chart built from plain widgets.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.data,
    this.height = 190,
    this.color = AppColors.primary,
    this.labelEvery = 1,
  });

  final List<BarDatum> data;
  final double height;
  final Color color;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'No data yet',
            style: TextStyle(fontSize: 13, color: AppColors.inkFaint),
          ),
        ),
      );
    }
    final maxValue = data
        .map((d) => d.value)
        .fold<num>(0, (max, value) => value > max ? value : max);

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < data.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final fraction = maxValue <= 0
                              ? 0.0
                              : (data[i].value / maxValue).clamp(0.0, 1.0);
                          return Align(
                            alignment: Alignment.bottomCenter,
                            child: Tooltip(
                              message:
                                  data[i].tooltip ??
                                  '${data[i].label}: ${data[i].value}',
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: fraction),
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                builder: (context, animated, child) {
                                  final barHeight = data[i].value <= 0
                                      ? 0.0
                                      : math.max(
                                          2.0,
                                          constraints.maxHeight * animated,
                                        );
                                  return Container(
                                    height: barHeight,
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      color: color,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 14,
                      child: i % labelEvery == 0
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                data[i].label,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.inkFaint,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Horizontal split bar for Cash vs UPI with amount and percentage legend.
class PaymentSplitBar extends StatelessWidget {
  const PaymentSplitBar({
    super.key,
    required this.cash,
    required this.upi,
    this.cashLabel = 'Cash',
    this.upiLabel = 'UPI',
  });

  final double cash;
  final double upi;
  final String cashLabel;
  final String upiLabel;

  @override
  Widget build(BuildContext context) {
    final total = cash + upi;
    final cashPercent = total <= 0 ? 0.0 : cash / total * 100;
    final upiPercent = total <= 0 ? 0.0 : upi / total * 100;
    final cashFlex = cash > 0 ? math.max(1, (cashPercent * 10).round()) : 0;
    final upiFlex = upi > 0 ? math.max(1, (upiPercent * 10).round()) : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: total <= 0
                ? const ColoredBox(color: AppColors.border)
                : Row(
                    children: [
                      if (cashFlex > 0)
                        Expanded(
                          flex: cashFlex,
                          child: const ColoredBox(color: AppColors.blue),
                        ),
                      if (upiFlex > 0)
                        Expanded(
                          flex: upiFlex,
                          child: const ColoredBox(color: AppColors.green),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _LegendItem(
                color: AppColors.blue,
                label: cashLabel,
                amount: formatMoney(cash),
                percent: cashPercent,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _LegendItem(
                color: AppColors.green,
                label: upiLabel,
                amount: formatMoney(upi),
                percent: upiPercent,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.amount,
    required this.percent,
  });

  final Color color;
  final String label;
  final String amount;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.inkMuted,
              ),
            ),
            const Spacer(),
            Text(
              formatPercent(percent),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          amount,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class RankedBar {
  const RankedBar({
    required this.label,
    required this.fraction,
    required this.trailing,
  });

  final String label;
  final double fraction;
  final String trailing;
}

/// Ranked list with proportional bars (best sellers, category ranking).
class RankedBarList extends StatelessWidget {
  const RankedBarList({
    super.key,
    required this.items,
    this.color = AppColors.primary,
  });

  final List<RankedBar> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${i + 1}. ${items[i].label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      items[i].trailing,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: items[i].fraction.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.background,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
