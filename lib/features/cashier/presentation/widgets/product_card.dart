import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../menu/domain/menu_item.dart';
import 'variant_picker_sheet.dart';

/// Product tile: name, price and a large add button (48x48).
class ProductCard extends ConsumerWidget {
  const ProductCard({super.key, required this.item, this.enabled = true});

  final MenuItem item;
  final bool enabled;

  void _add(BuildContext context, WidgetRef ref) {
    if (!enabled) return;
    if (item.variants.isEmpty) return;
    if (item.variants.length == 1) {
      ref
          .read(cartControllerProvider.notifier)
          .addItem(item, item.variants.first);
      return;
    }
    showVariantPicker(context, ref, item);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: enabled ? () => _add(context, ref) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.25,
                color: enabled ? AppColors.ink : AppColors.inkFaint,
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.hasMultipleVariants)
                      const Text(
                        'From',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    Text(
                      formatMoney(item.startingPrice),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Add ${item.name}',
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: enabled ? () => _add(context, ref) : null,
                    child: const Icon(Icons.add, size: 26),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
