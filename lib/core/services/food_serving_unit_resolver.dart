/// Model for a real-world portion unit (e.g., 1 Egg = 50g, 1 Roti = 45g, 1 Cup Chai = 180ml).
class FoodServingUnit {
  final String id;
  final String singularName;
  final String pluralName;
  final String icon;
  final double gramsPerUnit;
  final double defaultAmount;
  final List<double> presets;
  final double step;
  final bool isLiquid;

  const FoodServingUnit({
    required this.id,
    required this.singularName,
    required this.pluralName,
    required this.icon,
    required this.gramsPerUnit,
    this.defaultAmount = 1.0,
    required this.presets,
    this.step = 1.0,
    this.isLiquid = false,
  });

  /// Formats quantity cleanly (e.g. 1, 1.5, 2).
  String formatAmount(double amount) {
    if (amount == amount.roundToDouble()) {
      return amount.toInt().toString();
    }
    return amount.toStringAsFixed(1);
  }

  /// Returns localized unit label according to quantity (e.g. 1 egg vs 2 eggs).
  String getUnitLabel(double amount) {
    if (id == 'g' || id == 'ml') return id;
    return (amount == 1.0) ? singularName.toLowerCase() : pluralName.toLowerCase();
  }

  /// Compact chip title (e.g. "Egg (50g)" or "Cup (180ml)" or "Grams (g)").
  String get chipTitle {
    if (id == 'g') return 'Grams (g)';
    if (id == 'ml') return 'Milliliters (ml)';
    final weightStr = '${gramsPerUnit.round()}${isLiquid ? 'ml' : 'g'}';
    return '$singularName ($weightStr)';
  }
}

/// Intelligently resolves real-world natural portion units for any food
/// based on food name and category.
class FoodServingUnitResolver {
  const FoodServingUnitResolver._();

  static List<FoodServingUnit> resolve(
    String foodName, {
    String category = '',
    String baseServingLabel = '',
  }) {
    final name = foodName.toLowerCase().trim();
    final cat = category.toLowerCase().trim();
    final isBaseMl = baseServingLabel.toLowerCase().contains('ml') ||
        cat.contains('beverage') ||
        cat.contains('drink');

    // 1. EGGS (Boiled eggs, fried egg, omelette, anda, etc.)
    if (name.contains('egg') ||
        name.contains('anda') ||
        name.contains('omlet') ||
        name.contains('omelet')) {
      final double eggGrams = name.contains('white') ? 33.0 : 50.0;
      return [
        FoodServingUnit(
          id: 'egg',
          singularName: 'Egg',
          pluralName: 'Eggs',
          icon: '🥚',
          gramsPerUnit: eggGrams,
          defaultAmount: 1.0,
          presets: const [1.0, 2.0, 3.0, 4.0, 5.0],
          step: 1.0,
        ),
        const FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 100.0,
          presets: [30.0, 50.0, 100.0, 150.0, 200.0],
          step: 5.0,
        ),
      ];
    }

    // 2. ROTI / CHAPATI / PARATHA / NAAN / PURI / FLATBREADS
    if (name.contains('roti') ||
        name.contains('chapati') ||
        name.contains('phulka') ||
        name.contains('paratha') ||
        name.contains('naan') ||
        name.contains('puri') ||
        name.contains('poori') ||
        name.contains('tortilla') ||
        name.contains('kulcha')) {
      String unitName = 'Roti';
      String pluralName = 'Rotis';
      double grams = 45.0; // 1 medium home whole wheat roti is ~40-45g
      List<double> presets = const [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
      double defaultAmount = 1.0;

      if (name.contains('paratha')) {
        unitName = 'Paratha';
        pluralName = 'Parathas';
        grams = 75.0;
      } else if (name.contains('naan') || name.contains('kulcha')) {
        unitName = 'Naan';
        pluralName = 'Naans';
        grams = 100.0;
        presets = const [0.5, 1.0, 1.5, 2.0];
      } else if (name.contains('puri') || name.contains('poori')) {
        unitName = 'Puri';
        pluralName = 'Puris';
        grams = 35.0;
        presets = const [1.0, 2.0, 3.0, 4.0, 5.0];
        defaultAmount = 2.0;
      }

      return [
        FoodServingUnit(
          id: 'flatbread',
          singularName: unitName,
          pluralName: pluralName,
          icon: '🫓',
          gramsPerUnit: grams,
          defaultAmount: defaultAmount,
          presets: presets,
          step: 0.5,
        ),
        const FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 100.0,
          presets: [45.0, 75.0, 100.0, 150.0, 200.0],
          step: 5.0,
        ),
      ];
    }

    // 3. CHAI / TEA / COFFEE (Doodh patti chai, Karak chai, Green tea, Coffee, Latte, etc.)
    if (name.contains('chai') ||
        name.contains('tea') ||
        name.contains('doodh patti') ||
        name.contains('coffee') ||
        name.contains('latte') ||
        name.contains('cappuccino') ||
        name.contains('kahwa') ||
        name.contains('espresso') ||
        name.contains('mocha')) {
      return const [
        FoodServingUnit(
          id: 'cup',
          singularName: 'Cup',
          pluralName: 'Cups',
          icon: '☕',
          gramsPerUnit: 180.0, // Standard tea cup = 180 ml
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0, 3.0],
          step: 0.5,
          isLiquid: true,
        ),
        FoodServingUnit(
          id: 'mug',
          singularName: 'Mug',
          pluralName: 'Mugs',
          icon: '☕',
          gramsPerUnit: 250.0, // Mug = 250 ml
          defaultAmount: 1.0,
          presets: [1.0, 1.5, 2.0],
          step: 0.5,
          isLiquid: true,
        ),
        FoodServingUnit(
          id: 'ml',
          singularName: 'ml',
          pluralName: 'ml',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 180.0,
          presets: [100.0, 150.0, 180.0, 250.0, 350.0],
          step: 10.0,
          isLiquid: true,
        ),
      ];
    }

    // 4. MILK / JUICE / WATER / LASSI / SHAKES / LIQUIDS / BEVERAGES
    if (name.contains('milk') ||
        name.contains('doodh') ||
        name.contains('juice') ||
        name.contains('lassi') ||
        name.contains('shake') ||
        name.contains('smoothie') ||
        name.contains('water') ||
        name.contains('soda') ||
        name.contains('coke') ||
        name.contains('pepsi') ||
        isBaseMl) {
      return const [
        FoodServingUnit(
          id: 'glass',
          singularName: 'Glass',
          pluralName: 'Glasses',
          icon: '🥛',
          gramsPerUnit: 250.0, // Standard glass = 250 ml
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
          isLiquid: true,
        ),
        FoodServingUnit(
          id: 'cup',
          singularName: 'Cup',
          pluralName: 'Cups',
          icon: '☕',
          gramsPerUnit: 200.0,
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
          isLiquid: true,
        ),
        FoodServingUnit(
          id: 'ml',
          singularName: 'ml',
          pluralName: 'ml',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 250.0,
          presets: [100.0, 200.0, 250.0, 350.0, 500.0],
          step: 10.0,
          isLiquid: true,
        ),
      ];
    }

    // 5. BREAD / TOAST / SLICES
    if (name.contains('bread') || name.contains('toast') || name.contains('slice')) {
      return const [
        FoodServingUnit(
          id: 'slice',
          singularName: 'Slice',
          pluralName: 'Slices',
          icon: '🍞',
          gramsPerUnit: 30.0, // 1 regular slice of bread = ~28-30g
          defaultAmount: 2.0,
          presets: [1.0, 2.0, 3.0, 4.0, 6.0],
          step: 1.0,
        ),
        FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 60.0,
          presets: [30.0, 60.0, 90.0, 120.0],
          step: 5.0,
        ),
      ];
    }

    // 6. RICE / BIRYANI / PULAO / GRAINS
    if (name.contains('rice') ||
        name.contains('biryani') ||
        name.contains('pulao') ||
        name.contains('chawal') ||
        name.contains('khichdi') ||
        name.contains('oats') ||
        name.contains('porridge') ||
        name.contains('dalia')) {
      return const [
        FoodServingUnit(
          id: 'plate',
          singularName: 'Plate',
          pluralName: 'Plates',
          icon: '🍽️',
          gramsPerUnit: 250.0, // 1 normal plate = 250g
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
        ),
        FoodServingUnit(
          id: 'bowl',
          singularName: 'Bowl',
          pluralName: 'Bowls',
          icon: '🥣',
          gramsPerUnit: 180.0, // 1 medium bowl = 180g
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
        ),
        FoodServingUnit(
          id: 'tablespoon',
          singularName: 'Tablespoon',
          pluralName: 'Tablespoons',
          icon: '🥄',
          gramsPerUnit: 20.0,
          defaultAmount: 4.0,
          presets: [2.0, 4.0, 6.0, 8.0],
          step: 1.0,
        ),
        FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 200.0,
          presets: [50.0, 100.0, 150.0, 200.0, 250.0, 300.0],
          step: 10.0,
        ),
      ];
    }

    // 7. CURRIES, DAAL, SALAN, GRAVIES, VEGETABLES, SOUPS
    if (name.contains('daal') ||
        name.contains('dal') ||
        name.contains('curry') ||
        name.contains('qorma') ||
        name.contains('korma') ||
        name.contains('karahi') ||
        name.contains('handi') ||
        name.contains('nihari') ||
        name.contains('haleem') ||
        name.contains('sabzi') ||
        name.contains('soup') ||
        name.contains('chana') ||
        name.contains('chickpea') ||
        name.contains('gravy') ||
        name.contains('stew') ||
        name.contains('mutton') ||
        name.contains('beef') ||
        (name.contains('chicken') && !name.contains('breast') && !name.contains('nugget'))) {
      return const [
        FoodServingUnit(
          id: 'bowl',
          singularName: 'Bowl',
          pluralName: 'Bowls',
          icon: '🥣',
          gramsPerUnit: 200.0, // Standard bowl = 200g
          defaultAmount: 1.0,
          presets: [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
        ),
        FoodServingUnit(
          id: 'katori',
          singularName: 'Small Bowl',
          pluralName: 'Small Bowls',
          icon: '🥣',
          gramsPerUnit: 120.0, // Small desi katori = 120g
          defaultAmount: 1.0,
          presets: [1.0, 1.5, 2.0],
          step: 0.5,
        ),
        FoodServingUnit(
          id: 'tablespoon',
          singularName: 'Tablespoon',
          pluralName: 'Tablespoons',
          icon: '🥄',
          gramsPerUnit: 25.0,
          defaultAmount: 4.0,
          presets: [2.0, 4.0, 6.0, 8.0],
          step: 1.0,
        ),
        FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 200.0,
          presets: [50.0, 100.0, 150.0, 200.0, 250.0, 300.0],
          step: 10.0,
        ),
      ];
    }

    // 8. SNACKS, KABABS, SAMOSAS, SWEETS, BURGERS, BISCUITS
    if (name.contains('samosa') ||
        name.contains('pakora') ||
        name.contains('kabab') ||
        name.contains('kebab') ||
        name.contains('shami') ||
        name.contains('tikka') ||
        name.contains('cutlet') ||
        name.contains('roll') ||
        name.contains('patty') ||
        name.contains('pattie') ||
        name.contains('burger') ||
        name.contains('sandwich') ||
        name.contains('cookie') ||
        name.contains('biscuit') ||
        name.contains('gulab jamun') ||
        name.contains('jalebi') ||
        name.contains('halwa') ||
        name.contains('laddu') ||
        name.contains('barfi') ||
        name.contains('nugget') ||
        name.contains('wing')) {
      String unitName = 'Piece';
      String pluralName = 'Pieces';
      String icon = '🥟';
      double grams = 50.0;
      double defaultAmount = 1.0;
      List<double> presets = const [1.0, 2.0, 3.0, 4.0];

      if (name.contains('samosa')) {
        unitName = 'Samosa';
        pluralName = 'Samosas';
        grams = 70.0;
      } else if (name.contains('shami') || name.contains('kabab') || name.contains('kebab')) {
        unitName = 'Kabab';
        pluralName = 'Kababs';
        icon = '🍢';
        grams = 55.0;
        defaultAmount = 2.0;
      } else if (name.contains('burger')) {
        unitName = 'Burger';
        pluralName = 'Burgers';
        icon = '🍔';
        grams = 180.0;
      } else if (name.contains('sandwich')) {
        unitName = 'Sandwich';
        pluralName = 'Sandwiches';
        icon = '🥪';
        grams = 150.0;
      } else if (name.contains('cookie') || name.contains('biscuit')) {
        unitName = 'Biscuit';
        pluralName = 'Biscuits';
        icon = '🍪';
        grams = 20.0;
        defaultAmount = 2.0;
        presets = const [1.0, 2.0, 3.0, 4.0, 6.0];
      } else if (name.contains('gulab jamun')) {
        unitName = 'Gulab Jamun';
        pluralName = 'Gulab Jamun';
        icon = '🍩';
        grams = 50.0;
        defaultAmount = 2.0;
      } else if (name.contains('pakora')) {
        unitName = 'Piece';
        pluralName = 'Pieces';
        grams = 25.0;
        defaultAmount = 4.0;
        presets = const [2.0, 4.0, 6.0, 8.0];
      }

      return [
        FoodServingUnit(
          id: 'piece',
          singularName: unitName,
          pluralName: pluralName,
          icon: icon,
          gramsPerUnit: grams,
          defaultAmount: defaultAmount,
          presets: presets,
          step: 1.0,
        ),
        const FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 100.0,
          presets: [50.0, 100.0, 150.0, 200.0],
          step: 5.0,
        ),
      ];
    }

    // 9. WHOLE FRUITS
    if (name.contains('apple') ||
        name.contains('banana') ||
        name.contains('orange') ||
        name.contains('mango') ||
        name.contains('peach') ||
        name.contains('pear') ||
        name.contains('guava')) {
      String unitName = 'Fruit';
      String pluralName = 'Fruits';
      String icon = '🍎';
      double grams = 120.0;

      if (name.contains('banana')) {
        unitName = 'Banana';
        pluralName = 'Bananas';
        icon = '🍌';
        grams = 118.0;
      } else if (name.contains('apple')) {
        unitName = 'Apple';
        pluralName = 'Apples';
        icon = '🍎';
        grams = 150.0;
      } else if (name.contains('orange')) {
        unitName = 'Orange';
        pluralName = 'Oranges';
        icon = '🍊';
        grams = 130.0;
      } else if (name.contains('mango')) {
        unitName = 'Mango';
        pluralName = 'Mangoes';
        icon = '🥭';
        grams = 200.0;
      }

      return [
        FoodServingUnit(
          id: 'fruit',
          singularName: unitName,
          pluralName: pluralName,
          icon: icon,
          gramsPerUnit: grams,
          defaultAmount: 1.0,
          presets: const [0.5, 1.0, 1.5, 2.0],
          step: 0.5,
        ),
        const FoodServingUnit(
          id: 'g',
          singularName: 'Grams',
          pluralName: 'Grams',
          icon: '⚖️',
          gramsPerUnit: 1.0,
          defaultAmount: 100.0,
          presets: [50.0, 100.0, 150.0, 200.0],
          step: 5.0,
        ),
      ];
    }

    // 10. DEFAULT / GENERIC SOLID FOOD
    return const [
      FoodServingUnit(
        id: 'serving',
        singularName: 'Serving',
        pluralName: 'Servings',
        icon: '🍽️',
        gramsPerUnit: 100.0,
        defaultAmount: 1.0,
        presets: [0.5, 1.0, 1.5, 2.0],
        step: 0.5,
      ),
      FoodServingUnit(
        id: 'tablespoon',
        singularName: 'Tablespoon',
        pluralName: 'Tablespoons',
        icon: '🥄',
        gramsPerUnit: 15.0,
        defaultAmount: 2.0,
        presets: [1.0, 2.0, 3.0, 4.0],
        step: 1.0,
      ),
      FoodServingUnit(
        id: 'g',
        singularName: 'Grams',
        pluralName: 'Grams',
        icon: '⚖️',
        gramsPerUnit: 1.0,
        defaultAmount: 100.0,
        presets: [10.0, 30.0, 50.0, 100.0, 150.0, 200.0, 250.0],
        step: 5.0,
      ),
    ];
  }
}

