import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../domain/menu_item.dart';
import '../domain/menu_seed.dart';

final menuProvider = StreamProvider<List<MenuItem>>((ref) {
  return ref.watch(menuRepositoryProvider).watchMenu();
});

final availableMenuProvider = Provider<List<MenuItem>>((ref) {
  final items = ref.watch(menuProvider).value ?? const <MenuItem>[];
  return items.where((item) => item.isAvailable).toList();
});

final menuByCategoryProvider =
    Provider.family<List<MenuItem>, MenuCategory>((ref, category) {
      return ref
          .watch(availableMenuProvider)
          .where((item) => item.category == category)
          .toList();
    });

/// Top navigation category selected in the cashier ordering screen.
class SelectedCategoryController extends Notifier<MenuCategory> {
  @override
  MenuCategory build() => MenuCategory.rolls;

  void select(MenuCategory category) => state = category;
}

final selectedCategoryProvider =
    NotifierProvider<SelectedCategoryController, MenuCategory>(
      SelectedCategoryController.new,
    );

/// Writes the seed menu when the menu collection is still empty.
Future<void> seedMenuIfEmpty(WidgetRef ref) async {
  await ref.read(menuRepositoryProvider).ensureSeeded(buildSeedMenu());
}
