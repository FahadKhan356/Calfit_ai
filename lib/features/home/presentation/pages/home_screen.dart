import 'dart:async';

import 'package:fitfuel_ai/core/config/routes.dart';
import 'package:fitfuel_ai/core/di/service_locator.dart';
import 'package:fitfuel_ai/core/domain/entities/goal_entity.dart';
import 'package:fitfuel_ai/core/domain/entities/meal_entity.dart';
import 'package:fitfuel_ai/core/domain/entities/user_profile_entity.dart';
import 'package:fitfuel_ai/core/domain/usecases/all_usecases.dart';
import 'package:fitfuel_ai/core/services/calorie_goal_resolver.dart';
import 'package:fitfuel_ai/core/services/home_data_cache.dart';
import 'package:fitfuel_ai/core/services/home_data_refresh_notifier.dart';
import 'package:fitfuel_ai/core/services/streak_service.dart';
import 'package:fitfuel_ai/core/services/water_goal_resolver.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/theme/theme_controller.dart';
import 'package:fitfuel_ai/core/utils/fitness_calculator.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../screens/camera_scan_screen.dart';
import '../../../ai_coach/presentation/pages/ai_coach_screen.dart';
import '../../../analytics/presentation/pages/analytics_screen.dart';
import '../../../meal_tracking/presentation/pages/food_nutrition_detail_sheet.dart';
import '../../../meal_tracking/presentation/pages/meal_tracking_screen.dart'
    show MealLog;
import '../../../posture_coach/screens/posture_coach_screen.dart';
import '../../../posture_coach/services/calories_calculator.dart';
import '../../../posture_coach/widgets/burned_calories_card.dart';
import '../../../profile/presentation/pages/profile_screen.dart';

// ─────────────────────────────────────────────
//  Home Screen
// ─────────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _navIndex = 0;
  bool _isNavVisible = true;

  void _switchTab(int index) {
    if (index == _navIndex) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _navIndex = index;
      _isNavVisible = true;
    });
    if (index == 3) {
      // Switched to Coach tab: trigger fresh sync with logged meals/water
      HomeDataRefreshNotifier.instance.refresh();
    }
  }

  void _toggleNav() {
    setState(() => _isNavVisible = !_isNavVisible);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final mediaQuery = MediaQuery.of(context);
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 0;
    final safeBottom = mediaQuery.padding.bottom;
    final coachBottomPadding = isKeyboardOpen
        ? 4.0
        : (_isNavVisible ? safeBottom + 116.0 : safeBottom + 60.0);

    return Scaffold(
      backgroundColor: c.bg,
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: _navIndex,
            children: [
              _HomeContent(
                onNavigateToProfile: () => _switchTab(4),
                onNavigateToCoach: () => _switchTab(3),
              ),
              const AnalyticsScreen(),
              const CameraScanScreen(embedded: true),
              AiCoachScreen(bottomPadding: coachBottomPadding),
              const ProfileScreen(),
            ],
          ),

          // ── Bottom Navigation Overlay (Hidden while typing so it never crowds inputs) ──
          if (!isKeyboardOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    ...previousChildren,
                    if (currentChild != null) currentChild,
                  ],
                ),
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 1.2),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                ),
                child: _isNavVisible
                    ? KeyedSubtree(
                        key: const ValueKey('expanded_bottom_nav'),
                        child: _BottomNav(
                          currentIndex: _navIndex,
                          onTap: _switchTab,
                          onToggleVisibility: _toggleNav,
                        ),
                      )
                    : KeyedSubtree(
                        key: const ValueKey('collapsed_menu_pill'),
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              heightFactor: 1,
                              child: CFPressable(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  _toggleNav();
                                },
                                haptic: false,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: CF.volt,
                                    borderRadius:
                                        BorderRadius.circular(CF.rPill),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.28),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.keyboard_arrow_up_rounded,
                                        color: CF.onVolt,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'MENU',
                                        style: CFType.label(
                                          color: CF.onVolt,
                                          size: 12,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Home Tab Content
// ─────────────────────────────────────────────
class _HomeContent extends StatefulWidget {
  const _HomeContent({
    this.onNavigateToProfile,
    this.onNavigateToCoach,
  });

  final VoidCallback? onNavigateToProfile;
  final VoidCallback? onNavigateToCoach;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;

  // ── Real, DB-backed dashboard data ──
  String _greetingName = 'there';
  String? _avatarUrl;
  int _dailyGoalKcal = 2000;
  int _consumedKcal = 0;
  int _burnedKcal = 0;
  List<Map<String, dynamic>> _workoutSessions = const [];
  double _proteinTarget = 0, _proteinConsumed = 0;
  double _carbsTarget = 0, _carbsConsumed = 0;
  double _fatTarget = 0, _fatConsumed = 0;
  int _waterTotalMl = 0;
  int _waterTargetMl = 2000;
  int _streak = 0;
  bool _streakTodayActive = false;
  List<MealEntity> _meals = const [];
  bool _loading = true;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();

    // Reload dashboard whenever meal logging (or similar) signals a change.
    HomeDataRefreshNotifier.instance.addListener(_onExternalRefresh);

    _initFromCache();
    _loadData();
  }

  void _onExternalRefresh() {
    _loadData();
  }

  /// Immediately applies cached data synchronously on frame 0 to eliminate flicker
  void _initFromCache() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      final cached = HomeDataCache.getCached(user.id);
      if (cached != null) {
        _applyCachedData(cached);
      } else {
        HomeDataCache.loadPersistent(user.id).then((saved) {
          if (saved != null && mounted && _loading) {
            setState(() {
              _applyCachedData(saved);
            });
          }
        });
      }
    }
  }

  void _applyCachedData(HomeCachedData cached) {
    if (cached.name != null && cached.name!.isNotEmpty) {
      _greetingName = cached.name!.split(' ').first;
    }
    // Guard against stale cached 0/negative targets (older buggy saves wrote 0
    // for the calorie goal). Default to 2000 so the card never shows a dead 0.
    _dailyGoalKcal = cached.targetCalories > 0 ? cached.targetCalories : 2000;
    _consumedKcal = cached.consumedCalories;
    _burnedKcal = cached.burnedCalories;
    _proteinTarget = cached.targetProtein > 0 ? cached.targetProtein : 150;
    _proteinConsumed = cached.consumedProtein;
    _carbsTarget = cached.targetCarbs > 0 ? cached.targetCarbs : 200;
    _carbsConsumed = cached.consumedCarbs;
    _fatTarget = cached.targetFat > 0 ? cached.targetFat : 65;
    _fatConsumed = cached.consumedFat;
    _waterTotalMl = cached.consumedWaterMl;
    _waterTargetMl = cached.targetWaterMl > 0 ? cached.targetWaterMl : 2000;
    _loading = false;
  }

  // Fallback calculation methods for when goals are not available in DB
  double _calculateFallbackProtein(UserProfileEntity? profile) {
    final weight = profile?.currentWeightKg ?? profile?.weightKg;
    if (weight == null) {
      return 150;
    }
    return FitnessCalculator.calculateProtein(weightKg: weight);
  }

  double _calculateFallbackCarbs(
      UserProfileEntity? profile, int calories, double protein) {
    if (profile == null) {
      return 200;
    }
    return FitnessCalculator.calculateCarbs(
      targetCalories: calories,
      targetProtein: protein,
      targetFat: _calculateFallbackFat(calories),
    );
  }

  double _calculateFallbackFat(int calories) =>
      FitnessCalculator.calculateFat(targetCalories: calories);

  /// Fetches DB dashboard (goals + profile + meals + water) in a single parallel query.
  Future<void> _loadData() async {
    final generation = ++_loadGeneration;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        if (mounted && generation == _loadGeneration) {
          setState(() => _loading = false);
        }
        return;
      }

      // Parallel fetch via single use case
      final dash =
          await sl<FetchHomeDashboardUseCase>().call(user.id, DateTime.now());

      final goals = dash['goals'] as GoalEntity?;
      final profile = dash['profile'] as UserProfileEntity?;
      final meals = dash['meals'] as List? ?? const <MealEntity>[];

      final hasValidGoals = goals != null && goals.targetCalories > 0;

      if (!hasValidGoals) {
        debugPrint(
            'HomeScreen: ⚠️ USING FALLBACK — goals is ${goals == null ? "null" : "invalid (calories=${goals.targetCalories})"}. Profile goalType: ${profile?.goalType}');
      } else {
        debugPrint(
            'HomeScreen: ✅ Using DB goals — calories=${goals.targetCalories}, protein=${goals.targetProtein}, carbs=${goals.targetCarbs}, fat=${goals.targetFat}, water=${goals.dailyWaterMl}');
      }

      // These do not depend on each other. Running them concurrently keeps a
      // refresh quick, while cached values remain visible in the meantime.
      final resolved = await Future.wait<Object>([
        CalorieGoalResolver.resolve(user.id),
        WaterGoalResolver.resolve(user.id),
        StreakService.compute(user.id),
        CaloriesCalculator.fetchTodayBurned(),
        CaloriesCalculator.fetchTodaySessions(),
      ]);
      if (generation != _loadGeneration) {
        return;
      }
      final dailyKcal = resolved[0] as int;
      final proteinTarget = (hasValidGoals && goals.targetProtein > 0)
          ? goals.targetProtein
          : _calculateFallbackProtein(profile);
      final carbsTarget = (hasValidGoals && goals.targetCarbs > 0)
          ? goals.targetCarbs
          : _calculateFallbackCarbs(profile, dailyKcal, proteinTarget);
      final fatTarget = (hasValidGoals && goals.targetFat > 0)
          ? goals.targetFat
          : _calculateFallbackFat(dailyKcal);
      // Use the SAME shared resolver as the water tracker so both screens always
      // show an identical target (DB goal → weight-based fallback).
      final waterTarget = resolved[1] as int;
      final streakInfo = resolved[2] as StreakInfo;
      final burnedToday = (resolved[3] as double).round();
      final workoutSessions = resolved[4] as List<Map<String, dynamic>>;

      debugPrint(
          'HomeScreen DB targets: dailyKcal=$dailyKcal (from DB: ${goals?.targetCalories}), protein=$proteinTarget, carbs=$carbsTarget, fat=$fatTarget, water=$waterTarget, burnedToday=$burnedToday');

      // Macro totals from today's logged meals
      var protein = 0.0, carbs = 0.0, fat = 0.0;
      for (final meal in meals.whereType<MealEntity>()) {
        for (final item in meal.items) {
          protein += item.protein;
          carbs += item.carbs;
          fat += item.fat;
        }
      }

      final consumedCalories = (dash['total_calories'] as num?)?.toInt() ?? 0;
      final consumedWater = (dash['total_water_ml'] as num?)?.toInt() ?? 0;
      final resolvedName = (profile?.name?.isNotEmpty ?? false)
          ? profile!.name!
          : (user.userMetadata?['name'] as String? ?? '');

      _burnedKcal = burnedToday;

      // Persist to cache so next launch or tab switch is 0ms instant
      unawaited(HomeDataCache.save(
        user.id,
        HomeCachedData(
          name: resolvedName,
          targetCalories: dailyKcal,
          consumedCalories: consumedCalories,
          burnedCalories: burnedToday,
          targetProtein: proteinTarget,
          consumedProtein: protein,
          targetCarbs: carbsTarget,
          consumedCarbs: carbs,
          targetFat: fatTarget,
          consumedFat: fat,
          targetWaterMl: waterTarget,
          consumedWaterMl: consumedWater,
        ),
      ));

      if (mounted && generation == _loadGeneration) {
        setState(() {
          _greetingName =
              resolvedName.isNotEmpty ? resolvedName.split(' ').first : 'there';
          _avatarUrl = profile?.avatarUrl;
          _dailyGoalKcal = dailyKcal;
          _consumedKcal = consumedCalories;
          _burnedKcal = burnedToday;
          _workoutSessions = workoutSessions;
          _proteinTarget = proteinTarget;
          _carbsTarget = carbsTarget;
          _fatTarget = fatTarget;
          _proteinConsumed = protein;
          _carbsConsumed = carbs;
          _fatConsumed = fat;
          _waterTotalMl = consumedWater;
          _waterTargetMl = waterTarget;
          _streak = streakInfo.current;
          _streakTodayActive = streakInfo.todayActive;
          _meals = meals.whereType<MealEntity>().toList()
            ..sort((a, b) =>
                (b.createdAt ?? b.date).compareTo(a.createdAt ?? a.date));
          _loading = false;
        });
      }
    } on Object catch (e, stack) {
      if (generation == _loadGeneration) {
        debugPrint('HomeScreen _loadData error: $e\n$stack');
      }
    }
    if (mounted && generation == _loadGeneration && _loading) {
      setState(() => _loading = false);
    }
  }

  /// Time-based greeting prefix, e.g. "Good morning".
  String _greetingPrefix() {
    final h = DateTime.now().hour;
    if (h < 12) {
      return 'Good morning';
    }
    if (h < 17) {
      return 'Good afternoon';
    }
    return 'Good evening';
  }

  /// Icon used on the meal card (falls back to a generic icon).
  IconData _mealIcon(String mealType) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return Icons.free_breakfast_rounded;
      case 'lunch':
        return Icons.lunch_dining_rounded;
      case 'dinner':
        return Icons.dinner_dining_rounded;
      default:
        return Icons.restaurant_rounded;
    }
  }

  /// Best-effort meal name: first food item, else the meal type.
  String _mealName(MealEntity meal) {
    if (meal.items.isNotEmpty && meal.items.first.foodName.isNotEmpty) {
      return meal.items.first.foodName;
    }
    return meal.mealType.isEmpty ? 'Meal' : meal.mealType;
  }

  /// Formats a meal's timestamp as "h:mm AM/PM".
  String _formatMealTime(MealEntity meal) {
    final time = meal.createdAt ?? meal.date;
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour < 12 ? 'AM' : 'PM';
    return '$hour12:$minute $period';
  }

  void _onMealTap(MealEntity meal) {
    HapticFeedback.selectionClick();
    if (meal.items.length > 1) {
      _showMultiItemPicker(meal);
    } else {
      final it = meal.items.isNotEmpty ? meal.items.first : null;
      var p = 0.0, c = 0.0, f = 0.0, fib = 0.0;
      for (final item in meal.items) {
        p += item.protein;
        c += item.carbs;
        f += item.fat;
        fib += item.fiber;
      }
      final mealLog = MealLog(
        mealId: meal.id,
        itemId: it?.id ?? '',
        foodName: _mealName(meal),
        calories: meal.totalCalories,
        protein: p,
        carbs: c,
        fat: f,
        fiber: fib,
        servingSize: it?.servingSize ?? 100.0,
        servingUnit: it?.servingUnit ?? 'g',
        mealType: meal.mealType,
        date: meal.createdAt ?? meal.date,
      );
      FoodNutritionDetailSheet.show(
        context,
        meal: mealLog,
        dailyCalorieGoal: _dailyGoalKcal,
        onRemove: () async {
          final user = Supabase.instance.client.auth.currentUser;
          if (user != null && it != null && it.id.isNotEmpty) {
            await sl<MealRepository>().deleteMealItem(it.id, meal.id);
            HomeDataRefreshNotifier.instance.refresh();
            unawaited(_loadData());
          }
        },
      );
    }
  }

  void _showMultiItemPicker(MealEntity meal) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.cf;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CFSheetHandle(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CFLabel(
                    '${meal.mealType} FOOD ITEMS',
                    color: c.accentText,
                    size: 11,
                  ),
                  Text(
                    '${meal.totalCalories} kcal',
                    style: CFType.number(20, color: c.text),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (var idx = 0; idx < meal.items.length; idx++) ...[
                if (idx > 0) Divider(height: 1, color: c.borderSubtle),
                Builder(
                  builder: (_) {
                    final it = meal.items[idx];
                    return CFPressable(
                      onTap: () {
                        Navigator.pop(ctx);
                        final mealLog = MealLog(
                          mealId: meal.id,
                          itemId: it.id,
                          foodName: it.foodName,
                          calories: it.calories,
                          protein: it.protein,
                          carbs: it.carbs,
                          fat: it.fat,
                          fiber: it.fiber,
                          servingSize: it.servingSize,
                          servingUnit: it.servingUnit,
                          mealType: meal.mealType,
                          date: it.createdAt ?? meal.date,
                        );
                        FoodNutritionDetailSheet.show(
                          context,
                          meal: mealLog,
                          dailyCalorieGoal: _dailyGoalKcal,
                          onRemove: () async {
                            final user =
                                Supabase.instance.client.auth.currentUser;
                            if (user != null && it.id.isNotEmpty) {
                              await sl<MealRepository>()
                                  .deleteMealItem(it.id, meal.id);
                              HomeDataRefreshNotifier.instance.refresh();
                              unawaited(_loadData());
                            }
                          },
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: c.tile(radius: 12),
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
                                    it.foodName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CFType.title(14.5, color: c.text),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'P ${it.protein.round()}g · C ${it.carbs.round()}g · F ${it.fat.round()}g',
                                    style: CFType.body(11.5, color: c.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${it.calories} kcal',
                              style: CFType.title(
                                13,
                                color: c.accentText,
                                weight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: c.textFaint,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    HomeDataRefreshNotifier.instance.removeListener(_onExternalRefresh);
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return SafeArea(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            _TopBar(
              avatarUrl: _avatarUrl,
              streak: _streak,
              streakTodayActive: _streakTodayActive,
              onAvatarTap: widget.onNavigateToProfile,
            ),
            const SizedBox(height: 22),

            // ── Athletic Greeting Eyebrow + Big Condensed Name ──
            _FadeSlideIn(
              animation: _entryController,
              start: 0,
              end: 0.35,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CFLabel(_greetingPrefix(), color: c.accentText),
                  const SizedBox(height: 4),
                  Text(
                    _greetingName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.display(38, color: c.text),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _loading
                        ? 'Fetching your daily targets…'
                        : 'Let’s hit today’s goals together.',
                    style: CFType.body(13, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Core Metrics Dashboard ──
            if (_loading)
              const _DashboardLoading()
            else ...[
              _FadeSlideIn(
                animation: _entryController,
                start: 0.08,
                end: 0.50,
                child: _CalorieCard(
                  dailyGoal: _dailyGoalKcal,
                  consumed: _consumedKcal,
                  burned: _burnedKcal,
                ),
              ),
              const SizedBox(height: CF.gap),
              _FadeSlideIn(
                animation: _entryController,
                start: 0.16,
                end: 0.58,
                child: _MacroRow(
                  proteinCurrent: _proteinConsumed,
                  proteinTotal: _proteinTarget,
                  carbsCurrent: _carbsConsumed,
                  carbsTotal: _carbsTarget,
                  fatCurrent: _fatConsumed,
                  fatTotal: _fatTarget,
                ),
              ),
              const SizedBox(height: CF.gap),
              _FadeSlideIn(
                animation: _entryController,
                start: 0.24,
                end: 0.66,
                child: BurnedCaloriesCard(
                  burnedCalories: _burnedKcal,
                  sessions: _workoutSessions,
                ),
              ),
              const SizedBox(height: CF.gap),
              _FadeSlideIn(
                animation: _entryController,
                start: 0.32,
                end: 0.74,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _WaterCard(
                          totalMl: _waterTotalMl,
                          targetMl: _waterTargetMl,
                          onReload: _loadData,
                        ),
                      ),
                      const SizedBox(width: CF.gap),
                      Expanded(
                        child: _AICoachCard(
                          onTap: () {
                            if (widget.onNavigateToCoach != null) {
                              widget.onNavigateToCoach!();
                            } else {
                              context.push(AppRoutes.aiCoach);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: CF.gap),
            ],

            // ── Track a Meal Quick Action ──
            _FadeSlideIn(
              animation: _entryController,
              start: 0.40,
              end: 0.80,
              child: const _MealCard(),
            ),
            const SizedBox(height: 24),

            // ── Training & Tools (BMI + AI Posture Coach) ──
            const CFSectionHeader('TRAINING & TOOLS'),
            _FadeSlideIn(
              animation: _entryController,
              start: 0.48,
              end: 0.86,
              child: Column(
                children: [
                  CFCard(
                    padding: const EdgeInsets.all(16),
                    onTap: () => context.push(AppRoutes.bmi),
                    child: Row(
                      children: [
                        const CFIconBadge(
                          icon: Icons.monitor_weight_rounded,
                          color: CF.weight,
                          size: 44,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BMI Calculator',
                                style: CFType.title(15, color: c.text),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Check your body mass index and healthy range in one tap.',
                                style: CFType.body(12.5, color: c.textMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: c.tile(radius: 10),
                          child: Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CF.gap),
                  CFCard(
                    padding: const EdgeInsets.all(16),
                    borderColor:
                        CF.volt.withValues(alpha: c.isDark ? 0.35 : 0.7),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const PostureCoachScreen(),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        const CFIconBadge(
                          icon: Icons.accessibility_new_rounded,
                          color: CF.volt,
                          size: 44,
                          solid: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'AI Posture Coach',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: CFType.title(15, color: c.text),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const CFTag('NEW'),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Live exercise form check, rep counting & injury alerts.',
                                style: CFType.body(12.5, color: c.textMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: c.tile(radius: 10),
                          child: Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: c.accentText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),

            // ── Today's Meals ──
            CFSectionHeader(
              'RECENT MEALS',
              action: 'See History',
              onAction: () => context.push(AppRoutes.mealTracking),
            ),
            if (_meals.isEmpty)
              CFCard(
                padding: EdgeInsets.zero,
                child: CFEmptyState(
                  icon: Icons.restaurant_rounded,
                  title: 'No meals logged yet',
                  message: 'Tap See History to log a meal.',
                  action: 'Log Meal',
                  onAction: () => context.push(AppRoutes.mealTracking),
                ),
              )
            else
              for (var i = 0; i < _meals.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final meal = _meals[i];
                    var p = 0.0, cb = 0.0, f = 0.0;
                    for (final item in meal.items) {
                      p += item.protein;
                      cb += item.carbs;
                      f += item.fat;
                    }
                    return _MealItem(
                      mealType: meal.mealType,
                      time: _formatMealTime(meal),
                      name: _mealName(meal),
                      kcal: '${meal.totalCalories} kcal',
                      icon: _mealIcon(meal.mealType),
                      protein: p,
                      carbs: cb,
                      fat: f,
                      itemCount: meal.items.length,
                      onTap: () => _onMealTap(meal),
                    );
                  },
                ),
              ],
            const SizedBox(height: 140),
          ],
        ),
      ),
    );
  }
}

class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({
    required this.animation,
    required this.start,
    required this.end,
    required this.child,
  });

  final Animation<double> animation;
  final double start;
  final double end;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final t = CurvedAnimation(
            parent: animation,
            curve: Interval(start, end, curve: Curves.easeOutCubic),
          ).value.clamp(0.0, 1.0);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - t)),
              child: child,
            ),
          );
        },
        child: child,
      );
}

// ─────────────────────────────────────────────
//  Top Bar
// ─────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar({
    this.avatarUrl,
    this.onAvatarTap,
    this.streak = 0,
    this.streakTodayActive = false,
  });

  final String? avatarUrl;
  final VoidCallback? onAvatarTap;
  final int streak;
  final bool streakTodayActive;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const CFLogo(size: 34),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Streak Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: streakTodayActive
                        ? CF.streak.withValues(alpha: 0.16)
                        : c.surface,
                    borderRadius: BorderRadius.circular(CF.rPill),
                    border: Border.all(
                      color: streakTodayActive
                          ? CF.streak.withValues(alpha: 0.5)
                          : c.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 15,
                        color: CF.streak,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak ${streak == 1 ? 'DAY' : 'DAYS'}',
                        style: CFType.label(
                          color: CF.streak,
                          size: 10,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // Quick Theme Switcher
                CFIconButton(
                  icon: c.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: 38,
                  onTap: AppThemeController.instance.toggleTheme,
                ),
                const SizedBox(width: 6),
                // Notifications Bell
                CFIconButton(
                  icon: Icons.notifications_rounded,
                  size: 38,
                  badge: true,
                  onTap: () => context.push(AppRoutes.notifications),
                ),
                const SizedBox(width: 6),
                // Activity Calendar
                CFIconButton(
                  icon: Icons.calendar_month_rounded,
                  size: 38,
                  onTap: () => context.push(AppRoutes.activityCalendar),
                ),
                const SizedBox(width: 6),
                // Profile Avatar
                CFPressable(
                  onTap: onAvatarTap ?? () {},
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.surfaceAlt,
                      border: Border.all(
                        color: CF.volt,
                        width: 1.8,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: avatarUrl != null && avatarUrl!.isNotEmpty
                        ? Image.network(
                            avatarUrl!,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => Center(
                              child: Icon(
                                Icons.person_rounded,
                                size: 19,
                                color: c.text,
                              ),
                            ),
                          )
                        : Center(
                            child: Icon(
                              Icons.person_rounded,
                              size: 19,
                              color: c.text,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Dashboard Loading Placeholder
// ─────────────────────────────────────────────
class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) => const CFCard(
        padding: EdgeInsets.all(32),
        child: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              color: CF.volt,
              strokeWidth: 2.6,
            ),
          ),
        ),
      );
}

// ─────────────────────────────────────────────
//  Hero Calorie Card (CFRing + Scoreboard Stats)
// ─────────────────────────────────────────────
class _CalorieCard extends StatelessWidget {
  const _CalorieCard({
    required this.dailyGoal,
    required this.consumed,
    required this.burned,
  });

  final int dailyGoal;
  final int consumed;
  final int burned;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final isOverBudget = dailyGoal > 0 && consumed > dailyGoal;
    final overAmount = consumed - dailyGoal;
    final remaining = (dailyGoal - consumed).clamp(0, dailyGoal);
    final progress =
        dailyGoal <= 0 ? 0.0 : (consumed / dailyGoal).clamp(0.0, 1.0);
    final percentLeft = dailyGoal <= 0
        ? 0
        : ((remaining / dailyGoal) * 100).clamp(0, 100).round();
    final percentOver =
        dailyGoal <= 0 ? 0 : ((overAmount / dailyGoal) * 100).round();
    final ringColor = isOverBudget ? CF.error : CF.volt;

    return CFCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CFLabel('DAILY CALORIES'),
              CFTag(
                isOverBudget ? '+$percentOver% OVER' : '$percentLeft% LEFT',
                color: isOverBudget ? CF.error : CF.volt,
                textColor: isOverBudget ? Colors.white : CF.onVolt,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Ring + Scoreboard Breakdown
          Row(
            children: [
              CFRing(
                value: progress,
                size: 132,
                stroke: 12,
                color: ringColor,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          isOverBudget ? '+$overAmount' : '$remaining',
                          style: CFType.number(
                            38,
                            color: isOverBudget ? CF.error : c.text,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    CFLabel(
                      isOverBudget ? 'KCAL OVER' : 'REMAINING',
                      size: 9.5,
                      color: isOverBudget ? CF.error : c.textMuted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HeroStatRow(
                      dotColor: CF.volt,
                      label: 'EATEN',
                      value: '$consumed',
                      unit: 'kcal',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: c.borderSubtle),
                    ),
                    _HeroStatRow(
                      dotColor: CF.burn,
                      label: 'BURNED',
                      value: '$burned',
                      unit: 'kcal',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: c.borderSubtle),
                    ),
                    _HeroStatRow(
                      dotColor: c.textFaint,
                      label: 'GOAL',
                      value: '$dailyGoal',
                      unit: 'kcal',
                      muted: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          CFBar(value: progress, height: 6, color: ringColor),
        ],
      ),
    );
  }
}

class _HeroStatRow extends StatelessWidget {
  const _HeroStatRow({
    required this.dotColor,
    required this.label,
    required this.value,
    required this.unit,
    this.muted = false,
  });

  final Color dotColor;
  final String label;
  final String value;
  final String unit;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: CFLabel(label, size: 10, color: c.textMuted),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: CFType.number(
                muted ? 22 : 25,
                color: muted ? c.textMuted : c.text,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              unit,
              style: CFType.body(11, color: c.textFaint),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  Macro Row
// ─────────────────────────────────────────────
class _MacroRow extends StatelessWidget {
  const _MacroRow({
    required this.proteinCurrent,
    required this.proteinTotal,
    required this.carbsCurrent,
    required this.carbsTotal,
    required this.fatCurrent,
    required this.fatTotal,
  });

  final double proteinCurrent;
  final double proteinTotal;
  final double carbsCurrent;
  final double carbsTotal;
  final double fatCurrent;
  final double fatTotal;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: _MacroCard(
              color: CF.protein,
              label: 'PROTEIN',
              current: '${proteinCurrent.round()}g',
              total: '/ ${proteinTotal.round()}g',
              progress: proteinTotal <= 0
                  ? 0.0
                  : (proteinCurrent / proteinTotal).clamp(0.0, 1.0),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MacroCard(
              color: CF.carbs,
              label: 'CARBS',
              current: '${carbsCurrent.round()}g',
              total: '/ ${carbsTotal.round()}g',
              progress: carbsTotal <= 0
                  ? 0.0
                  : (carbsCurrent / carbsTotal).clamp(0.0, 1.0),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MacroCard(
              color: CF.fat,
              label: 'FATS',
              current: '${fatCurrent.round()}g',
              total: '/ ${fatTotal.round()}g',
              progress: fatTotal <= 0
                  ? 0.0
                  : (fatCurrent / fatTotal).clamp(0.0, 1.0),
            ),
          ),
        ],
      );
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({
    required this.color,
    required this.label,
    required this.current,
    required this.total,
    required this.progress,
  });

  final Color color;
  final String label;
  final String current;
  final String total;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(14),
      radius: CF.rTile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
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
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(current, style: CFType.number(26, color: c.text)),
                const SizedBox(width: 3),
                Text(
                  total,
                  style: CFType.body(11, color: c.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          CFBar(value: progress, color: color, height: 6),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Meal Add Card
// ─────────────────────────────────────────────
class _MealCard extends StatelessWidget {
  const _MealCard();

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.mealTracking),
      child: Row(
        children: [
          const CFIconBadge(
            icon: Icons.restaurant_rounded,
            color: CF.volt,
            size: 44,
            solid: true,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Track a Meal',
                  style: CFType.title(15, color: c.text),
                ),
                const SizedBox(height: 3),
                Text(
                  'Add your breakfast, lunch or dinner in seconds.',
                  style: CFType.body(12.5, color: c.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: CF.volt,
              borderRadius: BorderRadius.circular(CF.rPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.add_rounded, color: CF.onVolt, size: 15),
                const SizedBox(width: 2),
                Text(
                  'ADD',
                  style: CFType.label(
                    color: CF.onVolt,
                    size: 11,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Water Card
// ─────────────────────────────────────────────
class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.totalMl,
    required this.targetMl,
    required this.onReload,
  });

  final int totalMl;
  final int targetMl;
  final VoidCallback onReload;

  Future<void> _openWaterTracker(BuildContext context) async {
    await context.push(AppRoutes.waterTracker);
    onReload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final progress = targetMl <= 0 ? 0.0 : (totalMl / targetMl).clamp(0.0, 1.0);
    final percent = (progress * 100).toInt();

    return CFCard(
      padding: const EdgeInsets.all(16),
      onTap: () => _openWaterTracker(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const CFIconBadge(
                    icon: Icons.water_drop_rounded,
                    color: CF.water,
                    size: 36,
                  ),
                  Text(
                    '$percent%',
                    style: CFType.number(22, color: CF.water),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const CFLabel('WATER', size: 10),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      (totalMl / 1000.0).toStringAsFixed(1),
                      style: CFType.number(28, color: c.text),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '/ ${(targetMl / 1000.0).toStringAsFixed(1)}L',
                      style: CFType.body(12, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              CFBar(value: progress, color: CF.water, height: 6),
            ],
          ),
          const SizedBox(height: 12),
          CFPressable(
            onTap: () => _openWaterTracker(context),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: CF.water.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: Text(
                  '+250ML',
                  style: CFType.label(
                    color: CF.water,
                    size: 11,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  AI Coach Card
// ─────────────────────────────────────────────
class _AICoachCard extends StatefulWidget {
  const _AICoachCard({this.onTap});

  final VoidCallback? onTap;

  @override
  State<_AICoachCard> createState() => _AICoachCardState();
}

class _AICoachCardState extends State<_AICoachCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    if (widget.onTap != null) {
      widget.onTap!();
    } else {
      context.push(AppRoutes.aiCoach);
    }
  }

  String _getCoachPrompt() {
    final hour = DateTime.now().hour;
    if (hour < 11) {
      return '"Ready to plan your breakfast?"';
    }
    if (hour < 15) {
      return '"Need healthy lunch ideas?"';
    }
    if (hour < 18) {
      return '"Time for an afternoon snack?"';
    }
    if (hour < 22) {
      return '"Ready to plan your dinner?"';
    }
    return '"Review today\'s nutrition?"';
  }

  void _showInfoSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final c = ctx.cf;
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CFSheetHandle(),
              const SizedBox(height: 6),
              Row(
                children: [
                  const CFIconBadge(
                    icon: Icons.bolt_rounded,
                    color: CF.volt,
                    size: 46,
                    solid: true,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI NUTRITION COACH',
                          style: CFType.display(22, color: c.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Powered by Google Gemini Flash',
                          style: CFType.body(12, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Calfit AI Coach continuously synchronizes with your logged meals, calories, macro goals, and hydration to offer personalized coaching, deficit adjustments, and instant recipe suggestions 24/7.',
                style: CFType.body(13.5, color: c.textMuted, height: 1.5),
              ),
              const SizedBox(height: 22),
              CFButton(
                label: 'Chat with AI Coach',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _handleTap();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(16),
      onTap: _handleTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const CFIconBadge(
                    icon: Icons.bolt_rounded,
                    color: CF.volt,
                    size: 36,
                    solid: true,
                  ),
                  GestureDetector(
                    onTap: () => _showInfoSheet(context),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: c.surfaceAlt,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border),
                      ),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, __) => Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          CF.success,
                          CF.volt,
                          _pulseController.value,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  CFLabel('AI COACH', size: 10, color: c.accentText),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _getCoachPrompt(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CFType.title(
                  13.5,
                  color: c.text,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
            decoration: c.tile(radius: 11),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'ASK NOW',
                  style: CFType.label(
                    color: c.accentText,
                    size: 11,
                    weight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: c.accentText,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Meal Item
// ─────────────────────────────────────────────
class _MealItem extends StatelessWidget {
  const _MealItem({
    required this.mealType,
    required this.time,
    required this.name,
    required this.kcal,
    required this.icon,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
    this.itemCount = 1,
    this.onTap,
  });

  final String mealType;
  final String time;
  final String name;
  final String kcal;
  final IconData icon;
  final double protein;
  final double carbs;
  final double fat;
  final int itemCount;
  final VoidCallback? onTap;

  Color _mealTypeColor(CFPalette c) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return CF.carbs;
      case 'lunch':
        return CF.success;
      case 'snack':
        return CF.burn;
      case 'dinner':
        return CF.fat;
      default:
        return c.accentText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final tagColor = _mealTypeColor(c);

    return CFCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      radius: CF.rTile,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: c.tile(radius: 13),
            child: Icon(icon, size: 22, color: c.text),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: tagColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        mealType.toUpperCase(),
                        style: CFType.label(
                          color: tagColor,
                          size: 9,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: c.textMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          time,
                          style: CFType.body(11, color: c.textMuted),
                        ),
                      ],
                    ),
                    if (itemCount > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: c.tile(radius: 6),
                        child: Text(
                          '$itemCount items',
                          style: CFType.body(
                            10,
                            color: c.textMuted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.title(14.5, color: c.text),
                ),
                const SizedBox(height: 4),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 5,
                  runSpacing: 3,
                  children: [
                    Text(
                      kcal,
                      style: CFType.number(17, color: c.accentText),
                    ),
                    if (protein > 0 || carbs > 0 || fat > 0) ...[
                      _macroPill('P', '${protein.round()}g', CF.protein),
                      _macroPill('C', '${carbs.round()}g', CF.carbs),
                      _macroPill('F', '${fat.round()}g', CF.fat),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: c.textFaint, size: 20),
        ],
      ),
    );
  }

  Widget _macroPill(String label, String value, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          '$label $value',
          style: CFType.title(9.5, color: color, weight: FontWeight.w700),
        ),
      );
}

// ─────────────────────────────────────────────
//  Bottom Navigation Bar (Floating Dark Pill + Raised Volt Scan Button)
// ─────────────────────────────────────────────
class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.onToggleVisibility,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Collapse / Hide Toggle Pill
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                onToggleVisibility();
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: c.nav,
                  borderRadius: BorderRadius.circular(CF.rPill),
                  border: Border.all(color: CF.dark.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: CF.volt,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      'HIDE',
                      style: CFType.label(
                        color: CF.dark.textMuted,
                        size: 9.5,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Floating Dark Pill + Raised Circular Volt Scan Button
            SizedBox(
              height: 76,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  // Dark Pill Bar
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: c.nav,
                      borderRadius: BorderRadius.circular(CF.rPill),
                      border: Border.all(color: CF.dark.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildNavItem(
                            index: 0,
                            activeIcon: Icons.home_rounded,
                            inactiveIcon: Icons.home_outlined,
                            label: 'Home',
                          ),
                        ),
                        Expanded(
                          child: _buildNavItem(
                            index: 1,
                            activeIcon: Icons.insights_rounded,
                            inactiveIcon: Icons.insights_outlined,
                            label: 'Stats',
                          ),
                        ),
                        const SizedBox(width: 68),
                        Expanded(
                          child: _buildNavItem(
                            index: 3,
                            activeIcon: Icons.auto_awesome_rounded,
                            inactiveIcon: Icons.auto_awesome_outlined,
                            label: 'Coach',
                          ),
                        ),
                        Expanded(
                          child: _buildNavItem(
                            index: 4,
                            activeIcon: Icons.person_rounded,
                            inactiveIcon: Icons.person_outline_rounded,
                            label: 'Profile',
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Raised Circular Volt Center Scan Button
                  Positioned(
                    top: 0,
                    child: _buildCenterHeroScanButton(
                      active: currentIndex == 2,
                      bgRingColor: c.bg,
                      onTap: () => onTap(2),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterHeroScanButton({
    required bool active,
    required Color bgRingColor,
    required VoidCallback onTap,
  }) =>
      CFPressable(
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        haptic: false,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: active ? CF.voltSoft : CF.volt,
            shape: BoxShape.circle,
            border: Border.all(
              color: bgRingColor,
              width: 3.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.qr_code_scanner_rounded,
            color: CF.onVolt,
            size: 25,
          ),
        ),
      );

  Widget _buildNavItem({
    required int index,
    required IconData activeIcon,
    required IconData inactiveIcon,
    required String label,
  }) {
    final active = currentIndex == index;
    const activeColor = CF.volt;
    final inactiveColor = CF.dark.textFaint;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap(index);
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? activeIcon : inactiveIcon,
            size: 22,
            color: active ? activeColor : inactiveColor,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CFType.title(
              10,
              color: active ? activeColor : inactiveColor,
              weight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: active ? 4 : 0,
            height: active ? 4 : 0,
            decoration: const BoxDecoration(
              color: activeColor,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
