import 'local_store.dart';

/// Demo accounts used only in Local Mode.
///
/// In Firebase mode the first Owner is created from the login screen and the
/// menu is seeded into Firestore from the signed-in device (see
/// MenuRepository.ensureSeeded).
abstract final class LocalSeed {
  static const ownerEmail = 'owner@shawarmacraver.com';
  static const ownerPassword = 'owner123';
  static const cashierEmail = 'cashier@shawarmacraver.com';
  static const cashierPassword = 'cashier123';
  static const chefEmail = 'chef@shawarmacraver.com';
  static const chefPassword = 'chef123';

  static Future<void> ensure(LocalStore store) async {
    if (!store.isFlagSet(StoreKeys.seedUsersFlag)) {
      final now = DateTime.now().toIso8601String();
      await store.writeList(StoreKeys.users, [
        {
          'uid': 'user_owner',
          'name': 'Owner',
          'email': ownerEmail,
          'role': 'owner',
          'active': true,
          'createdAt': now,
          'password': ownerPassword,
        },
        {
          'uid': 'user_cashier',
          'name': 'Cashier',
          'email': cashierEmail,
          'role': 'cashier',
          'active': true,
          'createdAt': now,
          'password': cashierPassword,
        },
        {
          'uid': 'user_chef',
          'name': 'Chef',
          'email': chefEmail,
          'role': 'chef',
          'active': true,
          'createdAt': now,
          'password': chefPassword,
        },
      ]);
      await store.setFlag(StoreKeys.seedUsersFlag);
    }
  }
}
