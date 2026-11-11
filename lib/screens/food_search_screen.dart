// lib/screens/food_search_screen.dart

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../core/di/service_locator.dart';
import '../core/services/local_notification_service.dart';
import '../core/utils/app_error_formatter.dart';
import '../features/food_search/data/datasources/nutrition_api_datasource.dart';
import '../features/meal_tracking/presentation/pages/meal_entry_screen.dart'
    show FoodItem, FoodNutritionDetailSheet, kPopularFoods;
import '../models/food_result.dart';
import '../services/food_search_service.dart';
import '../shared/theme/app_theme.dart';

const Color kPurple = Color(AppColors.authPurple);

class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({
    super.key,
    this.mealType = 'lunch',
    this.onFoodSelected,
  });

  final String mealType; // 'breakfast' | 'lunch' | 'dinner' | 'snack'
  final Function(
    String name,
    int calories,
    double protein,
    double carbs,
    double fat,
  )? onFoodSelected;

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _requestId = 0;

  String _selectedCategory = 'All';
  final List<String> _categories = const [
    'All',
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
  ];

  List<FoodItem> _items = [];
  bool _loading = false;
  String? _error;
  final String _country = 'PK';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? AppDarkColors.background : const Color(0xFFF7F6FB);
  Color get _surface => _isDark ? AppDarkColors.surface : Colors.white;
  Color get _surfaceAlt =>
      _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF3F1FA);
  Color get _textPrimary =>
      _isDark ? AppDarkColors.textPrimary : const Color(0xFF181826);
  Color get _textSecondary =>
      _isDark ? AppDarkColors.textSecondary : const Color(0xFF6B687A);
  Color get _border =>
      _isDark ? AppDarkColors.border : const Color(0xFFE6E3F0);

  @override
  void initState() {
    super.initState();
    _items = _defaultFoodsForCategory('All');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  List<FoodItem> _defaultFoodsForCategory(String category) {
    if (category == 'All') return kPopularFoods;
    return kPopularFoods
        .where((f) => f.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      _requestId++;
      setState(() {
        _loading = false;
        _error = null;
        _items = _defaultFoodsForCategory(_selectedCategory);
      });
      return;
    }

    final currentReq = ++_requestId;
    _debounce = Timer(const Duration(milliseconds: 420), () {
      _performSearch(trimmed, currentReq);
    });
  }

  Future<void> _performSearch(String query, int reqId) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final results = <FoodItem>[];
    final seenNames = <String>{};

    try {
      // 1) Primary multi-source search (OpenFoodFacts / FatSecret / CalorieNinjas / Hybrid)
      final apiFoods = await sl<NutritionApiDataSource>().searchFoods(query);
      for (final n in apiFoods) {
        final item = FoodItem.fromNutritionFood(n);
        final key = item.name.toLowerCase();
        if (seenNames.add(key)) {
          results.add(item);
        }
      }
    } catch (e) {
      debugPrint('[FoodSearchScreen] NutritionApiDataSource error: $e');
    }

    // 2) If still empty, query FoodSearchService directly (USDA / Supabase / Gemini)
    if (results.isEmpty) {
      try {
        final fallbackResults = await FoodSearchService.search(
          query,
          countryCode: _country,
        );
        for (final r in fallbackResults) {
          final cleanName = FoodResult.cleanFoodName(r.foodName);
          debugPrint(
            '[FoodSearchScreen] Fallback hit: "$cleanName" | source: ${r.source}',
          );
          final key = cleanName.toLowerCase();
          if (seenNames.add(key)) {
            results.add(
              FoodItem(
                id: cleanName,
                name: cleanName,
                caloriesPer100g: r.calories.round(),
                proteinPer100g: r.proteinG.round(),
                carbsPer100g: r.carbsG.round(),
                fatPer100g: r.fatG.round(),
                fiberPer100g: r.fiberG > 0
                    ? r.fiberG.round()
                    : (r.carbsG * 0.08).round().clamp(1, 8),
                potassiumMgPer100g: r.potassiumMg > 0
                    ? r.potassiumMg.round()
                    : (r.carbsG * 5 + r.proteinG * 8).round().clamp(80, 600),
                calciumMgPer100g:
                    (r.proteinG * 2.5 + 20).round().clamp(20, 220),
                ironMgPer100g:
                    (r.proteinG * 0.12 + r.carbsG * 0.04).round().clamp(1, 5),
                vitaminCMgPer100g: r.carbsG > 20 ? 3 : 1,
                sodiumMgPer100g: r.sodiumMg > 0
                    ? r.sodiumMg.round()
                    : (r.calories * 1.1).round().clamp(90, 650),
                category: 'All',
                servingLabel:
                    '${r.servingQuantity.round()} ${r.servingUnit == 'grams' ? 'g' : r.servingUnit}',
                source: r.source,
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('[FoodSearchScreen] FoodSearchService error: $e');
      }
    }

    if (!mounted || reqId != _requestId) return;

    setState(() {
      _loading = false;
      _items = results;
      if (results.isEmpty) {
        _error = 'No matching food items found. Try another search term.';
      }
    });
  }

  void _selectCategory(String category) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedCategory = category;
    });
    if (_controller.text.trim().length >= 2) {
      _onQueryChanged(_controller.text);
    } else {
      setState(() {
        _error = null;
        _items = _defaultFoodsForCategory(category);
      });
    }
  }

  Future<void> _persistAndSelectMeal({
    required String foodName,
    required int calories,
    required double protein,
    required double carbs,
    required double fat,
    required String mealType,
  }) async {
    final cleanName = FoodResult.cleanFoodName(foodName);
    final targetMealType = mealType.toLowerCase() == 'all'
        ? widget.mealType.toLowerCase()
        : mealType.toLowerCase();

    if (widget.onFoodSelected != null) {
      // Parent (e.g. MealTrackingScreen) handles persistence and state update
      widget.onFoodSelected!(
        cleanName,
        calories,
        protein,
        carbs,
        fat,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$cleanName logged ($calories kcal)'),
            backgroundColor: kPurple,
          ),
        );
        Navigator.pop(context);
      }
      return;
    }

    // Standalone route persistence
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser?.id;
    final today = DateTime.now().toIso8601String().substring(0, 10);

    try {
      if (userId != null) {
        final existingMeals = await supabase
            .from('meals')
            .select('id')
            .eq('user_id', userId)
            .eq('date', today)
            .eq('meal_type', targetMealType)
            .limit(1);

        String mealId;
        if ((existingMeals as List).isNotEmpty) {
          mealId = existingMeals.first['id'] as String;
        } else {
          final newMeal = await supabase
              .from('meals')
              .insert({
                'user_id': userId,
                'date': today,
                'meal_type': targetMealType,
                'total_calories': 0,
              })
              .select('id')
              .single();
          mealId = newMeal['id'] as String;
        }

        await supabase.from('meal_items').insert({
          'meal_id': mealId,
          'food_name': cleanName,
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fat': fat,
          'fiber': 0,
          'serving_size': 100,
          'serving_unit': 'g',
        });

        LocalNotificationService.instance.triggerMealLoggedNotification(
          mealType: targetMealType,
          foodName: cleanName,
          calories: calories,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$cleanName logged to $targetMealType'),
            backgroundColor: kPurple,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('[FoodSearchScreen] Error logging food: $e');
      if (mounted) {
        AppErrorFormatter.showFloatingSnackBar(
          context,
          error: e,
          customMessage: AppErrorFormatter.isNetworkError(e)
              ? AppErrorFormatter.noInternetMessage
              : 'Could not save meal. Please try again.',
        );
      }
    }
  }

  Future<void> _openFoodDetail(FoodItem food) async {
    HapticFeedback.selectionClick();
    final defaultMeal = _selectedCategory == 'All'
        ? widget.mealType.toLowerCase()
        : _selectedCategory.toLowerCase();

    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FoodNutritionDetailSheet(
        food: food,
        initialMealType: defaultMeal,
        onMealAdded: (name, cal, prot, carb, fat, mealType) {
          _persistAndSelectMeal(
            foodName: name,
            calories: cal,
            protein: prot,
            carbs: carb,
            fat: fat,
            mealType: mealType,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isQueryActive = _controller.text.trim().length >= 2;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _textPrimary,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Search Food',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: Column(
        children: [
          // ── Search Bar & Category Chips Header ──
          Container(
            color: _surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: _surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _border),
                  ),
                  child: TextField(
                    controller: _controller,
                    onChanged: _onQueryChanged,
                    onSubmitted: (q) {
                      if (q.trim().length >= 2) {
                        _debounce?.cancel();
                        _performSearch(q.trim(), ++_requestId);
                      }
                    },
                    textInputAction: TextInputAction.search,
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: AppTheme.borderlessDecoration(
                      hintText: 'Search food (e.g. Aloo Paratha, Rice, Chicken)',
                      hintStyle: TextStyle(
                        color: _textSecondary.withValues(alpha: 0.75),
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: _textSecondary,
                        size: 22,
                      ),
                      suffixIcon: _loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: kPurple,
                                ),
                              ),
                            )
                          : (_controller.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.cancel_rounded,
                                    size: 18,
                                    color: _textSecondary,
                                  ),
                                  onPressed: () {
                                    _controller.clear();
                                    _onQueryChanged('');
                                  },
                                )
                              : null),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final selected = _selectedCategory == cat;
                      return GestureDetector(
                        onTap: () => _selectCategory(cat),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? kPurple : _surfaceAlt,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected ? kPurple : _border,
                            ),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : _textPrimary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, thickness: 1, color: _border),

          // ── Section Title Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isQueryActive
                      ? 'SEARCH RESULTS'
                      : (_selectedCategory == 'All'
                          ? 'POPULAR FOODS'
                          : '${_selectedCategory.toUpperCase()} FOODS'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _textSecondary,
                    letterSpacing: 0.6,
                  ),
                ),
                if (!_loading && _items.isNotEmpty)
                  Text(
                    '${_items.length} items · Tap for micronutrients',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: kPurple,
                    ),
                  ),
              ],
            ),
          ),

          // ── Food Results List ──
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: kPurple),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 48,
                                color: _textSecondary.withValues(alpha: 0.45),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _FoodResultCard(
                          food: _items[i],
                          isDark: _isDark,
                          surface: _surface,
                          surfaceAlt: _surfaceAlt,
                          textPrimary: _textPrimary,
                          textSecondary: _textSecondary,
                          border: _border,
                          onInspectDetails: () => _openFoodDetail(_items[i]),
                          onQuickLog: (grams, cal, prot, carb, fat) {
                            _persistAndSelectMeal(
                              foodName: _items[i].name,
                              calories: cal,
                              protein: prot,
                              carbs: carb,
                              fat: fat,
                              mealType: _selectedCategory == 'All'
                                  ? widget.mealType
                                  : _selectedCategory,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Unified Professional Food Result Card
// ─────────────────────────────────────────────
class _FoodResultCard extends StatefulWidget {
  const _FoodResultCard({
    required this.food,
    required this.isDark,
    required this.surface,
    required this.surfaceAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.onInspectDetails,
    required this.onQuickLog,
  });

  final FoodItem food;
  final bool isDark;
  final Color surface;
  final Color surfaceAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final VoidCallback onInspectDetails;
  final void Function(
    double grams,
    int calories,
    double protein,
    double carbs,
    double fat,
  ) onQuickLog;

  @override
  State<_FoodResultCard> createState() => _FoodResultCardState();
}

class _FoodResultCardState extends State<_FoodResultCard> {
  double _quantity = 100.0;
  late final TextEditingController _qtyController;

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(text: '100');
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQuantity(double q) {
    HapticFeedback.selectionClick();
    final clamped = q.clamp(1.0, 2000.0);
    setState(() {
      _quantity = clamped;
      _qtyController.text = clamped == clamped.roundToDouble()
          ? clamped.round().toString()
          : clamped.toStringAsFixed(1);
    });
  }

  double get _factor => _quantity / 100.0;
  int get _cal => (widget.food.caloriesPer100g * _factor).round();
  double get _prot =>
      double.parse((widget.food.proteinPer100g * _factor).toStringAsFixed(1));
  double get _carb =>
      double.parse((widget.food.carbsPer100g * _factor).toStringAsFixed(1));
  double get _fat =>
      double.parse((widget.food.fatPer100g * _factor).toStringAsFixed(1));

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Food Name & View Micronutrients Button
          GestureDetector(
            onTap: widget.onInspectDetails,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: widget.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.restaurant_rounded,
                    color: kPurple,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.food.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: widget.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Tap to view full micronutrients & details',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: widget.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: widget.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: widget.border),
                  ),
                  child: const Text(
                    'Details',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: kPurple,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Unified Single-Color Macro Row
          Row(
            children: [
              _UnifiedMacroPill(
                label: 'Calories',
                value: '$_cal kcal',
                isPrimary: true,
                surfaceAlt: widget.surfaceAlt,
                textPrimary: widget.textPrimary,
              ),
              const SizedBox(width: 8),
              _UnifiedMacroPill(
                label: 'P',
                value: '${_prot}g',
                surfaceAlt: widget.surfaceAlt,
                textPrimary: widget.textPrimary,
              ),
              const SizedBox(width: 8),
              _UnifiedMacroPill(
                label: 'C',
                value: '${_carb}g',
                surfaceAlt: widget.surfaceAlt,
                textPrimary: widget.textPrimary,
              ),
              const SizedBox(width: 8),
              _UnifiedMacroPill(
                label: 'F',
                value: '${_fat}g',
                surfaceAlt: widget.surfaceAlt,
                textPrimary: widget.textPrimary,
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Portion Adjuster & Quick Log Row
          Row(
            children: [
              _QtyBtn(
                icon: Icons.remove_rounded,
                surfaceAlt: widget.surfaceAlt,
                border: widget.border,
                onTap: () => _setQuantity(_quantity - 10),
              ),
              const SizedBox(width: 8),
              Container(
                width: 78,
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: widget.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kPurple, width: 1.5),
                ),
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: widget.textPrimary,
                  ),
                  decoration: AppTheme.borderlessDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    suffixText: 'g',
                    suffixStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kPurple,
                    ),
                  ),
                  onChanged: (val) {
                    final parsed = double.tryParse(val);
                    if (parsed != null && parsed > 0) {
                      setState(() {
                        _quantity = parsed.clamp(1.0, 2000.0);
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              _QtyBtn(
                icon: Icons.add_rounded,
                surfaceAlt: widget.surfaceAlt,
                border: widget.border,
                onTap: () => _setQuantity(_quantity + 10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () => widget.onQuickLog(
                      _quantity,
                      _cal,
                      _prot,
                      _carb,
                      _fat,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPurple,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Add to Meal',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnifiedMacroPill extends StatelessWidget {
  const _UnifiedMacroPill({
    required this.label,
    required this.value,
    required this.surfaceAlt,
    required this.textPrimary,
    this.isPrimary = false,
  });

  final String label;
  final String value;
  final Color surfaceAlt;
  final Color textPrimary;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isPrimary ? kPurple.withValues(alpha: 0.12) : surfaceAlt,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          isPrimary ? value : '$label: $value',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isPrimary ? kPurple : textPrimary,
          ),
        ),
      );
}

class _QtyBtn extends StatelessWidget {
  const _QtyBtn({
    required this.icon,
    required this.surfaceAlt,
    required this.border,
    required this.onTap,
  });

  final IconData icon;
  final Color surfaceAlt;
  final Color border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 38,
          decoration: BoxDecoration(
            color: surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
          ),
          child: Icon(icon, size: 18, color: kPurple),
        ),
      );
}
