import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../auth/domain/app_user.dart';
import '../domain/staff_repository.dart';

final staffProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(staffRepositoryProvider).watchStaff();
});

final staffActionsProvider = Provider<StaffActions>(StaffActions.new);

/// Staff management use cases. Owner only.
class StaffActions {
  StaffActions(this._ref);

  final Ref _ref;

  StaffRepository get _repository => _ref.read(staffRepositoryProvider);

  Future<AppUser> createStaff({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) {
    return _repository.createStaff(
      name: name,
      email: email,
      password: password,
      role: role,
    );
  }

  Future<void> setActive(AppUser staff, bool active) {
    return _repository.setStaffActive(uid: staff.uid, active: active);
  }
}
