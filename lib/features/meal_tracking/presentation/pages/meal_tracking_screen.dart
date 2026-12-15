import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../core/services/calorie_goal_resolver.dart';
import '../../../../core/services/home_data_cache.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../models/food_result.dart';
import '../../../../screens/camera_scan_screen.dart';
import '../../../../screens/food_search_screen.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import 'food_nutrition_detail_sheet.dart';
import 'meal_entry_screen.dart' show MealEntryBottomSheet;

// ─────────────────────────────────────────────
//  Meal Entry Model
// ─────────────────────────────────────────────
class MealLog {
  MealLog({
    required this.foodName,
    required this.calories,
    required this.mealType,
    required this.date,
    this.mealId = '',
    this.itemId = '',
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.servingSize = 100,
    this.servingUnit = 'g',
  });

  final String mealId;
  final String itemId;
  final String foodName;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final double servingSize;
  final String servingUnit;
  final String mealType;
  final DateTime date;
}

class _MealCategorySpec {
  const _MealCategorySpec({
    required this.key,
    required this.label,
    required this.icon,
  });

  final String key;
  final String label;
  final IconData icon;
}

const _kMealCategories = <_MealCategorySpec>[
  _MealCategorySpec(
    key: 'breakfast',
    label: 'Breakfast',
    icon: Icons.free_breakfast_rounded,
  ),
  _MealCategorySpec(
    key: 'lunch',
    label: 'Lunch',
    icon: Icons.lunch_dining_rounded,
  ),
  _MealCategorySpec(
    key: 'dinner',
    label: 'Dinner',
    icon: Icons.dinner_dining_rounded,
  ),
  _MealCategorySpec(
    key: 'snack',
    label: 'Snack',
    icon: Icons.cookie_rounded,
  ),
];

// ─────────────────────────────────────────────
//  Meal Tracking Screen
// ─────────────────────────────────────────────
class MealTrackingScreen extends StatefulWidget {
  const MealTrackingScreen({super.key});

  @override
  State<MealTrackingScreen> createState() => _MealTrackingScreenState();
}

class _MealTrackingScreenState extends State<MealTrackingScreen> {
  int totalCalories = 0;
  int calorieGoal = 0;
  double totalProtein = 0, totalCarbs = 0, totalFat = 0;
  List<MealLog> todaysMeals = [];
  String _selectedFilter = 'all'; // 'all', 'breakfast', 'lunch', 'dinner', 'snack'

  // Dynamic targets based on calorie goal
  double get targetProtein =>
      calorieGoal > 0 ? (calorieGoal * 0.25 / 4).roundToDouble() : 130.0;
  double get targetCarbs =>
      calorieGoal > 0 ? (calorieGoal * 0.50 / 4).roundToDouble() : 250.0;
  double get targetFat =>
      calorieGoal > 0 ? (calorieGoal * 0.25 / 9).roundToDouble() : 65.0;

  List<MealLog> get filteredMeals {
    if (_selectedFilter == 'all') {
      return todaysMeals;
    }
    return todaysMeals
        .where((m) => m.mealType.toLowerCase() == _selectedFilter)
        .toList();
  }

  int get filteredCalories =>
      filteredMeals.fold<int>(0, (sum, m) => sum + m.calories);

  List<MealLog> _mealsForCategory(String key) =>
      todaysMeals.where((m) => m.mealType.toLowerCase() == key).toList();

  @override
  void initState() {
    super.initState();
    _initFromCache();
    _loadData();
  }

  void _initFromCache() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      final cached = HomeDataCache.getCached(user.id);
      if (cached != null) {
        totalCalories = cached.consumedCalories;
        calorieGoal = cached.targetCalories > 0 ? cached.targetCalories : 2000;
        totalProtein = cached.consumedProtein;
        totalCarbs = cached.consumedCarbs;
        totalFat = cached.consumedFat;
      }
    }
  }

  Future<void> _loadData() async {
    final user = Supabase.instance.client.auth.currentUser;
    try {
      final goal = user != null
          ? await CalorieGoalResolver.resolve(user.id)
          : CalorieGoalResolver.defaultCalories;

      var cal = 0, protein = 0.0, carbs = 0.0, fat = 0.0;
      final meals = <MealLog>[];
      if (user != null) {
        final entities =
            await sl<MealRepository>().getMealsByDate(user.id, DateTime.now());
        for (final meal in entities) {
          for (final item in meal.items) {
            cal += item.calories;
            protein += item.protein;
            carbs += item.carbs;
            fat += item.fat;
            meals.add(MealLog(
              mealId: meal.id,
              itemId: item.id,
              foodName: FoodResult.cleanFoodName(item.foodName),
              calories: item.calories,
              protein: item.protein,
              carbs: item.carbs,
              fat: item.fat,
              fiber: item.fiber,
              servingSize: item.servingSize,
              servingUnit: item.servingUnit,
              mealType: meal.mealType,
              date: meal.date,
            ));
          }
        }
      }

      if (!mounted) {
        return;
      }
      setState(() {
        totalCalories = cal;
        calorieGoal = goal;
        totalProtein = protein;
        totalCarbs = carbs;
        totalFat = fat;
        todaysMeals = meals;
      });

      if (user != null) {
        HomeDataCache.updateNutrition(
          user.id,
          consumedCalories: cal,
          consumedProtein: protein,
          consumedCarbs: carbs,
          consumedFat: fat,
          targetCalories: goal,
        );
      }
    } on Object catch (e) {
      debugPrint('MealTracking _loadData error: $e');
    }
  }

  void _showMealEntryDialog([String? defaultMealType]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MealEntryBottomSheet(
        onSearchFood: () {
          Navigator.pop(context);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => FoodSearchScreen(
                mealType: defaultMealType ??
                    (_selectedFilter == 'all' ? 'lunch' : _selectedFilter),
                onFoodSelected: (foodName, calories, protein, carbs, fat) {
                  _addMealFromSearch(
                    foodName,
                    calories,
                    protein,
                    carbs,
                    fat,
                    defaultMealType ?? _selectedFilter,
                  );
                },
              ),
            ),
          );
        },
        onMealAdded: (foodName, calories, protein, carbs, fat, mealType) async {
          unawaited(HapticFeedback.lightImpact());
          final now = DateTime.now();
          final user = Supabase.instance.client.auth.currentUser;

          setState(() {
            totalCalories += calories;
            totalProtein += protein;
            totalCarbs += carbs;
            totalFat += fat;
            todaysMeals.add(
              MealLog(
                foodName: foodName,
                calories: calories,
                protein: protein,
                carbs: carbs,
                fat: fat,
                mealType: mealType,
                date: now,
              ),
            );
          });

          if (user != null) {
            HomeDataCache.updateNutrition(
              user.id,
              consumedCalories: totalCalories,
              consumedProtein: totalProtein,
              consumedCarbs: totalCarbs,
              consumedFat: totalFat,
            );
            HomeDataRefreshNotifier.instance.refresh();
          }

          if (user == null) {
            return;
          }
          try {
            await sl<MealRepository>().addFoodToMeal(
              userId: user.id,
              mealType: mealType.toLowerCase(),
              foodName: foodName,
              calories: calories,
              protein: protein,
              carbs: carbs,
              fat: fat,
              servingSize: 100,
              servingUnit: 'g',
              date: now,
            );
            if (mounted) {
              await _loadData();
            }
            HomeDataRefreshNotifier.instance.refresh();
          } on Object catch (e) {
            debugPrint('Failed to persist meal: $e');
          }
        },
      ),
    );
  }

  Future<void> _addMealFromSearch(
    String foodName,
    int calories,
    double protein,
    double carbs,
    double fat, [
    String mealType = 'lunch',
  ]) async {
    unawaited(HapticFeedback.lightImpact());
    final now = DateTime.now();
    final user = Supabase.instance.client.auth.currentUser;
    final type = mealType == 'all' ? 'lunch' : mealType;

    setState(() {
      totalCalories += calories;
      totalProtein += protein;
      totalCarbs += carbs;
      totalFat += fat;
      todaysMeals.add(
        MealLog(
          foodName: foodName,
          calories: calories,
          protein: protein,
          carbs: carbs,
          fat: fat,
          mealType: type,
          date: now,
        ),
      );
    });

    if (user != null) {
      HomeDataCache.updateNutrition(
        user.id,
        consumedCalories: totalCalories,
        consumedProtein: totalProtein,
        consumedCarbs: totalCarbs,
        consumedFat: totalFat,
      );
      HomeDataRefreshNotifier.instance.refresh();
    }

    if (user == null) {
      return;
    }
    try {
      await sl<MealRepository>().addFoodToMeal(
        userId: user.id,
        mealType: type,
        foodName: foodName,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
        servingSize: 100,
        servingUnit: 'g',
        date: now,
      );
      if (mounted) {
        await _loadData();
      }
      HomeDataRefreshNotifier.instance.refresh();
    } on Object catch (e) {
      debugPrint('Failed to add meal from search: $e');
    }
  }

  Future<void> _removeMeal(MealLog meal) async {
    unawaited(HapticFeedback.mediumImpact());
    final user = Supabase.instance.client.auth.currentUser;

    setState(() {
      totalCalories = (totalCalories - meal.calories).clamp(0, 999999);
      totalProtein = (totalProtein - meal.protein).clamp(0.0, 9999.0);
      totalCarbs = (totalCarbs - meal.carbs).clamp(0.0, 9999.0);
      totalFat = (totalFat - meal.fat).clamp(0.0, 9999.0);
      todaysMeals.removeWhere((m) => m.itemId == meal.itemId);
    });

    if (user != null) {
      HomeDataCache.updateNutrition(
        user.id,
        consumedCalories: totalCalories,
        consumedProtein: totalProtein,
        consumedCarbs: totalCarbs,
        consumedFat: totalFat,
      );
      HomeDataRefreshNotifier.instance.refresh();
    }

    if (user == null || meal.itemId.isEmpty || meal.mealId.isEmpty) {
      return;
    }

    try {
      await sl<MealRepository>().deleteMealItem(meal.itemId, meal.mealId);
    } on Object catch (e) {
      debugPrint('Failed to delete meal item: $e');
    }
    if (mounted) {
      await _loadData();
    }
    HomeDataRefreshNotifier.instance.refresh();
  }

  int _countMeals(String type) {
    if (type == 'all') {
      return todaysMeals.length;
    }
    return todaysMeals.where((m) => m.mealType.toLowerCase() == type).length;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final remainingKcal = calorieGoal - totalCalories;
    final progress =
        calorieGoal > 0 ? (totalCalories / calorieGoal).clamp(0.0, 1.0) : 0.0;
    final isOver = remainingKcal < 0;

    final visibleCategories = _selectedFilter == 'all'
        ? _kMealCategories
        : _kMealCategories.where((cat) => cat.key == _selectedFilter).toList();

    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: CFPressable(
        onTap: _showMealEntryDialog,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: CF.volt,
            borderRadius: BorderRadius.circular(CF.rPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_rounded, color: CF.onVolt, size: 22),
              const SizedBox(width: 6),
              Text(
                'LOG MEAL',
                style: CFType.label(
                  color: CF.onVolt,
                  size: 13,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            CFScreenHeader(
              title: 'MEALS',
              subtitle: 'DAILY LOG',
              actions: [
                CFIconButton(
                  icon: Icons.camera_alt_rounded,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CameraScanScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                CFIconButton(
                  icon: Icons.add_rounded,
                  filled: true,
                  onTap: _showMealEntryDialog,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  CF.pagePad,
                  4,
                  CF.pagePad,
                  96,
                ),
                children: [
                  // ─── Compact Calorie & Macro Summary Card ───
                  CFCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const CFLabel('CALORIES TODAY'),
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
                                          '$totalCalories',
                                          style: CFType.number(
                                            42,
                                            color: c.text,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '/ $calorieGoal kcal',
                                          style: CFType.title(
                                            14,
                                            color: c.textMuted,
                                            weight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                CFTag(
                                  '${(progress * 100).round()}%',
                                  color: isOver ? CF.error : CF.volt,
                                  textColor: isOver ? Colors.white : CF.onVolt,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isOver
                                      ? '${remainingKcal.abs()} over'
                                      : '$remainingKcal left',
                                  style: CFType.body(
                                    12,
                                    color: isOver ? CF.error : c.textMuted,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        CFBar(
                          value: progress,
                          color: isOver ? CF.error : CF.volt,
                          height: 8,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _macroTile(
                                c: c,
                                label: 'PROTEIN',
                                current: totalProtein,
                                target: targetProtein,
                                color: CF.protein,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _macroTile(
                                c: c,
                                label: 'CARBS',
                                current: totalCarbs,
                                target: targetCarbs,
                                color: CF.carbs,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _macroTile(
                                c: c,
                                label: 'FAT',
                                current: totalFat,
                                target: targetFat,
                                color: CF.fat,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CF.gap),

                  // ─── Quick Scan Meal Strip ───
                  CFCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CameraScanScreen(),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        const CFIconBadge(
                          icon: Icons.camera_alt_rounded,
                          color: CF.volt,
                          size: 38,
                          solid: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SCAN MEAL',
                                style: CFType.display(18, color: c.text),
                              ),
                              Text(
                                'Snap a photo for instant AI macros',
                                style: CFType.body(12, color: c.textMuted),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: c.textFaint,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ─── Filter Chips ───
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _filterChip('all', 'All (${_countMeals('all')})'),
                        _filterChip(
                          'breakfast',
                          'Breakfast (${_countMeals('breakfast')})',
                        ),
                        _filterChip(
                          'lunch',
                          'Lunch (${_countMeals('lunch')})',
                        ),
                        _filterChip(
                          'dinner',
                          'Dinner (${_countMeals('dinner')})',
                        ),
                        _filterChip(
                          'snack',
                          'Snacks (${_countMeals('snack')})',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ─── Subtotal Header ───
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CFLabel(
                        _selectedFilter == 'all'
                            ? 'TODAY\'S MEALS'
                            : '${_selectedFilter.toUpperCase()} MEALS',
                      ),
                      Text(
                        '$filteredCalories kcal · ${filteredMeals.length} items',
                        style: CFType.title(
                          12.5,
                          color: c.accentText,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ─── Meal Category Sections ───
                  for (final cat in visibleCategories) ...[
                    _MealCategoryCard(
                      spec: cat,
                      meals: _mealsForCategory(cat.key),
                      onAdd: () => _showMealEntryDialog(cat.key),
                      onMealTap: (meal) {
                        FoodNutritionDetailSheet.show(
                          context,
                          meal: meal,
                          onRemove: () => _removeMeal(meal),
                          dailyCalorieGoal: calorieGoal,
                        );
                      },
                      onMealRemove: _confirmRemoveMeal,
                    ),
                    const SizedBox(height: CF.gap),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroTile({
    required CFPalette c,
    required String label,
    required double current,
    required double target,
    required Color color,
  }) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: c.tile(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.label(color: c.textMuted, size: 9.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${current.round()}',
                  style: CFType.number(22, color: c.text),
                ),
                const SizedBox(width: 2),
                Text(
                  '/${target.round()}g',
                  style: CFType.body(
                    11,
                    color: c.textMuted,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          CFBar(value: ratio, color: color, height: 5),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: CFChip(
          label: label,
          selected: _selectedFilter == key,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedFilter = key);
          },
        ),
      );

  void _confirmRemoveMeal(MealLog meal) {
    final c = context.cf;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rCard),
          side: BorderSide(color: c.border),
        ),
        title: Text(
          'REMOVE FOOD?',
          style: CFType.display(22, color: c.text),
        ),
        content: Text(
          'Remove "${meal.foodName}" from your meal log?',
          style: CFType.body(14, color: c.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'CANCEL',
              style: CFType.label(color: c.textMuted, size: 12),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _removeMeal(meal);
            },
            child: Text(
              'REMOVE',
              style: CFType.label(color: CF.error, size: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Meal Category Section Card
// ─────────────────────────────────────────────
class _MealCategoryCard extends StatelessWidget {
  const _MealCategoryCard({
    required this.spec,
    required this.meals,
    required this.onAdd,
    required this.onMealTap,
    required this.onMealRemove,
  });

  final _MealCategorySpec spec;
  final List<MealLog> meals;
  final VoidCallback onAdd;
  final ValueChanged<MealLog> onMealTap;
  final ValueChanged<MealLog> onMealRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final subtotal = meals.fold<int>(0, (sum, m) => sum + m.calories);

    return CFCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category header + Volt '+' CTA
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(spec.icon, size: 20, color: c.accentText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.label.toUpperCase(),
                      style: CFType.display(20, color: c.text),
                    ),
                    Text(
                      meals.isEmpty
                          ? 'No items logged'
                          : '$subtotal kcal · ${meals.length} ${meals.length == 1 ? 'item' : 'items'}',
                      style: CFType.body(12, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              CFIconButton(
                icon: Icons.add_rounded,
                size: 36,
                filled: true,
                onTap: onAdd,
              ),
            ],
          ),

          if (meals.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.borderSubtle),
            for (var i = 0; i < meals.length; i++) ...[
              _MealItemRow(
                meal: meals[i],
                onTap: () => onMealTap(meals[i]),
                onRemove: () => onMealRemove(meals[i]),
              ),
              if (i < meals.length - 1) Divider(height: 1, color: c.borderSubtle),
            ],
          ],
        ],
      ),
    );
  }
}

class _MealItemRow extends StatelessWidget {
  const _MealItemRow({
    required this.meal,
    required this.onTap,
    required this.onRemove,
  });

  final MealLog meal;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meal.foodName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.title(14.5, color: c.text),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _macroPill('P', '${meal.protein.round()}g', CF.protein, c),
                      _macroPill('C', '${meal.carbs.round()}g', CF.carbs, c),
                      _macroPill('F', '${meal.fat.round()}g', CF.fat, c),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${meal.calories}',
                  style: CFType.number(24, color: c.text),
                ),
                Text(
                  'KCAL',
                  style: CFType.label(color: c.textFaint, size: 9),
                ),
              ],
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRemove,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: c.textFaint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroPill(String label, String value, Color color, CFPalette c) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              '$label $value',
              style: CFType.body(11, color: c.text, weight: FontWeight.w600),
            ),
          ],
        ),
      );
}
