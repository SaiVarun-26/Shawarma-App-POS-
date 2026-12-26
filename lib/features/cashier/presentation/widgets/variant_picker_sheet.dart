import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../menu/domain/menu_item.dart';

/// Variant chooser for products with more than one priced variant.
Future<void> showVariantPicker(
  BuildContext context,
  WidgetRef ref,
  MenuItem item,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.name, style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Choose a variant',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final variant in item.variants)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 56),
                              alignment: Alignment.centerLeft,
                              backgroundColor: AppColors.surfaceMuted,
                            ),
                            onPressed: () {
                              ref
                                  .read(cartControllerProvider.notifier)
                                  .addItem(item, variant);
                              Navigator.of(sheetContext).pop();
                            },
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    variant.label,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatMoney(variant.price),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
