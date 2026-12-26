import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../settings/domain/business_settings.dart';

/// Owner settings: business information, shift rule and device alerts.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(businessSettingsProvider);
    final settings = settingsAsync.value;
    final isFirebase = ref.watch(backendModeProvider) == BackendMode.firebase;

    return ListView(
      padding: AppInsets.page(context),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(
          'Business information, shift rules and device alerts.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (settings == null)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: AppLoading(),
          )
        else
          _BusinessForm(initial: settings),
        const SizedBox(height: AppSpacing.md),
        const _DeviceAlertsCard(),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Data backend'),
              const SizedBox(height: AppSpacing.sm),
              if (isFirebase)
                const NoticeBox(
                  icon: Icons.cloud_done_outlined,
                  message:
                      'Connected to Firebase Authentication and Cloud Firestore with offline persistence. Staff, menu, shifts and orders sync between devices.',
                  foreground: AppColors.green,
                  background: AppColors.greenSoft,
                  border: Color(0xFFBBF7D0),
                )
              else
                const NoticeBox(
                  icon: Icons.storage_outlined,
                  message:
                      'Local mode. Firebase is not configured, so all data stays on this device. Run "flutterfire configure" and rebuild to sync the cashier, kitchen and owner devices.',
                  foreground: AppColors.amber,
                  background: AppColors.amberSoft,
                  border: Color(0xFFFDE68A),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BusinessForm extends ConsumerStatefulWidget {
  const _BusinessForm({required this.initial});

  final BusinessSettings initial;

  @override
  ConsumerState<_BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends ConsumerState<_BusinessForm> {
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _gstin;
  late final TextEditingController _inactivityHours;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial.restaurantName);
    _address = TextEditingController(text: initial.address);
    _phone = TextEditingController(text: initial.phone);
    _gstin = TextEditingController(text: initial.gstin);
    _inactivityHours = TextEditingController(text: '${initial.inactivityHours}');
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _gstin.dispose();
    _inactivityHours.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the restaurant name.');
      return;
    }
    final hours = int.tryParse(_inactivityHours.text.trim());
    if (hours == null || hours < 1 || hours > 72) {
      setState(() => _error = 'Shift inactivity hours must be between 1 and 72.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(settingsRepositoryProvider).updateSettings(
        BusinessSettings(
          restaurantName: name,
          address: _address.text.trim(),
          phone: _phone.text.trim(),
          gstin: _gstin.text.trim(),
          inactivityHours: hours,
        ),
      );
      if (mounted) showAppSnack(context, 'Settings saved.');
    } catch (error) {
      if (mounted) setState(() => _error = describeError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'Business information'),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Restaurant name'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _address,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Address (shown on reports)'),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final phoneField = TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              );
              final gstinField = TextField(
                controller: _gstin,
                decoration: const InputDecoration(labelText: 'GSTIN (optional)'),
              );
              if (constraints.maxWidth < 460) {
                // Phones: one field per row so labels never truncate.
                return Column(
                  children: [
                    phoneField,
                    const SizedBox(height: AppSpacing.md),
                    gstinField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: phoneField),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: gstinField),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _inactivityHours,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Shift inactivity hours',
              helperText:
                  'An open shift without order activity for this many hours shows "Previous Shift Detected" on the next launch of the owner account.',
              helperMaxLines: 3,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            NoticeBox(
              icon: Icons.error_outline,
              message: _error!,
              foreground: AppColors.red,
              background: AppColors.redSoft,
              border: const Color(0xFFFECACA),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: 'Save settings',
              icon: Icons.save_outlined,
              height: 48,
              expand: AppInsets.isPhone(context),
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceAlertsCard extends ConsumerStatefulWidget {
  const _DeviceAlertsCard();

  @override
  ConsumerState<_DeviceAlertsCard> createState() => _DeviceAlertsCardState();
}

class _DeviceAlertsCardState extends ConsumerState<_DeviceAlertsCard> {
  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(notificationServiceProvider);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'Kitchen alerts on this device'),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Alerts play when a new order reaches the kitchen screen on this device.',
            style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Notification sound',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Short sound for every new order',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
            ),
            value: alerts.soundEnabled,
            onChanged: (value) async {
              await alerts.setSoundEnabled(value);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Vibration',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Gentle vibration for every new order (supported devices)',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
            ),
            value: alerts.vibrationEnabled,
            onChanged: (value) async {
              await alerts.setVibrationEnabled(value);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }
}
