import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/mode_chip.dart';
import '../../auth/presentation/widgets/account_menu.dart';
import '../../shift/domain/shift.dart';
import '../../shift/presentation/shift_providers.dart';
import 'analytics_screen.dart';
import 'dashboard_screen.dart';
import 'menu_management_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'shift_actions_ui.dart';
import 'staff_management_screen.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Owner workspace: dashboard, analytics, reports, menu, staff and settings.
/// Only the Owner can open or close the shop.
class OwnerShell extends ConsumerStatefulWidget {
  const OwnerShell({super.key});

  @override
  ConsumerState<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends ConsumerState<OwnerShell> {
  static const List<_Destination> _destinations = [
    _Destination('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard),
    _Destination('Analytics', Icons.insights_outlined, Icons.insights),
    _Destination('Reports', Icons.description_outlined, Icons.description),
    _Destination('Menu', Icons.restaurant_menu_outlined, Icons.restaurant_menu),
    _Destination('Staff', Icons.badge_outlined, Icons.badge),
    _Destination('Settings', Icons.settings_outlined, Icons.settings),
  ];

  int _index = 0;
  bool _staleDialogOpen = false;

  Future<void> _handlePreviousShift(Shift shift) async {
    if (_staleDialogOpen) return;
    _staleDialogOpen = true;
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Previous Shift Detected'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Text(
            'A shift opened on ${formatDateTime(shift.openedAt)} by ${shift.openedByName} is still open.\n\n'
            'Last order activity: ${formatDateTime(shift.lastActivityAt)}.\n\n'
            'Close the previous shift to archive it, or continue it.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('continue'),
            child: const Text('Continue Previous Shift'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('close'),
            child: const Text('Close Previous Shift'),
          ),
        ],
      ),
    );
    _staleDialogOpen = false;
    if (!mounted) return;
    if (choice == 'continue') {
      ref.read(dismissedStaleShiftProvider.notifier).dismiss(shift.id);
    } else if (choice == 'close') {
      await closePreviousShiftFlow(context, ref, shift);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staleShift = ref.watch(staleShiftProvider);
    final dismissed = ref.watch(dismissedStaleShiftProvider);
    if (staleShift != null && staleShift.id != dismissed && !_staleDialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handlePreviousShift(staleShift);
      });
    }

    final pages = <Widget>[
      DashboardScreen(onOpenTab: (index) => setState(() => _index = index)),
      const AnalyticsScreen(),
      const ReportsScreen(),
      const MenuManagementScreen(),
      const StaffManagementScreen(),
      const SettingsScreen(),
    ];
    final current = _destinations[_index];
    final settings = ref.watch(businessSettingsValueProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppLogo(size: 32),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  settings.restaurantName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
                Text(
                  'Owner · ${current.label}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const BackendModeChip(),
          const SizedBox(width: AppSpacing.sm),
          const _ShiftControl(),
          const SizedBox(width: AppSpacing.sm),
          const AccountMenu(),
          const SizedBox(width: AppSpacing.sm),
        ],
        bottom: appBarDivider(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 860) {
            return Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (index) =>
                      setState(() => _index = index),
                  destinations: [
                    for (final destination in _destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(index: _index, children: pages),
                ),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: IndexedStack(index: _index, children: pages)),
              NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (index) => setState(() => _index = index),
                destinations: [
                  for (final destination in _destinations)
                    NavigationDestination(
                      icon: Icon(destination.icon),
                      selectedIcon: Icon(destination.selectedIcon),
                      label: destination.label,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Open Shop / Close Shop action with the live shift status.
class _ShiftControl extends ConsumerWidget {
  const _ShiftControl();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(activeShiftProvider).value;
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    if (shift == null) {
      return AppButton(
        label: 'Open Shop',
        icon: Icons.storefront_outlined,
        height: 40,
        onPressed: () => openShopFlow(context, ref),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusBadge(
          label: 'Open · ${formatDuration(shift.durationAt(now))}',
          foreground: AppColors.green,
          background: AppColors.greenSoft,
          icon: Icons.storefront_outlined,
        ),
        const SizedBox(width: AppSpacing.sm),
        AppButton(
          label: 'Close Shop',
          icon: Icons.lock_outline,
          tone: AppButtonTone.secondary,
          height: 40,
          onPressed: () => closeShopFlow(context, ref, shift),
        ),
      ],
    );
  }
}
