import 'menu_item.dart';

abstract interface class MenuRepository {
  /// All menu items, including items that are currently unavailable.
  Stream<List<MenuItem>> watchMenu();

  /// Replaces the menu collection with [seed] when the stored seed version is
  /// lower than [version]. Used to seed the menu and to replace an older
  /// placeholder menu. Owner edits stay untouched while the version is current.
  Future<void> ensureSeeded(List<MenuItem> seed, {required int version});

  Future<void> upsertItem(MenuItem item);

  Future<void> deleteItem(String itemId);
}
