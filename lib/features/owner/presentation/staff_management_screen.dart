import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../staff/presentation/staff_providers.dart';

/// Owner staff management: create accounts and enable or disable access.
class StaffManagementScreen extends ConsumerWidget {
  const StaffManagementScreen({super.key});

  Future<void> _openAddStaff(BuildContext context, WidgetRef ref) async {
    final created = await showAppSheet<bool>(
      context,
      builder: (sheetContext) => const _AddStaffForm(),
    );
    if (created == true && context.mounted) {
      showAppSnack(context, 'Staff account created.');
    }
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    AppUser member,
    bool active,
  ) async {
    try {
      await ref.read(staffActionsProvider).setActive(member, active);
      if (context.mounted) {
        showAppSnack(
          context,
          active
              ? '${member.name} can sign in again.'
              : '${member.name} is disabled and cannot sign in.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, describeError(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffAsync = ref.watch(staffProvider);
    final staff = staffAsync.value ?? const <AppUser>[];
    final me = ref.watch(currentUserProvider).value;

    return ListView(
      padding: AppInsets.page(context),
      children: [
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Staff management',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${staff.length} accounts · Cashier, Chef and Owner roles',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            AppButton(
              label: 'Add staff',
              icon: Icons.person_add_alt,
              height: 48,
              onPressed: () => _openAddStaff(context, ref),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const NoticeBox(
          icon: Icons.info_outline,
          message:
              'Staff sign in with email and password and stay signed in on their device. Disabled accounts are signed out and cannot sign in again.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (staffAsync.isLoading && !staffAsync.hasValue)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: AppLoading(),
          )
        else if (staffAsync.hasError && !staffAsync.hasValue)
          AppErrorView(
            message: 'Could not load staff. ${describeError(staffAsync.error ?? '')}',
            onRetry: () => ref.invalidate(staffProvider),
          )
        else
          for (final member in staff)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.background,
                      child: Text(
                        member.name.trim().isEmpty
                            ? '?'
                            : member.name.trim()[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                member.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              StatusBadge(
                                label: member.role.label,
                                foreground: member.isOwner
                                    ? AppColors.blue
                                    : AppColors.inkMuted,
                                background: member.isOwner
                                    ? AppColors.blueSoft
                                    : AppColors.background,
                              ),
                              if (!member.active)
                                const StatusBadge(
                                  label: 'Disabled',
                                  foreground: AppColors.red,
                                  background: AppColors.redSoft,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            member.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (member.uid == me?.uid)
                      const StatusBadge(
                        label: 'You',
                        foreground: AppColors.green,
                        background: AppColors.greenSoft,
                      )
                    else
                      Tooltip(
                        message: member.active
                            ? 'Disable ${member.name}'
                            : 'Enable ${member.name}',
                        child: Switch(
                          value: member.active,
                          onChanged: (value) =>
                              _toggleActive(context, ref, member, value),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _AddStaffForm extends ConsumerStatefulWidget {
  const _AddStaffForm();

  @override
  ConsumerState<_AddStaffForm> createState() => _AddStaffFormState();
}

class _AddStaffFormState extends ConsumerState<_AddStaffForm> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  UserRole _role = UserRole.cashier;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    if (name.isEmpty || email.isEmpty) {
      setState(() => _error = 'Enter the name and email.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Password must have at least 6 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(staffActionsProvider).createStaff(
        name: name,
        email: email,
        password: password,
        role: _role,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = describeError(error);
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add staff', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'The staff member signs in with this email and password. Share the password with them directly.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Full name'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _password,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Password (minimum 6 characters)',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role'),
              items: [
                for (final role in UserRole.values)
                  DropdownMenuItem(value: role, child: Text(role.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _role = value);
              },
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
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Cancel',
                    tone: AppButtonTone.secondary,
                    height: 48,
                    expand: true,
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'Create account',
                    height: 48,
                    expand: true,
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
