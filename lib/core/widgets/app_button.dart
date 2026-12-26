import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AppButtonTone { primary, secondary, danger, success }

/// Standard action button with a built-in loading state.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    this.height = 52,
    this.tone = AppButtonTone.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool expand;
  final double height;
  final AppButtonTone tone;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        else if (icon != null)
          Icon(icon, size: 20),
        if (isLoading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    final style = switch (tone) {
      AppButtonTone.primary => null,
      AppButtonTone.secondary => OutlinedButton.styleFrom(
        minimumSize: Size(0, height),
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w600),
      ),
      AppButtonTone.danger => FilledButton.styleFrom(
        backgroundColor: AppColors.red,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.inkFaint,
        minimumSize: Size(0, height),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w600),
      ),
      AppButtonTone.success => FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.inkFaint,
        minimumSize: Size(0, height),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w600),
      ),
    };

    final button = tone == AppButtonTone.secondary
        ? OutlinedButton(
            onPressed: isDisabled ? null : onPressed,
            style: style,
            child: child,
          )
        : FilledButton(
            onPressed: isDisabled ? null : onPressed,
            style: style,
            child: child,
          );

    final sized = SizedBox(height: height, child: button);
    return expand ? SizedBox(width: double.infinity, child: sized) : sized;
  }
}
