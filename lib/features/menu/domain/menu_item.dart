import 'dart:math' as math;

/// Fixed top-navigation categories of the Shawarma Craver menu.
enum MenuCategory {
  rolls,
  plates,
  grills,
  tandoori,
  bbq,
  kebabs,
  specialCombos,
  quickBites,
  mojitos,
}

extension MenuCategoryX on MenuCategory {
  String get label => switch (this) {
    MenuCategory.rolls => 'Rolls',
    MenuCategory.plates => 'Plates',
    MenuCategory.grills => 'Grills',
    MenuCategory.tandoori => 'Tandoori',
    MenuCategory.bbq => 'BBQ',
    MenuCategory.kebabs => 'Kebabs',
    MenuCategory.specialCombos => 'Special Combos',
    MenuCategory.quickBites => 'Quick Bites',
    MenuCategory.mojitos => 'Mojitos',
  };
}

MenuCategory? menuCategoryFromKey(Object? key) {
  final normalized = key?.toString().trim().toLowerCase().replaceAll(
    RegExp(r'[^a-z]'),
    '',
  );
  if (normalized == null || normalized.isEmpty) return null;
  for (final category in MenuCategory.values) {
    if (category.name.toLowerCase() == normalized ||
        category.label.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '') ==
            normalized) {
      return category;
    }
  }
  // Common short forms used in spreadsheets.
  return switch (normalized) {
    'roll' || 'shawarmarolls' => MenuCategory.rolls,
    'plate' || 'shawarmaplates' => MenuCategory.plates,
    'grill' => MenuCategory.grills,
    'bbq' || 'barbeque' => MenuCategory.bbq,
    'kebab' => MenuCategory.kebabs,
    'specialcombo' || 'combos' || 'combo' => MenuCategory.specialCombos,
    'quickbite' || 'snacks' || 'sides' => MenuCategory.quickBites,
    'mojito' || 'beverages' || 'drinks' => MenuCategory.mojitos,
    _ => null,
  };
}

/// A priced option of a menu item. Products use variants instead of duplicates.
class MenuVariant {
  const MenuVariant({
    required this.id,
    required this.label,
    required this.price,
  });

  final String id;
  final String label;
  final double price;

  MenuVariant copyWith({String? label, double? price}) {
    return MenuVariant(id: id, label: label ?? this.label, price: price ?? this.price);
  }

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'price': price};

  factory MenuVariant.fromJson(Map<String, dynamic> json) {
    return MenuVariant(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.variants,
    this.isAvailable = true,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final MenuCategory category;
  final List<MenuVariant> variants;
  final bool isAvailable;
  final int sortOrder;

  bool get hasMultipleVariants => variants.length > 1;

  double get startingPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.price).reduce(math.min);
  }

  MenuItem copyWith({
    String? name,
    MenuCategory? category,
    List<MenuVariant>? variants,
    bool? isAvailable,
    int? sortOrder,
  }) {
    return MenuItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      variants: variants ?? this.variants,
      isAvailable: isAvailable ?? this.isAvailable,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'variants': variants.map((v) => v.toJson()).toList(),
    'isAvailable': isAvailable,
    'sortOrder': sortOrder,
  };

  factory MenuItem.fromJson(Map<String, dynamic> json, {String? id}) {
    final rawVariants = json['variants'];
    final variants = <MenuVariant>[];
    if (rawVariants is List) {
      for (final raw in rawVariants) {
        if (raw is Map) {
          variants.add(MenuVariant.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return MenuItem(
      id: id ?? (json['id'] as String? ?? ''),
      name: json['name'] as String? ?? '',
      category: menuCategoryFromKey(json['category']) ?? MenuCategory.rolls,
      variants: variants,
      isAvailable: json['isAvailable'] as bool? ?? true,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}
