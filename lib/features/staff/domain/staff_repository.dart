import '../../auth/domain/app_user.dart';

abstract interface class StaffRepository {
  /// All staff accounts. Owner only.
  Stream<List<AppUser>> watchStaff();

  /// Creates a staff sign-in account and its role profile. Owner only.
  Future<AppUser> createStaff({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  });

  /// Enables or disables a staff account. Owner only.
  Future<void> setStaffActive({required String uid, required bool active});

  /// Stores the device push token of a signed-in staff member.
  Future<void> updateFcmToken(String uid, String? token);
}
