import 'menu_item.dart';

abstract interface class MenuRepository {
  /// All menu items, including items that are currently unavailable.
  Stream<List<MenuItem>> watchMenu();

  /// Writes the seed menu when the menu collection is empty.
  Future<void> ensureSeeded(List<MenuItem> seed);

  Future<void> upsertItem(MenuItem item);

  Future<void> deleteItem(String itemId);
}
