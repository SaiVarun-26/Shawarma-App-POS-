import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/order.dart';

/// Status colour mapping shared by cashier and kitchen screens.
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  static Color foregroundOf(OrderStatus status) => switch (status) {
    OrderStatus.newOrder => AppColors.red,
    OrderStatus.inProgress => AppColors.amber,
    OrderStatus.ready => AppColors.green,
    OrderStatus.collected => AppColors.blue,
  };

  static Color backgroundOf(OrderStatus status) => switch (status) {
    OrderStatus.newOrder => AppColors.redSoft,
    OrderStatus.inProgress => AppColors.amberSoft,
    OrderStatus.ready => AppColors.greenSoft,
    OrderStatus.collected => AppColors.blueSoft,
  };

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: status.label,
      foreground: foregroundOf(status),
      background: backgroundOf(status),
    );
  }
}
