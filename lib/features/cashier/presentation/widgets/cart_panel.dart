import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/dialogs.dart';
import '../../../auth/domain/app_user.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../cart/domain/cart.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../orders/domain/order.dart';
import '../../../shift/domain/shift.dart';
import '../../../shift/presentation/shift_providers.dart';

/// Cart, payment method and the single PLACE ORDER action.
///
/// Shown in the side panel on wide screens and in a tall bottom sheet on
/// phones. In the sheet it closes itself right after an order is placed.
class CartPanel extends ConsumerWidget {
  const CartPanel({super.key, this.compact = false, this.onClose});

  /// True when shown inside the bottom sheet on phones.
  final bool compact;
  final VoidCallback? onClose;

  Future<void> _placeOrder(
    BuildContext context,
    WidgetRef ref,
    Shift shift,
    AppUser cashier,
  ) async {
    try {
      final order = await ref
          .read(cartControllerProvider.notifier)
          .placeOrder(shift: shift, cashier: cashier);
      if (order != null && context.mounted) {
        showAppSnack(context, 'Order #${order.orderNumber} sent to kitchen');
        if (compact) onClose?.call();
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, describeError(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartControllerProvider);
    final shift = ref.watch(activeShiftProvider).value;
    final cashier = ref.watch(currentUserProvider).value;
    final controller = ref.read(cartControllerProvider.notifier);
    final nextNumber = (shift?.orderSequence ?? 0) + 1;

    return ColoredBox(
      color: AppColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              2,
              AppSpacing.sm,
              10,
            ),
            child: Row(
              children: [
                Text(
                  'Current order',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(width: AppSpacing.sm),
                if (shift != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'Next #$nextNumber',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                const Spacer(),
                if (!cart.isEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: cart.isPlacing ? null : controller.clear,
                    child: const Text('Clear cart'),
                  ),
                if (compact && onClose != null)
                  IconButton(
                    tooltip: 'Close cart',
                    icon: const Icon(Icons.close, size: 22),
                    onPressed: onClose,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: cart.isEmpty
                ? const EmptyState(
                    icon: Icons.shopping_cart_outlined,
                    title: 'No items yet',
                    message: 'Tap a product to add it to this order.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 12,
                    ),
                    itemCount: cart.items.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 24),
                    itemBuilder: (context, index) => _CartLineRow(
                      item: cart.items[index],
                      enabled: !cart.isPlacing,
                    ),
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              12,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _OrderNoteField(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text(
                      'Subtotal',
                      style: TextStyle(fontSize: 14, color: AppColors.inkMuted),
                    ),
                    const Spacer(),
                    Text(
                      formatMoney(cart.subtotal),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Grand total',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        formatMoney(cart.grandTotal),
                        key: ValueKey(cart.grandTotal),
                        style: AppText.moneyLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<PaymentMethod>(
                  expandedInsets: EdgeInsets.zero,
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                    textStyle: WidgetStatePropertyAll(
                      TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  segments: const [
                    ButtonSegment<PaymentMethod>(
                      value: PaymentMethod.cash,
                      label: Text('Cash'),
                      icon: Icon(Icons.payments_outlined, size: 18),
                    ),
                    ButtonSegment<PaymentMethod>(
                      value: PaymentMethod.upi,
                      label: Text('UPI'),
                      icon: Icon(Icons.qr_code_2, size: 18),
                    ),
                  ],
                  selected: {cart.paymentMethod},
                  onSelectionChanged: cart.isPlacing
                      ? null
                      : (selection) {
                          if (selection.isNotEmpty) {
                            controller.setPaymentMethod(selection.first);
                          }
                        },
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'PLACE ORDER',
                  height: 56,
                  expand: true,
                  isLoading: cart.isPlacing,
                  onPressed: cart.isEmpty ||
                          shift == null ||
                          cashier == null ||
                          cart.isPlacing
                      ? null
                      : () => _placeOrder(context, ref, shift, cashier),
                ),
                if (shift == null)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      'The shop is closed. The owner must open the shop.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: AppColors.red),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderNoteField extends ConsumerStatefulWidget {
  const _OrderNoteField();

  @override
  ConsumerState<_OrderNoteField> createState() => _OrderNoteFieldState();
}

class _OrderNoteFieldState extends ConsumerState<_OrderNoteField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(cartControllerProvider.select((state) => state.orderNote), (
      previous,
      next,
    ) {
      // The cart was cleared after placing an order.
      if (next.isEmpty && _controller.text.isNotEmpty) {
        _controller.clear();
      }
    });
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.done,
      decoration: const InputDecoration(
        labelText: 'Order note (optional)',
        hintText: 'Example: pack separately',
        prefixIcon: Icon(Icons.notes_outlined, size: 18),
      ),
      onChanged: (value) {
        ref.read(cartControllerProvider.notifier).setOrderNote(value);
      },
    );
  }
}

class _CartLineRow extends ConsumerWidget {
  const _CartLineRow({required this.item, required this.enabled});

  final CartItem item;
  final bool enabled;

  Future<void> _editNote(BuildContext context, WidgetRef ref) async {
    final note = await showTextPromptDialog(
      context,
      title: 'Customization',
      label: 'Note for the kitchen (for example: no onion)',
      initialValue: item.note ?? '',
      confirmLabel: 'Apply',
    );
    if (note == null) return;
    ref.read(cartControllerProvider.notifier).setLineNote(item.lineId, note);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(cartControllerProvider.notifier);
    final subtitle = item.note == null
        ? item.variantName
        : '${item.variantName} · ${item.note}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: item.note == null
                          ? AppColors.inkMuted
                          : AppColors.amber,
                      fontWeight: item.note == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              formatMoney(item.lineTotal),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _QtyButton(
              icon: Icons.remove,
              tooltip: 'Decrease ${item.name}',
              onTap: enabled ? () => controller.decrement(item.lineId) : null,
            ),
            SizedBox(
              width: 36,
              child: Text(
                '${item.quantity}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            _QtyButton(
              icon: Icons.add,
              tooltip: 'Increase ${item.name}',
              onTap: enabled ? () => controller.increment(item.lineId) : null,
            ),
            const Spacer(),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: enabled ? () => _editNote(context, ref) : null,
              child: Text(
                item.note == null ? 'Add customization' : 'Edit customization',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            IconButton(
              tooltip: 'Remove ${item.name}',
              icon: const Icon(
                Icons.delete_outline,
                size: 21,
                color: AppColors.inkMuted,
              ),
              onPressed: enabled ? () => controller.remove(item.lineId) : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: AppColors.ink),
          ),
        ),
      ),
    );
  }
}
