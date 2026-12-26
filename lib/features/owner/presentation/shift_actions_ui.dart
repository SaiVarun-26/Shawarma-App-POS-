import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/dialogs.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../orders/presentation/order_providers.dart';
import '../../shift/domain/shift.dart';
import '../../shift/presentation/shift_providers.dart';

/// Owner flow: open a new business shift.
Future<void> openShopFlow(BuildContext context, WidgetRef ref) async {
  final owner = ref.read(currentUserProvider).value;
  if (owner == null) return;
  try {
    await ref.read(shiftActionsProvider).openShop(owner: owner);
    if (context.mounted) {
      showAppSnack(context, 'Shop opened. A new shift has started.');
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(context, describeError(error), isError: true);
    }
  }
}

/// Owner flow: close the current shift after confirming its summary.
///
/// Business rule: a shift cannot close while orders are still active in the
/// kitchen. The cashier must collect them first so no order is lost.
Future<void> closeShopFlow(
  BuildContext context,
  WidgetRef ref,
  Shift shift,
) async {
  final owner = ref.read(currentUserProvider).value;
  if (owner == null) return;
  final analytics = ref.read(shiftAnalyticsProvider);
  if (analytics.pendingCount > 0) {
    showAppSnack(
      context,
      '${analytics.pendingCount} active ${analytics.pendingCount == 1 ? 'order must' : 'orders must'} be collected before closing the shop.',
      isError: true,
    );
    return;
  }
  final confirmed = await showConfirmDialog(
    context,
    title: 'Close shop?',
    message:
        'Shift opened ${formatDateTime(shift.openedAt)} by ${shift.openedByName}.\n\n'
        'Completed orders: ${analytics.completedCount}\n'
        'Revenue: ${formatMoney(analytics.revenue)}\n\n'
        'The shift is archived with this summary and appears in shift history.',
    confirmLabel: 'Close shop',
    cancelLabel: 'Keep open',
  );
  if (!confirmed || !context.mounted) return;
  try {
    await ref.read(shiftActionsProvider).closeShift(shift: shift, owner: owner);
    if (context.mounted) {
      showAppSnack(context, 'Shift closed and archived.');
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(context, describeError(error), isError: true);
    }
  }
}

/// Closes a stale shift detected on the next launch.
Future<void> closePreviousShiftFlow(
  BuildContext context,
  WidgetRef ref,
  Shift shift,
) async {
  final owner = ref.read(currentUserProvider).value;
  if (owner == null) return;
  try {
    await ref.read(shiftActionsProvider).closeShift(shift: shift, owner: owner);
    if (context.mounted) {
      showAppSnack(context, 'Previous shift closed and archived.');
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(context, describeError(error), isError: true);
    }
  }
}
