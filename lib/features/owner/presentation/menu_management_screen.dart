import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../menu/domain/menu_item.dart';
import '../../menu/presentation/menu_providers.dart';

/// Owner menu management: add, edit, price variants, availability and delete.
class MenuManagementScreen extends ConsumerStatefulWidget {
  const MenuManagementScreen({super.key});

  @override
  ConsumerState<MenuManagementScreen> createState() =>
      _MenuManagementScreenState();
}

class _MenuManagementScreenState extends ConsumerState<MenuManagementScreen> {
  MenuCategory? _filter;

  Future<void> _openEditor(MenuItem? item, int nextSortOrder) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _MenuItemEditor(item: item, nextSortOrder: nextSortOrder),
        ),
      ),
    );
    if (saved == true && mounted) {
      showAppSnack(context, item == null ? 'Menu item added.' : 'Menu item updated.');
    }
  }

  Future<void> _toggleAvailability(MenuItem item, bool available) async {
    try {
      await ref
          .read(menuRepositoryProvider)
          .upsertItem(item.copyWith(isAvailable: available));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(error), isError: true);
    }
  }

  Future<void> _delete(MenuItem item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${item.name}?',
      message:
          'The item is removed from the menu. Past orders keep their item names and prices.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(menuRepositoryProvider).deleteItem(item.id);
      if (mounted) showAppSnack(context, '${item.name} deleted.');
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(menuProvider);
    final allItems = menuAsync.value ?? const <MenuItem>[];
    final items = _filter == null
        ? allItems
        : allItems.where((item) => item.category == _filter).toList();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
                  'Menu management',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${allItems.length} items · variants are priced per product instead of duplicate products',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            AppButton(
              label: 'Add item',
              icon: Icons.add,
              height: 44,
              onPressed: () => _openEditor(null, allItems.length),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
            for (final category in MenuCategory.values)
              ChoiceChip(
                label: Text(category.label),
                selected: _filter == category,
                onSelected: (_) => setState(() => _filter = category),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (menuAsync.isLoading && !menuAsync.hasValue)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: AppLoading(),
          )
        else if (menuAsync.hasError && !menuAsync.hasValue)
          AppErrorView(
            message: 'Could not load the menu. ${describeError(menuAsync.error ?? '')}',
            onRetry: () => ref.invalidate(menuProvider),
          )
        else if (items.isEmpty)
          const AppCard(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: EmptyState(
              icon: Icons.restaurant_menu_outlined,
              title: 'No items here',
              message: 'Tap Add item to create the first product in this category.',
            ),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (!item.isAvailable) ...[
                                const SizedBox(width: AppSpacing.sm),
                                const StatusBadge(
                                  label: 'Unavailable',
                                  foreground: AppColors.red,
                                  background: AppColors.redSoft,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.category.label,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.variants
                                .map(
                                  (variant) =>
                                      '${variant.label} ${formatMoney(variant.price)}',
                                )
                                .join('  ·  '),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.inkMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit ${item.name}',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => _openEditor(item, item.sortOrder),
                    ),
                    Tooltip(
                      message: item.isAvailable
                          ? 'Mark ${item.name} unavailable'
                          : 'Mark ${item.name} available',
                      child: Switch(
                        value: item.isAvailable,
                        onChanged: (value) => _toggleAvailability(item, value),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete ${item.name}',
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () => _delete(item),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _VariantDraft {
  _VariantDraft({required this.id, String label = '', String price = ''})
    : label = TextEditingController(text: label),
      price = TextEditingController(text: price);

  final String id;
  final TextEditingController label;
  final TextEditingController price;

  void dispose() {
    label.dispose();
    price.dispose();
  }
}

class _MenuItemEditor extends ConsumerStatefulWidget {
  const _MenuItemEditor({required this.item, required this.nextSortOrder});

  final MenuItem? item;
  final int nextSortOrder;

  @override
  ConsumerState<_MenuItemEditor> createState() => _MenuItemEditorState();
}

class _MenuItemEditorState extends ConsumerState<_MenuItemEditor> {
  late final TextEditingController _name;
  late MenuCategory _category;
  late bool _available;
  late List<_VariantDraft> _variants;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _category = item?.category ?? MenuCategory.rolls;
    _available = item?.isAvailable ?? true;
    if (item != null && item.variants.isNotEmpty) {
      _variants = [
        for (final variant in item.variants)
          _VariantDraft(
            id: variant.id,
            label: variant.label,
            price: _priceText(variant.price),
          ),
      ];
    } else {
      _variants = [
        _VariantDraft(id: newId('var'), label: 'Regular', price: ''),
      ];
    }
  }

  String _priceText(double price) =>
      price == price.roundToDouble() ? price.toStringAsFixed(0) : price.toString();

  @override
  void dispose() {
    _name.dispose();
    for (final draft in _variants) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addVariant() {
    setState(() {
      _variants.add(_VariantDraft(id: newId('var')));
    });
  }

  void _removeVariant(int index) {
    if (_variants.length <= 1) return;
    setState(() {
      _variants.removeAt(index).dispose();
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the item name.');
      return;
    }
    final variants = <MenuVariant>[];
    for (final draft in _variants) {
      final label = draft.label.text.trim();
      if (label.isEmpty) {
        setState(() => _error = 'Every variant needs a name.');
        return;
      }
      final price = double.tryParse(draft.price.text.trim());
      if (price == null || price < 0) {
        setState(() => _error = 'Enter a valid price for "$label".');
        return;
      }
      variants.add(MenuVariant(id: draft.id, label: label, price: price));
    }
    if (variants.isEmpty) {
      setState(() => _error = 'Add at least one variant.');
      return;
    }
    final itemId =
        widget.item?.id ?? '${_category.name}-${newId('item')}';
    final item = MenuItem(
      id: itemId,
      name: name,
      category: _category,
      variants: variants,
      isAvailable: _available,
      sortOrder: widget.item?.sortOrder ?? widget.nextSortOrder,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(menuRepositoryProvider).upsertItem(item);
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
    final isNew = widget.item == null;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew ? 'Add menu item' : 'Edit menu item',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Item name'),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<MenuCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final category in MenuCategory.values)
                  DropdownMenuItem(value: category, child: Text(category.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Variants and prices',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: _addVariant,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add variant'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            for (var i = 0; i < _variants.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _variants[i].label,
                        decoration: const InputDecoration(
                          labelText: 'Variant name',
                          hintText: 'Regular',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _variants[i].price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Price',
                          prefixText: '₹ ',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove variant',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _variants.length > 1
                          ? () => _removeVariant(i)
                          : null,
                    ),
                  ],
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Available on the ordering screen',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              value: _available,
              onChanged: (value) => setState(() => _available = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoticeBox(
                icon: Icons.error_outline,
                message: _error!,
                foreground: AppColors.red,
                background: AppColors.redSoft,
                border: const Color(0xFFFECACA),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: isNew ? 'Add item' : 'Save changes',
                  height: 44,
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
