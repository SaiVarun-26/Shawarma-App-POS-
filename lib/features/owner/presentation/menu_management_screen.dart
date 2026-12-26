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

/// Owner menu management: add, edit, reorder, price variants, change category
/// and availability, or delete any product. Everything is stored in the menu
/// collection; no product, category or price is hardcoded in the UI.
class MenuManagementScreen extends ConsumerStatefulWidget {
  const MenuManagementScreen({super.key});

  @override
  ConsumerState<MenuManagementScreen> createState() =>
      _MenuManagementScreenState();
}

class _MenuManagementScreenState extends ConsumerState<MenuManagementScreen> {
  String? _filter;

  Future<void> _openEditor(MenuItem? item, int nextDisplayOrder) async {
    final saved = await showAppSheet<bool>(
      context,
      builder: (sheetContext) => _MenuItemEditor(
        item: item,
        nextDisplayOrder: nextDisplayOrder,
      ),
    );
    if (saved == true && mounted) {
      showAppSnack(
        context,
        item == null ? 'Menu item added.' : 'Menu item updated.',
      );
    }
  }

  Future<void> _toggleAvailability(MenuItem item, bool available) async {
    try {
      await ref
          .read(menuRepositoryProvider)
          .upsertItem(item.copyWith(available: available));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuAsync = ref.watch(menuProvider);
    final allItems = menuAsync.value ?? const <MenuItem>[];
    final categories = ref.watch(menuCategoriesProvider);
    final filter = _filter != null && categories.contains(_filter) ? _filter : null;
    final items = filter == null
        ? allItems
        : allItems.where((item) => item.category == filter).toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return ListView(
      padding: EdgeInsets.all(isPhone ? AppSpacing.md : AppSpacing.lg),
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
                  '${allItems.length} items · tap an item to edit its price, variants or category',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            AppButton(
              label: 'Add item',
              icon: Icons.add,
              height: 44,
              onPressed: () => _openEditor(null, allItems.length + 1),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              for (final category in categories) ...[
                const SizedBox(width: AppSpacing.sm),
                _FilterChip(
                  label: category,
                  selected: filter == category,
                  onTap: () => setState(() => _filter = category),
                ),
              ],
            ],
          ),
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
                onTap: () => _openEditor(item, item.displayOrder),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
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
                                item.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (!item.available)
                                const StatusBadge(
                                  label: 'Unavailable',
                                  foreground: AppColors.red,
                                  background: AppColors.redSoft,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.category} · order ${item.displayOrder}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.variants
                                .map(
                                  (variant) =>
                                      '${variant.variantName} ${formatMoney(variant.price)}',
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
                    Semantics(
                      label: item.available
                          ? 'Mark ${item.name} unavailable'
                          : 'Mark ${item.name} available',
                      child: Switch(
                        value: item.available,
                        onChanged: (value) => _toggleAvailability(item, value),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _VariantDraft {
  _VariantDraft({String name = '', String price = ''})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price);

  final TextEditingController name;
  final TextEditingController price;

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _MenuItemEditor extends ConsumerStatefulWidget {
  const _MenuItemEditor({required this.item, required this.nextDisplayOrder});

  final MenuItem? item;
  final int nextDisplayOrder;

  @override
  ConsumerState<_MenuItemEditor> createState() => _MenuItemEditorState();
}

class _MenuItemEditorState extends ConsumerState<_MenuItemEditor> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _displayOrder;
  late String _category;
  late bool _available;
  late List<_VariantDraft> _variants;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    final categories = ref.read(menuCategoriesProvider);
    _name = TextEditingController(text: item?.name ?? '');
    _description = TextEditingController(text: item?.description ?? '');
    _displayOrder = TextEditingController(
      text: '${item?.displayOrder ?? widget.nextDisplayOrder}',
    );
    _category = item?.category ?? (categories.isEmpty ? MenuCategories.rolls : categories.first);
    _available = item?.available ?? true;
    if (item != null && item.variants.isNotEmpty) {
      _variants = [
        for (final variant in item.variants)
          _VariantDraft(
            name: variant.variantName,
            price: _priceText(variant.price),
          ),
      ];
    } else {
      _variants = [_VariantDraft(name: 'Regular', price: '')];
    }
  }

  String _priceText(double price) =>
      price == price.roundToDouble() ? price.toStringAsFixed(0) : price.toString();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _displayOrder.dispose();
    for (final draft in _variants) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addVariant() {
    setState(() {
      _variants.add(_VariantDraft());
    });
  }

  void _removeVariant(int index) {
    if (_variants.length <= 1) return;
    setState(() {
      _variants.removeAt(index).dispose();
    });
  }

  Future<void> _changeCategory(List<String> categories) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Category'),
        children: [
          for (final category in categories)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(category),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  category,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: category == _category
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: category == _category
                        ? AppColors.primary
                        : AppColors.ink,
                  ),
                ),
              ),
            ),
          SimpleDialogOption(
            onPressed: () async {
              final created = await showTextPromptDialog(
                dialogContext,
                title: 'New category',
                label: 'Category name',
                confirmLabel: 'Use category',
              );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(created);
              }
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.add, size: 18, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'New category',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final canonical = categoryFromKey(picked);
    if (canonical == null || canonical.isEmpty) return;
    setState(() => _category = canonical);
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the item name.');
      return;
    }
    final variants = <MenuVariant>[];
    final usedNames = <String>{};
    for (final draft in _variants) {
      final variantName = draft.name.text.trim();
      if (variantName.isEmpty) {
        setState(() => _error = 'Every variant needs a name.');
        return;
      }
      if (!usedNames.add(variantName.toLowerCase())) {
        setState(() => _error = 'Variant names must be different.');
        return;
      }
      final price = double.tryParse(draft.price.text.trim());
      if (price == null || price < 0) {
        setState(() => _error = 'Enter a valid price for "$variantName".');
        return;
      }
      variants.add(MenuVariant(variantName: variantName, price: price));
    }
    if (variants.isEmpty) {
      setState(() => _error = 'Add at least one variant.');
      return;
    }
    final displayOrder = int.tryParse(_displayOrder.text.trim());
    if (displayOrder == null || displayOrder < 0) {
      setState(() => _error = 'Enter a valid display order (0 or higher).');
      return;
    }
    final itemId = widget.item?.id ?? '${_slug(_category)}-${newId('item')}';
    final item = MenuItem(
      id: itemId,
      name: name,
      category: _category,
      description: _description.text.trim(),
      imageUrl: widget.item?.imageUrl ?? '',
      variants: variants,
      available: _available,
      displayOrder: displayOrder,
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

  Future<void> _delete() async {
    final item = widget.item;
    if (item == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${item.name}?',
      message:
          'The item is removed from the menu. Past orders keep their item names and prices.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(menuRepositoryProvider).deleteItem(item.id);
      if (mounted) Navigator.of(context).pop(false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = describeError(error);
          _saving = false;
        });
      }
    }
  }

  String _slug(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r"['’]"), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  @override
  Widget build(BuildContext context) {
    final isNew = widget.item == null;
    final categories = ref.watch(menuCategoriesProvider);
    final allCategories = [
      ...categories,
      if (!categories.contains(_category)) _category,
    ];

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
            Text(
              isNew ? 'Add menu item' : 'Edit menu item',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Item name'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _description,
              textInputAction: TextInputAction.next,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => _changeCategory(allCategories),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Category',
                  suffixIcon: Icon(Icons.expand_more, size: 20),
                ),
                child: Text(
                  _category,
                  style: const TextStyle(fontSize: 15, color: AppColors.ink),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _displayOrder,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Display order',
                helperText: 'Lower numbers appear first on the ordering screen.',
              ),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _variants[i].name,
                        decoration: const InputDecoration(
                          labelText: 'Variant name',
                          hintText: 'Regular Roll',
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
            if (!isNew)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saving ? null : _delete,
                  style: TextButton.styleFrom(foregroundColor: AppColors.red),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Delete item'),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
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
                    label: isNew ? 'Add item' : 'Save changes',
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
