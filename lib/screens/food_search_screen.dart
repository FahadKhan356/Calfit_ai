// lib/screens/food_search_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/di/service_locator.dart';
import '../core/services/local_notification_service.dart';
import '../core/theme/cf_tokens.dart';
import '../core/utils/app_error_formatter.dart';
import '../features/food_search/data/datasources/nutrition_api_datasource.dart';
import '../features/meal_tracking/presentation/pages/meal_entry_screen.dart'
    show FoodItem, FoodNutritionDetailSheet, kPopularFoods;
import '../models/food_result.dart';
import '../services/food_search_service.dart';
import '../shared/widgets/cf_widgets.dart';

class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({
    super.key,
    this.mealType = 'lunch',
    this.onFoodSelected,
  });

  final String mealType; // 'breakfast' | 'lunch' | 'dinner' | 'snack'
  final void Function(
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
  final _searchFocus = FocusNode();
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

  @override
  void initState() {
    super.initState();
    _items = _defaultFoodsForCategory('All');
    _searchFocus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _searchFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() {});
    }
  }

  List<FoodItem> _defaultFoodsForCategory(String category) {
    if (category == 'All') {
      return kPopularFoods;
    }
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
      unawaited(_performSearch(trimmed, currentReq));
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
    } on Object catch (e) {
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
      } on Object catch (e) {
        debugPrint('[FoodSearchScreen] FoodSearchService error: $e');
      }
    }

    if (!mounted || reqId != _requestId) {
      return;
    }

    setState(() {
      _loading = false;
      _items = results;
      if (results.isEmpty) {
        _error = 'No matching food items found. Try another search term.';
      }
    });
  }

  void _selectCategory(String category) {
    unawaited(HapticFeedback.selectionClick());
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

  void _showLoggedSnackBar(String message) {
    final c = context.cf;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: c.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.border),
        ),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: CF.volt, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: CFType.body(13, color: c.text, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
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
        _showLoggedSnackBar('$cleanName logged ($calories kcal)');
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

        unawaited(
          LocalNotificationService.instance.triggerMealLoggedNotification(
            mealType: targetMealType,
            foodName: cleanName,
            calories: calories,
          ),
        );
      }

      if (mounted) {
        _showLoggedSnackBar('$cleanName logged to $targetMealType');
        Navigator.pop(context);
      }
    } on Object catch (e) {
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
    unawaited(HapticFeedback.selectionClick());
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
          unawaited(
            _persistAndSelectMeal(
              foodName: name,
              calories: cal,
              protein: prot,
              carbs: carb,
              fat: fat,
              mealType: mealType,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final isQueryActive = _controller.text.trim().length >= 2;
    final focused = _searchFocus.hasFocus;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ── Athletic Header ──
            CFScreenHeader(
              title: 'FOOD SEARCH',
              subtitle: 'DATABASE',
              onBack: () => Navigator.pop(context),
            ),

            // ── Search Bar & Category Chips ──
            Padding(
              padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 12),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(CF.rTile),
                      border: Border.all(
                        color: focused ? CF.volt : c.border,
                        width: focused ? 1.6 : 1,
                      ),
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _searchFocus,
                      onChanged: _onQueryChanged,
                      onSubmitted: (q) {
                        if (q.trim().length >= 2) {
                          _debounce?.cancel();
                          unawaited(_performSearch(q.trim(), ++_requestId));
                        }
                      },
                      textInputAction: TextInputAction.search,
                      textAlignVertical: TextAlignVertical.center,
                      cursorColor: c.accentText,
                      style: CFType.title(
                        15,
                        color: c.text,
                        weight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Search food (e.g. Chicken, Oats, Rice, Paratha)',
                        hintStyle: CFType.body(14, color: c.textFaint),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: focused ? c.accentText : c.textMuted,
                          size: 22,
                        ),
                        suffixIcon: _loading
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: c.accentText,
                                  ),
                                ),
                              )
                            : (_controller.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.cancel_rounded,
                                      size: 18,
                                      color: c.textMuted,
                                    ),
                                    onPressed: () {
                                      _controller.clear();
                                      _onQueryChanged('');
                                    },
                                  )
                                : null),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        return CFChip(
                          label: cat,
                          selected: _selectedCategory == cat,
                          onTap: () => _selectCategory(cat),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // ── Section Bar ──
            Padding(
              padding: const EdgeInsets.fromLTRB(CF.pagePad, 6, CF.pagePad, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CFLabel(
                    isQueryActive
                        ? 'SEARCH RESULTS'
                        : (_selectedCategory == 'All'
                            ? 'POPULAR FOODS'
                            : '${_selectedCategory.toUpperCase()} FOODS'),
                  ),
                  if (!_loading && _items.isNotEmpty)
                    Text(
                      '${_items.length} ITEMS',
                      style: CFType.label(
                        color: c.accentText,
                        size: 10.5,
                        weight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),

            // ── Food Results List ──
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: c.accentText),
                    )
                  : _error != null
                      ? Center(
                          child: CFEmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'NO MATCHES',
                            message: _error,
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            CF.pagePad,
                            2,
                            CF.pagePad,
                            32,
                          ),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: CF.gap),
                          itemBuilder: (context, i) => _FoodResultCard(
                            food: _items[i],
                            onInspectDetails: () => _openFoodDetail(_items[i]),
                            onQuickLog: (grams, cal, prot, carb, fat) {
                              unawaited(
                                _persistAndSelectMeal(
                                  foodName: _items[i].name,
                                  calories: cal,
                                  protein: prot,
                                  carbs: carb,
                                  fat: fat,
                                  mealType: _selectedCategory == 'All'
                                      ? widget.mealType
                                      : _selectedCategory,
                                ),
                              );
                            },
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
//  Athletic Food Result Card
// ─────────────────────────────────────────────
class _FoodResultCard extends StatefulWidget {
  const _FoodResultCard({
    required this.food,
    required this.onInspectDetails,
    required this.onQuickLog,
  });

  final FoodItem food;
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
  double _quantity = 100;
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
    unawaited(HapticFeedback.selectionClick());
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
    final c = context.cf;

    return CFCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Name + Macros on left, Condensed Calories + Quick '+' on right
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: widget.onInspectDetails,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: c.surfaceAlt,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: c.borderSubtle),
                        ),
                        child: Icon(
                          Icons.restaurant_rounded,
                          color: c.accentText,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CFType.title(15.5, color: c.text),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                _MacroDot(
                                  label: 'P',
                                  value: '${_prot}g',
                                  color: CF.protein,
                                ),
                                _MacroDot(
                                  label: 'C',
                                  value: '${_carb}g',
                                  color: CF.carbs,
                                ),
                                _MacroDot(
                                  label: 'F',
                                  value: '${_fat}g',
                                  color: CF.fat,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Condensed Calorie Scoreboard
              GestureDetector(
                onTap: widget.onInspectDetails,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$_cal',
                      style: CFType.number(28, color: c.text),
                    ),
                    CFLabel('KCAL', size: 9.5, color: c.textMuted),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Quick '+' Volt Log Button
              CFPressable(
                onTap: () => widget.onQuickLog(
                  _quantity,
                  _cal,
                  _prot,
                  _carb,
                  _fat,
                ),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: CF.volt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: CF.onVolt,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: c.borderSubtle),
          const SizedBox(height: 12),

          // Bottom row: Portion Adjuster + Micronutrients Details Button
          Row(
            children: [
              _QtyBtn(
                icon: Icons.remove_rounded,
                onTap: () => _setQuantity(_quantity - 10),
              ),
              const SizedBox(width: 6),
              Container(
                width: 76,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  cursorColor: c.accentText,
                  style: CFType.number(18, color: c.text),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 7),
                    suffixText: 'g',
                    suffixStyle: CFType.label(
                      color: c.accentText,
                      size: 11,
                      weight: FontWeight.w800,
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
              const SizedBox(width: 6),
              _QtyBtn(
                icon: Icons.add_rounded,
                onTap: () => _setQuantity(_quantity + 10),
              ),
              const Spacer(),
              CFPressable(
                onTap: widget.onInspectDetails,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'NUTRIENTS',
                        style: CFType.label(
                          color: c.text,
                          size: 10.5,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: c.accentText,
                      ),
                    ],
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

class _MacroDot extends StatelessWidget {
  const _MacroDot({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          '$label $value',
          style: CFType.body(11.5, color: c.textMuted, weight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _QtyBtn extends StatelessWidget {
  const _QtyBtn({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.border),
        ),
        child: Icon(icon, size: 17, color: c.text),
      ),
    );
  }
}
