import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../menu/domain/menu_item.dart';
import 'variant_picker_sheet.dart';

/// Product tile: name, price and a large ADD button.
///
/// Single-variant products are added immediately. Products with several
/// variants open the variant bottom sheet (never duplicated as products).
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
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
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
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
                color: enabled ? AppColors.ink : AppColors.inkFaint,
              ),
            ),
          ),
          const SizedBox(height: 6),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(width: 6),
              Tooltip(
                message: 'Add ${item.name}',
                child: SizedBox(
                  width: 64,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 44),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    onPressed: enabled ? () => _add(context, ref) : null,
                    child: const Text('ADD'),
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
