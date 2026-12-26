import 'menu_item.dart';

/// Version of the seeded Shawarma Craver menu.
///
/// Bump this number when the menu data changes. On the next sign-in the menu
/// collection is replaced with [buildSeedMenu] when the stored version is
/// lower. Owner edits are never overwritten while the version is current.
const int menuSeedVersion = 2;

/// The complete Shawarma Craver menu: 54 products in 9 categories.
///
/// This is only the seed data for the Firestore `menu` collection. Every
/// screen loads the menu from the repository, so the Owner can edit prices,
/// variants, availability, categories and order without an app update.
List<MenuItem> buildSeedMenu() {
  final items = <MenuItem>[];
  var displayOrder = 0;

  void add(
    String category,
    String name,
    List<(String, double)> variants, {
    String description = '',
  }) {
    displayOrder += 1;
    final itemId = '${_slug(category)}-${_slug(name)}';
    items.add(
      MenuItem(
        id: itemId,
        category: category,
        name: name,
        description: description,
        available: true,
        displayOrder: displayOrder,
        variants: [
          for (final variant in variants)
            MenuVariant(variantName: variant.$1, price: variant.$2),
        ],
      ),
    );
  }

  const rollVariants = ['Regular Roll', 'Full Meat Roll'];
  const plateVariants = [
    'Regular Plate',
    'Full Meat Plate',
    'Jumbo Regular Plate',
    'Jumbo Full Meat Plate',
  ];
  const portionVariants = ['Quarter', 'Half', 'Full'];
  const singleVariant = 'Regular';

  // ---------------------------------------------------------------------------
  // Rolls: 16 products, two variants each.
  // ---------------------------------------------------------------------------
  const rolls = MenuCategories.rolls;
  add(rolls, "Craver's Special", [(rollVariants[0], 150), (rollVariants[1], 180)]);
  add(rolls, 'Arabian', [(rollVariants[0], 100), (rollVariants[1], 120)]);
  add(rolls, 'BBQ', [(rollVariants[0], 120), (rollVariants[1], 140)]);
  add(rolls, 'Peri Peri', [(rollVariants[0], 120), (rollVariants[1], 140)]);
  add(rolls, 'Spicy Fiery', [(rollVariants[0], 120), (rollVariants[1], 140)]);
  add(rolls, 'Jalapeno Tango', [(rollVariants[0], 120), (rollVariants[1], 140)]);
  add(rolls, 'Cheesy Jalapeno', [(rollVariants[0], 130), (rollVariants[1], 150)]);
  add(rolls, 'Chilly Cheese', [(rollVariants[0], 130), (rollVariants[1], 150)]);
  add(rolls, 'Melted Cheese', [(rollVariants[0], 130), (rollVariants[1], 150)]);
  add(rolls, 'Mexican Cheese', [(rollVariants[0], 130), (rollVariants[1], 150)]);
  add(rolls, 'Mint Cheese', [(rollVariants[0], 130), (rollVariants[1], 150)]);
  add(rolls, 'Thousand Island', [(rollVariants[0], 140), (rollVariants[1], 160)]);
  add(rolls, 'Tandoori Mayo', [(rollVariants[0], 140), (rollVariants[1], 160)]);
  add(rolls, 'Golden Shawarma', [(rollVariants[0], 140), (rollVariants[1], 160)]);
  add(rolls, 'Triangle Love Story', [(rollVariants[0], 140), (rollVariants[1], 160)]);
  add(rolls, 'Chipotle Southwest', [(rollVariants[0], 140), (rollVariants[1], 160)]);

  // ---------------------------------------------------------------------------
  // Plates: 16 products, four variants each.
  // ---------------------------------------------------------------------------
  const plates = MenuCategories.plates;
  add(plates, "Craver's Special", [
    (plateVariants[0], 220),
    (plateVariants[1], 260),
    (plateVariants[2], 260),
    (plateVariants[3], 300),
  ]);
  add(plates, 'Arabian', [
    (plateVariants[0], 170),
    (plateVariants[1], 200),
    (plateVariants[2], 210),
    (plateVariants[3], 240),
  ]);
  add(plates, 'BBQ', [
    (plateVariants[0], 180),
    (plateVariants[1], 210),
    (plateVariants[2], 220),
    (plateVariants[3], 250),
  ]);
  add(plates, 'Peri Peri', [
    (plateVariants[0], 180),
    (plateVariants[1], 210),
    (plateVariants[2], 220),
    (plateVariants[3], 250),
  ]);
  add(plates, 'Spicy Fiery', [
    (plateVariants[0], 180),
    (plateVariants[1], 210),
    (plateVariants[2], 220),
    (plateVariants[3], 250),
  ]);
  add(plates, 'Jalapeno Tango', [
    (plateVariants[0], 190),
    (plateVariants[1], 220),
    (plateVariants[2], 230),
    (plateVariants[3], 260),
  ]);
  add(plates, 'Cheesy Jalapeno', [
    (plateVariants[0], 200),
    (plateVariants[1], 230),
    (plateVariants[2], 240),
    (plateVariants[3], 270),
  ]);
  add(plates, 'Chilly Cheese', [
    (plateVariants[0], 200),
    (plateVariants[1], 230),
    (plateVariants[2], 240),
    (plateVariants[3], 270),
  ]);
  add(plates, 'Melted Cheese', [
    (plateVariants[0], 200),
    (plateVariants[1], 230),
    (plateVariants[2], 240),
    (plateVariants[3], 270),
  ]);
  add(plates, 'Mexican Cheese', [
    (plateVariants[0], 200),
    (plateVariants[1], 230),
    (plateVariants[2], 240),
    (plateVariants[3], 270),
  ]);
  add(plates, 'Mint Cheese', [
    (plateVariants[0], 200),
    (plateVariants[1], 230),
    (plateVariants[2], 240),
    (plateVariants[3], 270),
  ]);
  add(plates, 'Thousand Island', [
    (plateVariants[0], 210),
    (plateVariants[1], 240),
    (plateVariants[2], 250),
    (plateVariants[3], 280),
  ]);
  add(plates, 'Tandoori Mayo', [
    (plateVariants[0], 210),
    (plateVariants[1], 240),
    (plateVariants[2], 250),
    (plateVariants[3], 280),
  ]);
  add(plates, 'Golden Shawarma', [
    (plateVariants[0], 210),
    (plateVariants[1], 240),
    (plateVariants[2], 250),
    (plateVariants[3], 280),
  ]);
  add(plates, 'Triangle Love Story', [
    (plateVariants[0], 210),
    (plateVariants[1], 240),
    (plateVariants[2], 250),
    (plateVariants[3], 280),
  ]);
  add(plates, 'Chipotle Southwest', [
    (plateVariants[0], 210),
    (plateVariants[1], 240),
    (plateVariants[2], 250),
    (plateVariants[3], 280),
  ]);

  // ---------------------------------------------------------------------------
  // Grills: 3 products, Quarter / Half / Full.
  // ---------------------------------------------------------------------------
  const grills = MenuCategories.grills;
  add(grills, 'Regular Grill', [
    (portionVariants[0], 150),
    (portionVariants[1], 260),
    (portionVariants[2], 460),
  ]);
  add(grills, 'Peri Peri Grill', [
    (portionVariants[0], 160),
    (portionVariants[1], 270),
    (portionVariants[2], 470),
  ]);
  add(grills, 'Craver Spl Grill', [
    (portionVariants[0], 170),
    (portionVariants[1], 280),
    (portionVariants[2], 480),
  ]);

  // ---------------------------------------------------------------------------
  // Tandoori: 3 products, Quarter / Half / Full.
  // ---------------------------------------------------------------------------
  const tandoori = MenuCategories.tandoori;
  add(tandoori, 'Regular Tandoori', [
    (portionVariants[0], 140),
    (portionVariants[1], 250),
    (portionVariants[2], 450),
  ]);
  add(tandoori, 'Spiced Tandoori', [
    (portionVariants[0], 150),
    (portionVariants[1], 260),
    (portionVariants[2], 460),
  ]);
  add(tandoori, 'Craver Spl Tandoori', [
    (portionVariants[0], 160),
    (portionVariants[1], 270),
    (portionVariants[2], 470),
  ]);

  // ---------------------------------------------------------------------------
  // BBQ: 3 products, Quarter / Half / Full.
  // ---------------------------------------------------------------------------
  const bbq = MenuCategories.bbq;
  add(bbq, 'Regular BBQ', [
    (portionVariants[0], 140),
    (portionVariants[1], 250),
    (portionVariants[2], 450),
  ]);
  add(bbq, 'Peri Peri BBQ', [
    (portionVariants[0], 150),
    (portionVariants[1], 260),
    (portionVariants[2], 460),
  ]);
  add(bbq, 'Craver Special BBQ', [
    (portionVariants[0], 160),
    (portionVariants[1], 270),
    (portionVariants[2], 470),
  ]);

  // ---------------------------------------------------------------------------
  // Kebabs: 3 single-variant products.
  // ---------------------------------------------------------------------------
  const kebabs = MenuCategories.kebabs;
  add(kebabs, 'Hariyali Kebab', [(singleVariant, 100)]);
  add(kebabs, 'Tandoori Kebab', [(singleVariant, 100)]);
  add(kebabs, 'Pepper Kebab', [(singleVariant, 100)]);

  // ---------------------------------------------------------------------------
  // Special Combos: 3 single-variant products.
  // ---------------------------------------------------------------------------
  const combos = MenuCategories.specialCombos;
  add(combos, 'Grill & Shawarma (¼ Grill + Regular Roll)', [(singleVariant, 220)]);
  add(combos, 'BBQ & Shawarma (¼ BBQ + Regular Roll)', [(singleVariant, 220)]);
  add(combos, 'Tandoori & Shawarma (¼ Tandoori + Regular Roll)', [(singleVariant, 210)]);

  // ---------------------------------------------------------------------------
  // Quick Bites: 3 single-variant products.
  // ---------------------------------------------------------------------------
  const quickBites = MenuCategories.quickBites;
  add(quickBites, 'Shawarma Loaded Nachos', [(singleVariant, 150)]);
  add(quickBites, "Lay's Shawarma", [(singleVariant, 50)]);
  add(quickBites, 'Cone Shawarma', [(singleVariant, 50)]);

  // ---------------------------------------------------------------------------
  // Mojitos: 4 single-variant products.
  // ---------------------------------------------------------------------------
  const mojitos = MenuCategories.mojitos;
  add(mojitos, 'Lemon Mint', [(singleVariant, 50)]);
  add(mojitos, 'Blue Lagoon', [(singleVariant, 50)]);
  add(mojitos, 'Mango Mint', [(singleVariant, 50)]);
  add(mojitos, 'Watermelon Mint', [(singleVariant, 50)]);

  return items;
}

String _slug(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r"['’]"), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}
