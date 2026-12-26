import 'dart:math' as math;

/// Canonical names of the restaurant's default categories, in the order they
/// appear on the ordering screen.
///
/// The menu is data-driven: categories and products come from the `menu`
/// collection. These names are only used to keep the classic order and
/// spelling when items are seeded or imported.
abstract final class MenuCategories {
  static const rolls = 'Rolls';
  static const plates = 'Plates';
  static const grills = 'Grills';
  static const tandoori = 'Tandoori';
  static const bbq = 'BBQ';
  static const kebabs = 'Kebabs';
  static const specialCombos = 'Special Combos';
  static const quickBites = 'Quick Bites';
  static const mojitos = 'Mojitos';

  static const defaults = [
    rolls,
    plates,
    grills,
    tandoori,
    bbq,
    kebabs,
    specialCombos,
    quickBites,
    mojitos,
  ];
}

/// Normalizes a category value from Firestore, a menu form or an import file
/// to its display name. Legacy keys (for example "quickBites") and common
/// spreadsheet short forms map to the canonical category names; any other
/// non-empty text is kept as a new custom category.
String? categoryFromKey(Object? key) {
  if (key == null) return null;
  final trimmed = key.toString().trim();
  if (trimmed.isEmpty) return null;
  final normalized = trimmed.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (normalized.isEmpty) return trimmed;
  return switch (normalized) {
    'rolls' || 'roll' || 'shawarmarolls' => MenuCategories.rolls,
    'plates' || 'plate' || 'shawarmaplates' => MenuCategories.plates,
    'grills' || 'grill' => MenuCategories.grills,
    'tandoori' || 'tandooris' => MenuCategories.tandoori,
    'bbq' || 'barbeque' || 'barbecue' => MenuCategories.bbq,
    'kebabs' || 'kebab' => MenuCategories.kebabs,
    'specialcombos' ||
    'specialcombo' ||
    'combos' ||
    'combo' => MenuCategories.specialCombos,
    'quickbites' || 'quickbite' || 'snacks' || 'sides' => MenuCategories.quickBites,
    'mojitos' || 'mojito' || 'beverages' || 'drinks' => MenuCategories.mojitos,
    _ => trimmed,
  };
}

/// A priced option of a menu item. Products use variants instead of duplicates.
///
/// Firestore shape: `{ variantName: string, price: number }`.
class MenuVariant {
  const MenuVariant({required this.variantName, required this.price});

  final String variantName;
  final double price;

  MenuVariant copyWith({String? variantName, double? price}) {
    return MenuVariant(
      variantName: variantName ?? this.variantName,
      price: price ?? this.price,
    );
  }

  Map<String, dynamic> toJson() => {'variantName': variantName, 'price': price};

  factory MenuVariant.fromJson(Map<String, dynamic> json) {
    // Falls back to the older "label" key so existing documents still load.
    final name =
        json['variantName'] ?? json['label'] ?? json['name'] ?? '';
    return MenuVariant(
      variantName: name.toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// One product of the menu. Firestore shape:
///
/// `{ id, category, name, description, imageUrl, available, displayOrder,
///    variants: [{ variantName, price }] }`
class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.variants,
    this.description = '',
    this.imageUrl = '',
    this.available = true,
    this.displayOrder = 0,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final String imageUrl;
  final bool available;
  final int displayOrder;
  final List<MenuVariant> variants;

  bool get hasMultipleVariants => variants.length > 1;

  double get startingPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.price).reduce(math.min);
  }

  MenuItem copyWith({
    String? name,
    String? category,
    String? description,
    String? imageUrl,
    List<MenuVariant>? variants,
    bool? available,
    int? displayOrder,
  }) {
    return MenuItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      variants: variants ?? this.variants,
      available: available ?? this.available,
      displayOrder: displayOrder ?? this.displayOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'name': name,
    'description': description,
    'imageUrl': imageUrl,
    'available': available,
    'displayOrder': displayOrder,
    'variants': variants.map((v) => v.toJson()).toList(),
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
      category: categoryFromKey(json['category']) ?? 'Other',
      description: json['description'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      available:
          json['available'] as bool? ?? json['isAvailable'] as bool? ?? true,
      displayOrder:
          (json['displayOrder'] as num?)?.toInt() ??
          (json['sortOrder'] as num?)?.toInt() ??
          0,
      variants: variants,
    );
  }
}
