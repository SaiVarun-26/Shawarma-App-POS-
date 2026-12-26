import 'menu_item.dart';

/// Seed data for the Shawarma Craver menu.
///
/// Prices are an editable starting point. The Owner can change names, variants
/// and prices from Menu Management; the app never overwrites an existing menu.
List<MenuItem> buildSeedMenu() {
  final items = <MenuItem>[];
  var sortOrder = 0;

  void add(MenuCategory category, String name, List<(String, double)> variants) {
    final slug = _slug(name);
    final itemId = '${category.name}-$slug';
    items.add(
      MenuItem(
        id: itemId,
        name: name,
        category: category,
        sortOrder: sortOrder++,
        variants: [
          for (var i = 0; i < variants.length; i++)
            MenuVariant(
              id: '${itemId}_${_slug(variants[i].$1)}',
              label: variants[i].$1,
              price: variants[i].$2,
            ),
        ],
      ),
    );
  }

  const rollVariants = ['Arabian', 'Regular', 'Full Meat'];
  const plateVariants = ['Regular', 'Full Meat', 'Jumbo', 'Jumbo Full Meat'];

  // Rolls
  add(MenuCategory.rolls, 'Chicken Shawarma Roll', [
    (rollVariants[0], 99),
    (rollVariants[1], 129),
    (rollVariants[2], 169),
  ]);
  add(MenuCategory.rolls, 'Special Chicken Shawarma Roll', [
    (rollVariants[0], 119),
    (rollVariants[1], 149),
    (rollVariants[2], 189),
  ]);
  add(MenuCategory.rolls, 'Mexican Shawarma Roll', [
    (rollVariants[0], 119),
    (rollVariants[1], 149),
    (rollVariants[2], 189),
  ]);
  add(MenuCategory.rolls, 'Peri Peri Shawarma Roll', [
    (rollVariants[0], 119),
    (rollVariants[1], 149),
    (rollVariants[2], 189),
  ]);
  add(MenuCategory.rolls, 'Cheese Shawarma Roll', [
    (rollVariants[0], 139),
    (rollVariants[1], 169),
    (rollVariants[2], 209),
  ]);
  add(MenuCategory.rolls, 'Paneer Shawarma Roll', [
    (rollVariants[0], 109),
    (rollVariants[1], 139),
    (rollVariants[2], 179),
  ]);

  // Plates
  add(MenuCategory.plates, 'Chicken Shawarma Plate', [
    (plateVariants[0], 149),
    (plateVariants[1], 199),
    (plateVariants[2], 249),
    (plateVariants[3], 299),
  ]);
  add(MenuCategory.plates, 'Special Chicken Shawarma Plate', [
    (plateVariants[0], 169),
    (plateVariants[1], 219),
    (plateVariants[2], 269),
    (plateVariants[3], 329),
  ]);
  add(MenuCategory.plates, 'Mexican Shawarma Plate', [
    (plateVariants[0], 169),
    (plateVariants[1], 219),
    (plateVariants[2], 269),
    (plateVariants[3], 329),
  ]);
  add(MenuCategory.plates, 'Paneer Shawarma Plate', [
    (plateVariants[0], 159),
    (plateVariants[1], 209),
    (plateVariants[2], 259),
    (plateVariants[3], 309),
  ]);

  // Grills
  add(MenuCategory.grills, 'Chicken Tikka Grill', [('Regular', 179), ('Full', 299)]);
  add(MenuCategory.grills, 'Paneer Tikka Grill', [('Regular', 169), ('Full', 289)]);
  add(MenuCategory.grills, 'Chicken Seekh Grill', [('Regular', 189), ('Full', 319)]);
  add(MenuCategory.grills, 'Chicken Wings Grill', [('Regular', 159), ('Full', 279)]);
  add(MenuCategory.grills, 'Mixed Grill Platter', [('Regular', 299), ('Full', 499)]);

  // Tandoori
  add(MenuCategory.tandoori, 'Tandoori Chicken', [('Half', 179), ('Full', 319)]);
  add(MenuCategory.tandoori, 'Chicken Tikka Tandoori', [('Half', 169), ('Full', 299)]);
  add(MenuCategory.tandoori, 'Chicken Malai Tikka', [('Half', 189), ('Full', 329)]);
  add(MenuCategory.tandoori, 'Paneer Tikka Tandoori', [('Half', 159), ('Full', 279)]);

  // BBQ
  add(MenuCategory.bbq, 'BBQ Chicken', [('Half', 199), ('Full', 359)]);
  add(MenuCategory.bbq, 'BBQ Chicken Tikka', [('Half', 189), ('Full', 329)]);
  add(MenuCategory.bbq, 'BBQ Chicken Wings', [('Half', 169), ('Full', 299)]);
  add(MenuCategory.bbq, 'BBQ Paneer Tikka', [('Half', 169), ('Full', 289)]);

  // Kebabs
  add(MenuCategory.kebabs, 'Chicken Seekh Kebab', [('6 Pcs', 149), ('12 Pcs', 279)]);
  add(MenuCategory.kebabs, 'Chicken Reshmi Kebab', [('6 Pcs', 159), ('12 Pcs', 299)]);
  add(MenuCategory.kebabs, 'Mutton Seekh Kebab', [('6 Pcs', 199), ('12 Pcs', 379)]);
  add(MenuCategory.kebabs, 'Paneer Seekh Kebab', [('6 Pcs', 139), ('12 Pcs', 259)]);

  // Special Combos
  add(MenuCategory.specialCombos, 'Shawarma + Fries + Drink Combo', [('Combo', 199)]);
  add(MenuCategory.specialCombos, 'Double Shawarma Combo', [('Combo', 279)]);
  add(MenuCategory.specialCombos, 'Grill + Mojito Combo', [('Combo', 329)]);
  add(MenuCategory.specialCombos, 'Tandoori + Mojito Combo', [('Combo', 349)]);
  add(MenuCategory.specialCombos, 'Family Shawarma Platter', [('Serves 4', 599)]);

  // Quick Bites
  add(MenuCategory.quickBites, 'French Fries', [('Regular', 89)]);
  add(MenuCategory.quickBites, 'Peri Peri Fries', [('Regular', 109)]);
  add(MenuCategory.quickBites, 'Cheese Loaded Fries', [('Regular', 139)]);
  add(MenuCategory.quickBites, 'Chicken Nuggets', [('Regular', 129)]);
  add(MenuCategory.quickBites, 'Chicken Popcorn', [('Regular', 139)]);
  add(MenuCategory.quickBites, 'Cheese Garlic Bread', [('Regular', 129)]);

  // Mojitos
  add(MenuCategory.mojitos, 'Classic Mint Mojito', [('Regular', 79)]);
  add(MenuCategory.mojitos, 'Watermelon Mojito', [('Regular', 89)]);
  add(MenuCategory.mojitos, 'Blue Curacao Mojito', [('Regular', 89)]);
  add(MenuCategory.mojitos, 'Strawberry Mojito', [('Regular', 89)]);
  add(MenuCategory.mojitos, 'Green Apple Mojito', [('Regular', 89)]);

  return items;
}

String _slug(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}
