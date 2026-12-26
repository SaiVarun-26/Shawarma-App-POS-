import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/core_providers.dart';
import '../theme/app_theme.dart';

/// Shows "Local mode" when Firebase is not configured. Hidden in Firebase mode.
class BackendModeChip extends ConsumerWidget {
  const BackendModeChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(backendModeProvider) == BackendMode.firebase) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
      ),
      child: const Text(
        'Local mode',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.amber,
        ),
      ),
    );
  }
}
