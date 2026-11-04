import 'package:fitfuel_ai/core/services/food_serving_unit_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FoodServingUnitResolver Tests', () {
    test('Boiled Eggs resolves to Egg (50g) and Grams', () {
      final units = FoodServingUnitResolver.resolve('Boiled Eggs');
      expect(units.isNotEmpty, isTrue);
      expect(units.first.id, 'egg');
      expect(units.first.singularName, 'Egg');
      expect(units.first.gramsPerUnit, 50.0);
      expect(units.first.presets, contains(2.0));

      // 1 egg (50g) of 155 kcal/100g should be 78 kcal
      const calsPer100g = 155;
      final oneEggCals = (calsPer100g * (1.0 * units.first.gramsPerUnit / 100.0)).round();
      expect(oneEggCals, 78);

      // 2 eggs (100g) of 155 kcal/100g should be 155 kcal
      final twoEggsCals = (calsPer100g * (2.0 * units.first.gramsPerUnit / 100.0)).round();
      expect(twoEggsCals, 155);
    });

    test('Whole Wheat Roti resolves to Roti (45g)', () {
      final units = FoodServingUnitResolver.resolve('Whole Wheat Roti');
      expect(units.isNotEmpty, isTrue);
      expect(units.first.id, 'flatbread');
      expect(units.first.singularName, 'Roti');
      expect(units.first.gramsPerUnit, 45.0);

      // 1 roti (45g) of 264 kcal/100g should be 119 kcal
      const calsPer100g = 264;
      final oneRotiCals = (calsPer100g * (1.0 * units.first.gramsPerUnit / 100.0)).round();
      expect(oneRotiCals, 119);

      // 2 rotis (90g) of 264 kcal/100g should be 238 kcal
      final twoRotisCals = (calsPer100g * (2.0 * units.first.gramsPerUnit / 100.0)).round();
      expect(twoRotisCals, 238);
    });

    test('Doodh Patti Chai resolves to Cup (180ml) and Mug (250ml)', () {
      final units = FoodServingUnitResolver.resolve('Doodh Patti Chai');
      expect(units.isNotEmpty, isTrue);
      expect(units.first.id, 'cup');
      expect(units.first.singularName, 'Cup');
      expect(units.first.gramsPerUnit, 180.0);
      expect(units.first.isLiquid, isTrue);

      // 1 cup chai (180ml) of 75 kcal/100ml should be 135 kcal
      const calsPer100g = 75;
      final oneCupCals = (calsPer100g * (1.0 * units.first.gramsPerUnit / 100.0)).round();
      expect(oneCupCals, 135);
    });

    test('Unit switching converts quantities properly', () {
      final units = FoodServingUnitResolver.resolve('Boiled Eggs');
      final eggUnit = units.first; // 50g per egg
      final gramUnit = units.last; // 1g per gram

      // 2 eggs = 100g
      final totalGrams = 2.0 * eggUnit.gramsPerUnit;
      expect(totalGrams, 100.0);

      // Converted to grams
      final grams = totalGrams / gramUnit.gramsPerUnit;
      expect(grams, 100.0);

      // Converted back to eggs from 150g
      const scaleWeight = 150.0;
      final eggs = scaleWeight / eggUnit.gramsPerUnit;
      expect(eggs, 3.0);
    });
  });
}

