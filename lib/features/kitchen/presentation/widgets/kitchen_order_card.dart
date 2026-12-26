import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/dialogs.dart';
import '../../../orders/domain/order.dart';
import '../../../orders/presentation/order_providers.dart';
import '../../../shift/presentation/shift_providers.dart';

/// One order on the kitchen board. New orders pulse gently until accepted.
class KitchenOrderCard extends ConsumerStatefulWidget {
  const KitchenOrderCard({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<KitchenOrderCard> createState() => _KitchenOrderCardState();
}

class _KitchenOrderCardState extends ConsumerState<KitchenOrderCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String doneMessage) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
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
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final actions = ref.read(orderActionsProvider);
    final isNew = order.status == OrderStatus.newOrder;

    final card = AppCard(
      padding: const EdgeInsets.all(14),
      borderColor: isNew
          ? AppColors.red.withValues(alpha: 0.45)
          : AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.displayNumber,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatTime(order.createdAt),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatElapsed(order.createdAt, now),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${item.quantity}x',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: item.variantLabel,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              if (item.note != null)
                                TextSpan(
                                  text: '  •  ${item.note}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.amber,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (order.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            NoticeBox(
              icon: Icons.sticky_note_2_outlined,
              message: 'Note: ${order.notes}',
              foreground: AppColors.amber,
              background: AppColors.amberSoft,
              border: const Color(0xFFFDE68A),
            ),
          ],
          const SizedBox(height: 6),
          if (order.status == OrderStatus.newOrder)
            AppButton(
              label: 'Accept order',
              icon: Icons.check,
              expand: true,
              height: 48,
              isLoading: _busy,
              onPressed: () => _run(
                () => actions.accept(order),
                'Order ${order.displayNumber} accepted',
              ),
            )
          else if (order.status == OrderStatus.inProgress)
            AppButton(
              label: 'Ready',
              icon: Icons.done_all,
              tone: AppButtonTone.success,
              expand: true,
              height: 48,
              isLoading: _busy,
              onPressed: () => _run(
                () => actions.markReady(order),
                'Order ${order.displayNumber} is ready',
              ),
            )
          else
            const Row(
              children: [
                Icon(Icons.hourglass_empty, size: 15, color: AppColors.inkFaint),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Waiting for cashier to collect',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    return isNew ? _GentlePulse(child: card) : card;
  }
}

/// Soft red glow that repeats while an order waits to be accepted.
class _GentlePulse extends StatefulWidget {
  const _GentlePulse({required this.child});

  final Widget child;

  @override
  State<_GentlePulse> createState() => _GentlePulseState();
}

class _GentlePulseState extends State<_GentlePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: [
              BoxShadow(
                color: AppColors.red.withValues(alpha: 0.10 + 0.14 * t),
                spreadRadius: 1 + 2.5 * t,
                blurRadius: 0,
              ),
            ],
          ),
          child: Opacity(opacity: 1 - 0.05 * t, child: child),
        );
      },
    );
  }
}
