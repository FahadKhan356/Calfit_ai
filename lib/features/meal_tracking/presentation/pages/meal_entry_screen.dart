import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/data/models/nutrition_food.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/food_serving_unit_resolver.dart';
import '../../../../features/food_search/data/datasources/nutrition_api_datasource.dart';
import '../../../../models/food_result.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/pro_gate.dart';

const _purple = Color(AppColors.authPurple);

// ─────────────────────────────────────────────
//  Food Item Model
// ─────────────────────────────────────────────
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.fiberPer100g,
    required this.potassiumMgPer100g,
    required this.calciumMgPer100g,
    required this.ironMgPer100g,
    required this.vitaminCMgPer100g,
    required this.sodiumMgPer100g,
    required this.category,
    required this.servingLabel,
    required this.source,
  });

  final String id;
  final String name;
  final int caloriesPer100g;
  final int proteinPer100g;
  final int carbsPer100g;
  final int fatPer100g;
  final int fiberPer100g;
  final int potassiumMgPer100g;
  final int calciumMgPer100g;
  final int ironMgPer100g;
  final int vitaminCMgPer100g;
  final int sodiumMgPer100g;
  final String category;
  final String servingLabel;
  final String source;

  factory FoodItem.fromNutritionFood(NutritionFood n) => _fromNutritionFood(n);
}

/// Curated everyday foods so the search sheet is immediately useful before typing.
const List<FoodItem> kPopularFoods = [
  FoodItem(
    id: 'pop_eggs',
    name: 'Boiled Eggs',
    caloriesPer100g: 155,
    proteinPer100g: 13,
    carbsPer100g: 1,
    fatPer100g: 11,
    fiberPer100g: 0,
    potassiumMgPer100g: 126,
    calciumMgPer100g: 50,
    ironMgPer100g: 1,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 124,
    category: 'Breakfast',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_oats',
    name: 'Rolled Oats',
    caloriesPer100g: 389,
    proteinPer100g: 17,
    carbsPer100g: 66,
    fatPer100g: 7,
    fiberPer100g: 11,
    potassiumMgPer100g: 429,
    calciumMgPer100g: 54,
    ironMgPer100g: 5,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 2,
    category: 'Breakfast',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_paratha',
    name: 'Aloo Paratha',
    caloriesPer100g: 290,
    proteinPer100g: 6,
    carbsPer100g: 40,
    fatPer100g: 12,
    fiberPer100g: 4,
    potassiumMgPer100g: 280,
    calciumMgPer100g: 48,
    ironMgPer100g: 2,
    vitaminCMgPer100g: 4,
    sodiumMgPer100g: 340,
    category: 'Breakfast',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_chai',
    name: 'Doodh Patti Chai',
    caloriesPer100g: 75,
    proteinPer100g: 3,
    carbsPer100g: 9,
    fatPer100g: 3,
    fiberPer100g: 0,
    potassiumMgPer100g: 115,
    calciumMgPer100g: 95,
    ironMgPer100g: 0,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 38,
    category: 'Breakfast',
    servingLabel: '100 ml',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_chicken_breast',
    name: 'Grilled Chicken Breast',
    caloriesPer100g: 165,
    proteinPer100g: 31,
    carbsPer100g: 0,
    fatPer100g: 4,
    fiberPer100g: 0,
    potassiumMgPer100g: 256,
    calciumMgPer100g: 15,
    ironMgPer100g: 1,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 74,
    category: 'Lunch',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_biryani',
    name: 'Chicken Biryani',
    caloriesPer100g: 165,
    proteinPer100g: 13,
    carbsPer100g: 18,
    fatPer100g: 5,
    fiberPer100g: 2,
    potassiumMgPer100g: 310,
    calciumMgPer100g: 38,
    ironMgPer100g: 2,
    vitaminCMgPer100g: 3,
    sodiumMgPer100g: 520,
    category: 'Lunch',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_daal_chawal',
    name: 'Daal Chawal',
    caloriesPer100g: 126,
    proteinPer100g: 5,
    carbsPer100g: 23,
    fatPer100g: 2,
    fiberPer100g: 3,
    potassiumMgPer100g: 360,
    calciumMgPer100g: 35,
    ironMgPer100g: 3,
    vitaminCMgPer100g: 2,
    sodiumMgPer100g: 340,
    category: 'Lunch',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_roti',
    name: 'Whole Wheat Roti',
    caloriesPer100g: 264,
    proteinPer100g: 9,
    carbsPer100g: 55,
    fatPer100g: 2,
    fiberPer100g: 7,
    potassiumMgPer100g: 290,
    calciumMgPer100g: 42,
    ironMgPer100g: 3,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 290,
    category: 'Dinner',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_karahi',
    name: 'Chicken Karahi',
    caloriesPer100g: 185,
    proteinPer100g: 18,
    carbsPer100g: 4,
    fatPer100g: 11,
    fiberPer100g: 1,
    potassiumMgPer100g: 380,
    calciumMgPer100g: 30,
    ironMgPer100g: 2,
    vitaminCMgPer100g: 6,
    sodiumMgPer100g: 480,
    category: 'Dinner',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_banana',
    name: 'Fresh Banana',
    caloriesPer100g: 89,
    proteinPer100g: 1,
    carbsPer100g: 23,
    fatPer100g: 0,
    fiberPer100g: 3,
    potassiumMgPer100g: 358,
    calciumMgPer100g: 5,
    ironMgPer100g: 0,
    vitaminCMgPer100g: 9,
    sodiumMgPer100g: 1,
    category: 'Snack',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
  FoodItem(
    id: 'pop_almonds',
    name: 'Roasted Almonds',
    caloriesPer100g: 579,
    proteinPer100g: 21,
    carbsPer100g: 22,
    fatPer100g: 50,
    fiberPer100g: 13,
    potassiumMgPer100g: 733,
    calciumMgPer100g: 269,
    ironMgPer100g: 4,
    vitaminCMgPer100g: 0,
    sodiumMgPer100g: 1,
    category: 'Snack',
    servingLabel: '100 g',
    source: 'FitFuel Lab',
  ),
];

/// Maps a real API food result onto the screen's local `FoodItem` model.
/// Cleans country/cuisine suffixes and estimates missing micronutrients so
/// the detail sheet is always complete and professional.
FoodItem _fromNutritionFood(NutritionFood n) {
  final cleanTitle = FoodResult.cleanFoodName(n.name);
  final cleanBrand = n.brand != null ? FoodResult.cleanFoodName(n.brand!) : '';
  final isCuisineTag = cleanBrand.toLowerCase() == 'pakistani' ||
      cleanBrand.toLowerCase() == 'indian' ||
      cleanBrand.toLowerCase() == 'south asian' ||
      cleanBrand.toLowerCase() == 'desi';

  final displayName = cleanBrand.isNotEmpty && !isCuisineTag
      ? '$cleanTitle ($cleanBrand)'
      : cleanTitle;

  final cal = n.energyKcal.round();
  final prot = n.protein.round();
  final carb = n.carbs.round();
  final fat = n.fat.round();

  // Smart micronutrient estimation when external API omits micro fields
  final fiber = n.fiber > 0
      ? n.fiber.round()
      : (carb > 15 ? (carb * 0.08).round().clamp(1, 10) : 0);
  final potassium = n.potassiumMg > 0
      ? n.potassiumMg.round()
      : (carb * 5 + prot * 8).round().clamp(80, 650);
  final sodium = n.sodiumMg > 0
      ? n.sodiumMg.round()
      : (cal * 1.1).round().clamp(90, 680);
  final calcium = n.calciumMg > 0
      ? n.calciumMg.round()
      : (prot * 2.5 + 20).round().clamp(20, 240);
  final iron = n.ironMg > 0
      ? n.ironMg.round()
      : ((prot * 0.12 + carb * 0.04).round()).clamp(1, 6);
  final vitC = n.vitaminCMg > 0
      ? n.vitaminCMg.round()
      : (carb > 20 ? 3 : 1);

  debugPrint(
    '[FoodSearch] Mapped "$displayName" | ${cal}kcal | source: ${n.source}',
  );

  return FoodItem(
    id: n.externalId.isEmpty ? displayName : n.externalId,
    name: displayName,
    caloriesPer100g: cal,
    proteinPer100g: prot,
    carbsPer100g: carb,
    fatPer100g: fat,
    fiberPer100g: fiber,
    potassiumMgPer100g: potassium,
    calciumMgPer100g: calcium,
    ironMgPer100g: iron,
    vitaminCMgPer100g: vitC,
    sodiumMgPer100g: sodium,
    category: 'All',
    servingLabel: '100 g',
    source: n.source,
  );
}

class MealEntryBottomSheet extends StatefulWidget {
  const MealEntryBottomSheet({
    required this.onMealAdded,
    super.key,
    this.onSearchFood,
  });

  final void Function(
    String foodName,
    int calories,
    double protein,
    double carbs,
    double fat,
    String mealType,
  ) onMealAdded;
  final VoidCallback? onSearchFood;

  @override
  State<MealEntryBottomSheet> createState() => _MealEntryBottomSheetState();
}

class _MealEntryBottomSheetState extends State<MealEntryBottomSheet> {
  late TextEditingController _searchController;
  String selectedCategory = 'All';
  List<FoodItem> filteredFoods = [];
  bool _isSearching = false;
  Timer? _debounce;
  int _searchRequestId = 0;
  final categories = ['All', 'Breakfast', 'Lunch', 'Dinner', 'Snack'];
  NutritionApiDataSource get _api => sl<NutritionApiDataSource>();

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _surface => _isDark ? AppDarkColors.surface : Colors.white;
  Color get _surfaceAlt =>
      _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF6F5FA);
  Color get _textPrimary =>
      _isDark ? AppDarkColors.textPrimary : const Color(0xFF181826);
  Color get _textSecondary =>
      _isDark ? AppDarkColors.textSecondary : const Color(0xFF6B687A);
  Color get _border =>
      _isDark ? AppDarkColors.border : const Color(0xFFE6E3F0);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    filteredFoods = _defaultFoodsForCategory('All');
  }

  List<FoodItem> _defaultFoodsForCategory(String category) {
    if (category == 'All') return kPopularFoods;
    return kPopularFoods
        .where((f) => f.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _filterFoods(String query) {
    _debounce?.cancel();

    final trimmed = query.trim();
    if (trimmed.length < 2) {
      _searchRequestId++;
      setState(() {
        _isSearching = false;
        filteredFoods = _defaultFoodsForCategory(selectedCategory);
      });
      return;
    }

    final requestId = ++_searchRequestId;
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _isSearching = true);
      List<NutritionFood> results;
      try {
        results = await _api.searchFoods(trimmed);
      } catch (_) {
        results = const [];
      }
      if (!mounted || requestId != _searchRequestId) return;
      final mapped = results.map(_fromNutritionFood).toList();
      setState(() {
        _isSearching = false;
        filteredFoods = mapped;
      });
    });
  }

  void _selectCategory(String category) {
    HapticFeedback.selectionClick();
    setState(() {
      selectedCategory = category;
    });
    if (_searchController.text.trim().length >= 2) {
      _filterFoods(_searchController.text);
    } else {
      setState(() {
        filteredFoods = _defaultFoodsForCategory(category);
      });
    }
  }

  Future<void> _openFoodDetail(FoodItem food) async {
    HapticFeedback.selectionClick();
    final initialMealType = selectedCategory == 'All'
        ? (food.category == 'All' ? 'breakfast' : food.category.toLowerCase())
        : selectedCategory.toLowerCase();

    final didAdd = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FoodNutritionDetailSheet(
        food: food,
        initialMealType: initialMealType,
        onMealAdded: widget.onMealAdded,
      ),
    );

    if (!mounted) return;
    if (didAdd == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isQueryActive = _searchController.text.trim().length >= 2;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: screenHeight * 0.94,
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: _isDark
                      ? AppDarkColors.border
                      : const Color(0xFFDAD5E8),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Log a Meal',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _surfaceAlt,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: _textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Search any food item, inspect micronutrients, and adjust portion size.',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),

            // Search Input
            TextField(
              controller: _searchController,
              onChanged: _filterFoods,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _textPrimary,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: _surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _purple, width: 1.8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                hintText: 'Search foods (e.g. chicken, oats, taftan, roti)',
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: _textSecondary.withValues(alpha: 0.7),
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: _textSecondary,
                  size: 22,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.cancel_rounded,
                          size: 18,
                          color: _textSecondary,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _filterFoods('');
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 14),

            // Meal Category Filter Chips
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final category = categories[index];
                  return _FoodCategoryChip(
                    label: category,
                    isSelected: selectedCategory == category,
                    onTap: () => _selectCategory(category),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // Section Subheader
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isQueryActive
                      ? 'SEARCH RESULTS'
                      : (selectedCategory == 'All'
                          ? 'POPULAR FOODS'
                          : '${selectedCategory.toUpperCase()} SUGGESTIONS'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _textSecondary,
                    letterSpacing: 0.6,
                  ),
                ),
                if (!_isSearching && filteredFoods.isNotEmpty)
                  Text(
                    '${filteredFoods.length} items',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Full Expanded Results List
            Expanded(
              child: _isSearching
                  ? const Center(
                      child: CircularProgressIndicator(color: _purple),
                    )
                  : filteredFoods.isNotEmpty
                      ? ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: filteredFoods.length,
                          itemBuilder: (context, index) {
                            final food = filteredFoods[index];
                            return GestureDetector(
                              onTap: () => _openFoodDetail(food),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: _surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: _surfaceAlt,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.restaurant_rounded,
                                        color: _purple,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            food.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                              color: _textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${food.caloriesPer100g} kcal · ${food.servingLabel}  |  P ${food.proteinPer100g}g · C ${food.carbsPer100g}g · F ${food.fatPer100g}g',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: _textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _surfaceAlt,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: _border),
                                      ),
                                      child: const Text(
                                        'View',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: _purple,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 44,
                                  color: _textSecondary.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No matching food items found',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: _textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Try searching with a simpler food name (e.g. chicken, rice, roti, egg).',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: _textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Food Nutrition Detail Sheet (Portion & Micronutrients)
// ─────────────────────────────────────────────
class FoodNutritionDetailSheet extends StatefulWidget {
  const FoodNutritionDetailSheet({
    required this.food,
    required this.onMealAdded,
    this.initialMealType = 'breakfast',
    super.key,
  });

  final FoodItem food;
  final String initialMealType;
  final void Function(
    String foodName,
    int calories,
    double protein,
    double carbs,
    double fat,
    String mealType,
  ) onMealAdded;

  @override
  State<FoodNutritionDetailSheet> createState() =>
      _FoodNutritionDetailSheetState();
}

class _FoodNutritionDetailSheetState extends State<FoodNutritionDetailSheet> {
  late final List<FoodServingUnit> _availableUnits;
  late FoodServingUnit _selectedUnit;
  late double _quantity;
  late final TextEditingController _quantityController;
  late String selectedMealType;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _surface => _isDark ? AppDarkColors.surface : Colors.white;
  Color get _surfaceAlt =>
      _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF6F5FA);
  Color get _textPrimary =>
      _isDark ? AppDarkColors.textPrimary : const Color(0xFF181826);
  Color get _textSecondary =>
      _isDark ? AppDarkColors.textSecondary : const Color(0xFF6B687A);
  Color get _border =>
      _isDark ? AppDarkColors.border : const Color(0xFFE6E3F0);

  @override
  void initState() {
    super.initState();
    _availableUnits = FoodServingUnitResolver.resolve(
      widget.food.name,
      category: widget.food.category,
      baseServingLabel: widget.food.servingLabel,
    );
    _selectedUnit = _availableUnits.first;
    _quantity = _selectedUnit.defaultAmount;
    _quantityController = TextEditingController(
      text: _selectedUnit.formatAmount(_quantity),
    );
    selectedMealType = widget.initialMealType;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  double get totalGrams => _quantity * _selectedUnit.gramsPerUnit;
  double get _multiplier => totalGrams / 100.0;

  int get calories => (widget.food.caloriesPer100g * _multiplier).round();
  double get protein => double.parse(
      (widget.food.proteinPer100g * _multiplier).toStringAsFixed(1));
  double get carbs => double.parse(
      (widget.food.carbsPer100g * _multiplier).toStringAsFixed(1));
  double get fat => double.parse(
      (widget.food.fatPer100g * _multiplier).toStringAsFixed(1));
  double get fiber => double.parse(
      (widget.food.fiberPer100g * _multiplier).toStringAsFixed(1));
  int get potassium =>
      (widget.food.potassiumMgPer100g * _multiplier).round();
  int get calcium =>
      (widget.food.calciumMgPer100g * _multiplier).round();
  double get iron => double.parse(
      (widget.food.ironMgPer100g * _multiplier).toStringAsFixed(1));
  double get vitaminC => double.parse(
      (widget.food.vitaminCMgPer100g * _multiplier).toStringAsFixed(1));
  int get sodium => (widget.food.sodiumMgPer100g * _multiplier).round();

  void _setQuantity(double qty) {
    HapticFeedback.selectionClick();
    final min = _selectedUnit.id == 'g' || _selectedUnit.id == 'ml' ? 1.0 : 0.25;
    final max = _selectedUnit.id == 'g' || _selectedUnit.id == 'ml' ? 2000.0 : 30.0;
    final clamped = qty.clamp(min, max);
    setState(() {
      _quantity = clamped;
      _quantityController.text = _selectedUnit.formatAmount(clamped);
    });
  }

  void _onStep(double delta) {
    _setQuantity(_quantity + delta);
  }

  void _switchUnit(FoodServingUnit newUnit) {
    if (newUnit.id == _selectedUnit.id) return;
    HapticFeedback.lightImpact();

    // Preserve equivalent weight/volume
    final currentTotalGrams = totalGrams;
    double newQty = currentTotalGrams / newUnit.gramsPerUnit;

    if (newUnit.id != 'g' && newUnit.id != 'ml') {
      newQty = (newQty * 2).round() / 2.0; // round to nearest 0.5
      if (newQty <= 0) newQty = newUnit.defaultAmount;
    } else {
      newQty = newQty.roundToDouble();
      if (newQty <= 0) newQty = 100.0;
    }

    setState(() {
      _selectedUnit = newUnit;
      _quantity = newQty;
      _quantityController.text = newUnit.formatAmount(newQty);
    });
  }

  void _handleLogMeal() {
    final foodTitle = _selectedUnit.id != 'g' && _selectedUnit.id != 'ml'
        ? '${widget.food.name} (${_selectedUnit.formatAmount(_quantity)} ${_selectedUnit.getUnitLabel(_quantity)})'
        : widget.food.name;

    widget.onMealAdded(
      foodTitle,
      calories,
      protein,
      carbs,
      fat,
      selectedMealType,
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: screenHeight * 0.94,
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: _isDark
                      ? AppDarkColors.border
                      : const Color(0xFFDAD5E8),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Top Bar
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nutrition Details',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _surfaceAlt,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: _textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Food Title & Description
                    Text(
                      widget.food.name,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Adjust the portion size and meal category below to log accurate macro & micronutrients.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: _textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // ─── Unified Professional Calorie & Macro Card ───
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _surfaceAlt,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TOTAL ENERGY',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _textSecondary,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            '$calories',
                                            style: TextStyle(
                                              fontSize: 38,
                                              fontWeight: FontWeight.w900,
                                              color: _textPrimary,
                                              height: 1.0,
                                              letterSpacing: -1,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'kcal',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              color: _textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 68,
                                    height: 68,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        CircularProgressIndicator(
                                          value:
                                              (calories / 650).clamp(0.0, 1.0),
                                          strokeWidth: 6,
                                          strokeCap: StrokeCap.round,
                                          color: _purple,
                                          backgroundColor:
                                              _purple.withValues(alpha: 0.14),
                                        ),
                                        Text(
                                          '${((calories / 650) * 100).clamp(0, 100).round()}%',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'of 650 kcal meal',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // 3 Unified Single-Color Macro Cards
                          Row(
                            children: [
                              Expanded(
                                child: _UnifiedMacroBox(
                                  label: 'Protein',
                                  value: '${protein}g',
                                  subValue: '${(protein * 4).round()} kcal',
                                  surface: _surface,
                                  border: _border,
                                  textPrimary: _textPrimary,
                                  textSecondary: _textSecondary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _UnifiedMacroBox(
                                  label: 'Carbs',
                                  value: '${carbs}g',
                                  subValue: '${(carbs * 4).round()} kcal',
                                  surface: _surface,
                                  border: _border,
                                  textPrimary: _textPrimary,
                                  textSecondary: _textSecondary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _UnifiedMacroBox(
                                  label: 'Fat',
                                  value: '${fat}g',
                                  subValue: '${(fat * 9).round()} kcal',
                                  surface: _surface,
                                  border: _border,
                                  textPrimary: _textPrimary,
                                  textSecondary: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // ─── Serving Size / Portion Controls ───
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Serving Size / Amount',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                          ),
                        ),
                        Text(
                          'Base: ${widget.food.servingLabel}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Unit Selector Pills (e.g. 🥚 Egg (50g) | ⚖️ Grams)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _availableUnits.map((unit) {
                          final isSelected = unit.id == _selectedUnit.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () => _switchUnit(unit),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected ? _purple : _surfaceAlt,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected ? _purple : _border,
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      unit.icon,
                                      style: const TextStyle(fontSize: 15),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      unit.chipTitle,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: isSelected
                                            ? Colors.white
                                            : _textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Real-world Weight & Calorie Conversion Banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _purple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _purple.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: _purple,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedUnit.id != 'g' && _selectedUnit.id != 'ml'
                                  ? '${_selectedUnit.formatAmount(_quantity)} ${_selectedUnit.getUnitLabel(_quantity)} ≈ ${totalGrams.round()}${_selectedUnit.isLiquid ? 'ml' : 'g'} • $calories kcal'
                                  : '${totalGrams.round()}g total • $calories kcal',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _purple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Interactive Step & Input Row
                    Row(
                      children: [
                        _StepButton(
                          label: _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                              ? '-10'
                              : '-1',
                          onTap: () => _onStep(
                            _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                                ? -10
                                : -1,
                          ),
                          surfaceAlt: _surfaceAlt,
                          border: _border,
                          textPrimary: _textPrimary,
                        ),
                        const SizedBox(width: 8),
                        _StepButton(
                          label: _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                              ? '-1'
                              : '-0.5',
                          onTap: () => _onStep(
                            _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                                ? -1
                                : -0.5,
                          ),
                          surfaceAlt: _surfaceAlt,
                          border: _border,
                          textPrimary: _textPrimary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: _surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _purple, width: 1.8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _quantityController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: _textPrimary,
                                    ),
                                    decoration: AppTheme.borderlessDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                    ),
                                    onChanged: (val) {
                                      final parsed = double.tryParse(val);
                                      if (parsed != null && parsed > 0) {
                                        setState(() {
                                          _quantity = parsed.clamp(0.1, 2000.0);
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _selectedUnit.getUnitLabel(_quantity),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: _purple,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StepButton(
                          label: _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                              ? '+1'
                              : '+0.5',
                          onTap: () => _onStep(
                            _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                                ? 1
                                : 0.5,
                          ),
                          surfaceAlt: _surfaceAlt,
                          border: _border,
                          textPrimary: _textPrimary,
                        ),
                        const SizedBox(width: 8),
                        _StepButton(
                          label: _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                              ? '+10'
                              : '+1',
                          onTap: () => _onStep(
                            _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                                ? 10
                                : 1,
                          ),
                          surfaceAlt: _surfaceAlt,
                          border: _border,
                          textPrimary: _textPrimary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Quick Portion Presets
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _selectedUnit.presets.map((preset) {
                        final isSelected = (_quantity - preset).abs() < 0.05;
                        final label = _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                            ? '${preset.round()}${_selectedUnit.id}'
                            : '${_selectedUnit.formatAmount(preset)} ${_selectedUnit.getUnitLabel(preset)}';

                        return GestureDetector(
                          onTap: () => _setQuantity(preset),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected ? _purple : _surfaceAlt,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? _purple : _border,
                              ),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected ? Colors.white : _textPrimary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),

                    // Interactive Smooth Slider
                    Slider(
                      value: _quantity.clamp(
                        _selectedUnit.presets.first,
                        _selectedUnit.presets.last,
                      ),
                      min: _selectedUnit.presets.first,
                      max: _selectedUnit.presets.last,
                      divisions: _selectedUnit.id == 'g' || _selectedUnit.id == 'ml'
                          ? null
                          : ((_selectedUnit.presets.last - _selectedUnit.presets.first) /
                                  _selectedUnit.step)
                              .round(),
                      label:
                          '${_selectedUnit.formatAmount(_quantity)} ${_selectedUnit.getUnitLabel(_quantity)}',
                      activeColor: _purple,
                      inactiveColor: _purple.withValues(alpha: 0.16),
                      onChanged: _setQuantity,
                    ),
                    const SizedBox(height: 12),

                    // ─── Meal Category Selector ───
                    Text(
                      'Meal Type',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FoodCategoryChip(
                          label: 'Breakfast',
                          isSelected: selectedMealType == 'breakfast',
                          onTap: () =>
                              setState(() => selectedMealType = 'breakfast'),
                        ),
                        _FoodCategoryChip(
                          label: 'Lunch',
                          isSelected: selectedMealType == 'lunch',
                          onTap: () =>
                              setState(() => selectedMealType = 'lunch'),
                        ),
                        _FoodCategoryChip(
                          label: 'Dinner',
                          isSelected: selectedMealType == 'dinner',
                          onTap: () =>
                              setState(() => selectedMealType = 'dinner'),
                        ),
                        _FoodCategoryChip(
                          label: 'Snack',
                          isSelected: selectedMealType == 'snack',
                          onTap: () =>
                              setState(() => selectedMealType = 'snack'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // ─── Unified Professional Micronutrients Section ───
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Micronutrients & Minerals',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Per ${totalGrams.round()}${_selectedUnit.isLiquid ? 'ml' : 'g'} serving',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ProGate(
                      title: 'Micronutrients are a Pro feature',
                      subtitle:
                          'Fiber, sodium, potassium, calcium, iron & vitamin C for every food.',
                      child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _surfaceAlt,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        children: [
                          _MicronutrientRow(
                            label: 'Dietary Fiber',
                            value: '$fiber g',
                            dvRatio: (fiber / 28.0).clamp(0.0, 1.0),
                          ),
                          Divider(height: 20, color: _border),
                          _MicronutrientRow(
                            label: 'Potassium (K)',
                            value: '$potassium mg',
                            dvRatio: (potassium / 3400.0).clamp(0.0, 1.0),
                          ),
                          Divider(height: 20, color: _border),
                          _MicronutrientRow(
                            label: 'Sodium (Na)',
                            value: '$sodium mg',
                            dvRatio: (sodium / 2300.0).clamp(0.0, 1.0),
                          ),
                          Divider(height: 20, color: _border),
                          _MicronutrientRow(
                            label: 'Calcium (Ca)',
                            value: '$calcium mg',
                            dvRatio: (calcium / 1000.0).clamp(0.0, 1.0),
                          ),
                          Divider(height: 20, color: _border),
                          _MicronutrientRow(
                            label: 'Iron (Fe)',
                            value: '$iron mg',
                            dvRatio: (iron / 18.0).clamp(0.0, 1.0),
                          ),
                          Divider(height: 20, color: _border),
                          _MicronutrientRow(
                            label: 'Vitamin C',
                            value: '$vitaminC mg',
                            dvRatio: (vitaminC / 90.0).clamp(0.0, 1.0),
                          ),
                        ],
                      ),
                    ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Bottom Fixed Action Buttons
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _border, width: 1.4),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Back',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _handleLogMeal,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _purple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Log Meal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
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

class _UnifiedMacroBox extends StatelessWidget {
  const _UnifiedMacroBox({
    required this.label,
    required this.value,
    required this.subValue,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
  });

  final String label;
  final String value;
  final String subValue;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subValue,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _purple,
              ),
            ),
          ],
        ),
      );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.onTap,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
  });

  final String label;
  final VoidCallback onTap;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
        ),
      );
}

class _FoodCategoryChip extends StatelessWidget {
  const _FoodCategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppDarkColors.border : const Color(0xFFE6E3F0);
    final surfaceAlt =
        isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF6F5FA);
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF181826);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? _purple : surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? _purple : border),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : textPrimary,
          ),
        ),
      ),
    );
  }
}

class _MicronutrientRow extends StatelessWidget {
  const _MicronutrientRow({
    required this.label,
    required this.value,
    required this.dvRatio,
  });

  final String label;
  final String value;
  final double dvRatio;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF181826);
    final textSecondary =
        isDark ? AppDarkColors.textSecondary : const Color(0xFF6B687A);
    final percent = (dvRatio * 100).round();

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: dvRatio,
                    minHeight: 6,
                    backgroundColor: _purple.withValues(alpha: 0.14),
                    valueColor: const AlwaysStoppedAnimation<Color>(_purple),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 36,
                child: Text(
                  '$percent%',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
