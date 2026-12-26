import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../domain/menu_item.dart';
import '../domain/menu_seed.dart';

/// Live menu stream from the repository (Firestore or local store).
final menuProvider = StreamProvider<List<MenuItem>>((ref) {
  return ref.watch(menuRepositoryProvider).watchMenu();
});

/// Menu items the cashier can order right now.
final availableMenuProvider = Provider<List<MenuItem>>((ref) {
  final items = ref.watch(menuProvider).value ?? const <MenuItem>[];
  return items.where((item) => item.available).toList();
});

/// Every category present in the menu, ordered by the lowest display order of
/// its items. Nothing is hardcoded: new Firestore categories appear here and
/// on the ordering screen automatically.
final menuCategoriesProvider = Provider<List<String>>((ref) {
  final items = ref.watch(menuProvider).value ?? const <MenuItem>[];
  return _orderedCategories(items);
});

/// Categories that have at least one available item, in menu order.
final posCategoriesProvider = Provider<List<String>>((ref) {
  final items = ref.watch(availableMenuProvider);
  return _orderedCategories(items);
});

List<String> _orderedCategories(List<MenuItem> items) {
  // Items arrive sorted by displayOrder, so the first item of a category
  // fixes the category position.
  final seen = <String>[];
  for (final item in items) {
    if (!seen.contains(item.category)) seen.add(item.category);
  }
  return seen;
}

final menuByCategoryProvider =
    Provider.family<List<MenuItem>, String>((ref, category) {
      return ref
          .watch(availableMenuProvider)
          .where((item) => item.category == category)
          .toList();
    });

/// Category the cashier selected on the ordering screen. Null means "use the
/// first category of the menu" (Rolls with the seeded menu).
class SelectedCategoryController extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String category) => state = category;
}

final selectedCategoryProvider =
    NotifierProvider<SelectedCategoryController, String?>(
      SelectedCategoryController.new,
    );

/// The category to show right now. Falls back to the first category when the
/// selected one no longer exists (for example after the Owner removed it).
final activeCategoryProvider = Provider<String?>((ref) {
  final categories = ref.watch(posCategoriesProvider);
  if (categories.isEmpty) return null;
  final selected = ref.watch(selectedCategoryProvider);
  if (selected != null && categories.contains(selected)) return selected;
  return categories.first;
});

/// Replaces the menu collection with the current seed when the stored seed
/// version is older (first run, or a placeholder menu from an older version).
Future<void> seedMenuIfNeeded(WidgetRef ref) async {
  await ref
      .read(menuRepositoryProvider)
      .ensureSeeded(buildSeedMenu(), version: menuSeedVersion);
}
