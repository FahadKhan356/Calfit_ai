import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/entities/calendar_tracking.dart';
import '../../../../core/domain/entities/meal_entity.dart';
import '../../../../core/domain/entities/water_entry_entity.dart';
import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../core/domain/repositories/water_repository.dart';
import '../../../../core/domain/usecases/all_usecases.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/services/streak_service.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../models/food_result.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../../shared/widgets/network_error_widget.dart';
import '../../../meal_tracking/presentation/pages/food_nutrition_detail_sheet.dart';
import '../../../meal_tracking/presentation/pages/meal_tracking_screen.dart'
    show MealLog;

class ActivityCalendarScreen extends StatefulWidget {
  const ActivityCalendarScreen({super.key});

  @override
  State<ActivityCalendarScreen> createState() => _ActivityCalendarScreenState();
}

class _ActivityCalendarScreenState extends State<ActivityCalendarScreen> {
  // Static in-memory cache for 0ms instantaneous month switching
  static final Map<String, CalendarTracking> _monthCache = {};
  static final Map<String, _DayHistory> _dayHistoryCache = {};
  static int _cachedStreak = 0;

  late DateTime _month; // First day of the currently shown month
  CalendarTracking? _tracking;
  bool _loading = true;
  String? _error;
  DateTime? _selectedDay;
  _DayHistory? _selectedDayHistory;
  bool _loadingDayHistory = false;
  final DateTime _today = DateTime.now();
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
    _streak = _cachedStreak;

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      final cacheKey = '$userId-${_month.year}-${_month.month}';
      if (_monthCache.containsKey(cacheKey)) {
        _tracking = _monthCache[cacheKey];
        _loading = false;
      }
    }

    _loadDayHistory(_selectedDay!);

    // Reload the visible month whenever a meal/water is logged elsewhere so the
    // calendar always reflects the latest daily totals.
    HomeDataRefreshNotifier.instance.addListener(_onRefresh);
    _load();
  }

  @override
  void dispose() {
    HomeDataRefreshNotifier.instance.removeListener(_onRefresh);
    super.dispose();
  }

  void _onRefresh() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null && _selectedDay != null) {
      final key =
          '${user.id}-${_selectedDay!.year}-${_selectedDay!.month}-${_selectedDay!.day}';
      _dayHistoryCache.remove(key);
      _loadDayHistory(_selectedDay!);
    }
    _load();
  }

  Future<void> _loadDayHistory(DateTime date) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }

    final dateOnly = DateTime(date.year, date.month, date.day);
    final cacheKey =
        '${user.id}-${dateOnly.year}-${dateOnly.month}-${dateOnly.day}';

    if (_dayHistoryCache.containsKey(cacheKey)) {
      setState(() {
        _selectedDayHistory = _dayHistoryCache[cacheKey];
        _loadingDayHistory = false;
      });
      return;
    }

    setState(() {
      _selectedDayHistory = null;
      _loadingDayHistory = true;
    });

    try {
      final mealsFuture = sl<MealRepository>().getMealsByDate(user.id, dateOnly);
      final waterFuture =
          sl<WaterRepository>().getWaterEntries(user.id, dateOnly);

      final results = await Future.wait([mealsFuture, waterFuture]);
      final mealEntities = results[0] as List<MealEntity>;
      final waterEntries = results[1] as List<WaterEntryEntity>;

      final meals = <MealLog>[];
      var cal = 0;
      var protein = 0.0;
      var carbs = 0.0;
      var fat = 0.0;
      var fiber = 0.0;

      for (final meal in mealEntities) {
        for (final item in meal.items) {
          cal += item.calories;
          protein += item.protein;
          carbs += item.carbs;
          fat += item.fat;
          fiber += item.fiber;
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

      var waterTotal = 0;
      for (final w in waterEntries) {
        waterTotal += w.amountMl;
      }
      final trackingWater = _tracking?.waterOn(dateOnly) ?? 0;
      if (waterTotal == 0 && trackingWater > 0) {
        waterTotal = trackingWater;
      }
      final trackingCal = _tracking?.caloriesOn(dateOnly) ?? 0;
      if (cal == 0 && trackingCal > 0) {
        cal = trackingCal;
      }

      final history = _DayHistory(
        date: dateOnly,
        meals: meals,
        waterEntries: waterEntries,
        totalCalories: cal,
        totalWaterMl: waterTotal,
        totalProtein: protein,
        totalCarbs: carbs,
        totalFat: fat,
        totalFiber: fiber,
      );

      _dayHistoryCache[cacheKey] = history;

      if (mounted && _selectedDay != null && _isSameDay(_selectedDay!, dateOnly)) {
        setState(() {
          _selectedDayHistory = history;
          _loadingDayHistory = false;
        });
      }
    } on Object catch (e) {
      debugPrint('[ActivityCalendarScreen] _loadDayHistory error: $e');
      if (mounted) {
        setState(() {
          _loadingDayHistory = false;
        });
        AppErrorFormatter.showFloatingSnackBar(
          context,
          error: e,
          onRetry: () => _loadDayHistory(date),
        );
      }
    }
  }

  Future<void> _load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      setState(() {
        _error = 'Not signed in';
        _loading = false;
      });
      return;
    }

    final cacheKey = '${user.id}-${_month.year}-${_month.month}';
    if (_monthCache.containsKey(cacheKey)) {
      setState(() {
        _tracking = _monthCache[cacheKey];
        _error = null;
      });
    } else if (_tracking == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final start = DateTime(_month.year, _month.month, 1);
    final end = DateTime(_month.year, _month.month + 1, 0);

    try {
      final data = await sl<FetchCalendarTrackingUseCase>().call(
        userId: user.id,
        start: start,
        end: end,
      );
      if (!mounted) {
        return;
      }
      _monthCache[cacheKey] = data;
      setState(() {
        _tracking = data;
        _loading = false;
      });
      // Load the real streak so the streak pill in the header shows live data.
      try {
        final info = await StreakService.compute(user.id);
        if (!mounted) {
          return;
        }
        _cachedStreak = info.current;
        setState(() {
          _streak = info.current;
        });
      } on Object catch (_) {}
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      if (_tracking == null) {
        setState(() {
          _error = AppErrorFormatter.format(e);
          _loading = false;
        });
      }
    }
  }

  void _prevMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _month = DateTime(_month.year, _month.month - 1);
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final cacheKey = '$userId-${_month.year}-${_month.month}';
        if (_monthCache.containsKey(cacheKey)) {
          _tracking = _monthCache[cacheKey];
        }
      }
    });
    _load();
  }

  void _nextMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _month = DateTime(_month.year, _month.month + 1);
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final cacheKey = '$userId-${_month.year}-${_month.month}';
        if (_monthCache.containsKey(cacheKey)) {
          _tracking = _monthCache[cacheKey];
        }
      }
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            CFScreenHeader(
              title: 'ACTIVITY',
              subtitle: 'CALENDAR',
              actions: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(CF.rPill),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: CF.streak,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$_streak',
                        style: CFType.number(17, color: c.text),
                      ),
                      const SizedBox(width: 3),
                      CFLabel('DAY STREAK', size: 9.5, color: c.textMuted),
                    ],
                  ),
                ),
              ],
            ),
            if (_loading && _tracking != null)
              LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(c.accentText),
              ),
            Expanded(
              child: _tracking != null
                  ? _buildContent(c)
                  : _loading
                      ? Center(
                          child: CircularProgressIndicator(
                            color: c.accentText,
                            strokeWidth: 2.5,
                          ),
                        )
                      : _error != null
                          ? _buildError()
                          : _buildContent(c),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() => NetworkErrorWidget(
        error: _error,
        onRetry: _load,
      );

  Widget _buildContent(CFPalette c) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 28),
        child: Column(
          children: [
            _buildMonthCard(c),
            const SizedBox(height: 12),
            _buildLegend(c),
            const SizedBox(height: 20),
            _buildSelectedDayDetail(c),
          ],
        ),
      );

  Widget _buildMonthCard(CFPalette c) {
    const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final firstDayWeekday = _month.weekday - 1; // 0 = Monday
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;

    final cells = <Widget>[];
    for (var i = 0; i < firstDayWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_month.year, _month.month, day);
      cells.add(_buildDayCell(date, c));
    }
    final remaining = (7 - (cells.length % 7)) % 7;
    for (var i = 0; i < remaining; i++) {
      cells.add(const SizedBox.shrink());
    }

    return CFCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              CFIconButton(
                icon: Icons.chevron_left_rounded,
                onTap: _prevMonth,
                size: 38,
              ),
              Expanded(
                child: Text(
                  '${_monthName(_month.month)} ${_month.year}'.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: CFType.display(22, color: c.text),
                ),
              ),
              CFIconButton(
                icon: Icons.chevron_right_rounded,
                onTap: _nextMonth,
                size: 38,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: weekDays
                .map(
                  (d) => Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: CFType.label(size: 10.5, color: c.textFaint),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: cells,
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(DateTime date, CFPalette c) {
    final tracking = _tracking;
    final isToday = _isSameDay(date, _today);
    final isSelected = _selectedDay != null && _isSameDay(date, _selectedDay!);

    final hasWaterGoal = (tracking?.targetWaterMl ?? 0) > 0;
    final hasCalGoal = (tracking?.targetCalories ?? 0) > 0;
    final waterLogged = (tracking?.waterOn(date) ?? 0) > 0;
    final caloriesLogged = (tracking?.caloriesOn(date) ?? 0) > 0;
    final waterHit = tracking?.waterHitOn(date) ?? false;
    final caloriesHit = tracking?.caloriesHitOn(date) ?? false;

    final Color bg;
    final Border? border;
    final Color numberColor;

    if (isSelected) {
      bg = CF.volt;
      border = null;
      numberColor = CF.onVolt;
    } else if (isToday) {
      bg = c.surfaceAlt;
      border = Border.all(color: c.accentText, width: 1.5);
      numberColor = c.accentText;
    } else {
      bg = c.surfaceAlt.withValues(alpha: 0.55);
      border = null;
      numberColor = c.text;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedDay = date);
        _loadDayHistory(date);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: border,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: CFType.number(
                16,
                color: numberColor,
                weight: isSelected || isToday ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _goalDot(
                  c: c,
                  hasGoal: hasWaterGoal,
                  hit: waterHit,
                  logged: waterLogged,
                  isSelected: isSelected,
                ),
                const SizedBox(width: 4),
                _goalDot(
                  c: c,
                  hasGoal: hasCalGoal,
                  hit: caloriesHit,
                  logged: caloriesLogged,
                  isSelected: isSelected,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Per-goal activity dot indicator in a calendar cell:
  /// - green (or dark ink on volt) → goal reached
  /// - amber (or muted ink on volt) → logged but below goal
  /// - faint neutral dot → nothing logged
  Widget _goalDot({
    required CFPalette c,
    required bool hasGoal,
    required bool hit,
    required bool logged,
    required bool isSelected,
  }) {
    if (isSelected) {
      if (hasGoal && hit) {
        return const _MiniDot(color: CF.onVolt, size: 5);
      }
      if (hasGoal && logged) {
        return _MiniDot(
          color: CF.onVolt.withValues(alpha: 0.45),
          size: 5,
        );
      }
      return _MiniDot(
        color: CF.onVolt.withValues(alpha: 0.18),
        size: 4,
      );
    }

    if (hasGoal && hit) {
      return const _MiniDot(color: CF.success, size: 5);
    }
    if (hasGoal && logged) {
      return const _MiniDot(color: CF.warning, size: 5);
    }
    return _MiniDot(color: c.border, size: 4);
  }

  Widget _buildLegend(CFPalette c) => CFCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        radius: CF.rTile,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _legendItem(const _MiniDot(color: CF.success, size: 7), 'Goal met', c),
            _legendItem(
                const _MiniDot(color: CF.warning, size: 7), 'Below goal', c),
            _legendItem(
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: CF.volt,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c.isDark ? Colors.transparent : CF.ink,
                    width: 1,
                  ),
                ),
              ),
              'Selected',
              c,
            ),
          ],
        ),
      );

  Widget _legendItem(Widget dot, String label, CFPalette c) => Row(
        children: [
          dot,
          const SizedBox(width: 6),
          Text(
            label,
            style: CFType.body(12, color: c.textMuted, weight: FontWeight.w600),
          ),
        ],
      );

  Widget _buildSelectedDayDetail(CFPalette c) {
    final date = _selectedDay;
    if (date == null) {
      return const SizedBox.shrink();
    }
    final tracking = _tracking;
    final history = _selectedDayHistory;

    final water = history?.totalWaterMl ?? (tracking?.waterOn(date) ?? 0);
    final calories =
        history?.totalCalories ?? (tracking?.caloriesOn(date) ?? 0);
    final waterTarget = tracking?.targetWaterMl ?? 0;
    final calTarget = tracking?.targetCalories ?? 0;

    final isToday = _isSameDay(date, _today);
    final isWaterHit = waterTarget > 0 && water >= waterTarget;
    final isCalHit = calTarget > 0 && calories >= calTarget;
    final bothHit = isWaterHit && isCalHit;

    final totalProtein = history?.totalProtein ?? 0.0;
    final totalCarbs = history?.totalCarbs ?? 0.0;
    final totalFat = history?.totalFat ?? 0.0;
    final totalFiber = history?.totalFiber ?? 0.0;
    final hasMacros = totalProtein > 0 || totalCarbs > 0 || totalFat > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ─── Day Summary Scoreboard Card ───
        CFCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CFLabel(
                          isToday
                              ? 'TODAY'
                              : DateFormat('EEEE').format(date).toUpperCase(),
                          color: c.accentText,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('d MMMM').format(date).toUpperCase(),
                          style: CFType.display(26, color: c.text),
                        ),
                      ],
                    ),
                  ),
                  if (bothHit)
                    const CFTag(
                      'GOALS MET',
                      color: CF.volt,
                      textColor: CF.onVolt,
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Goals row (Water & Calories)
              Row(
                children: [
                  Expanded(
                    child: _detailTile(
                      c: c,
                      icon: Icons.water_drop_rounded,
                      iconColor: CF.water,
                      value: '$water',
                      target: '/ ${waterTarget > 0 ? waterTarget : 2000} ml',
                      label: 'WATER',
                      done: isWaterHit,
                      barColor: isWaterHit ? CF.success : CF.water,
                      progress: waterTarget > 0
                          ? (water / waterTarget).clamp(0.0, 1.0)
                          : 0.0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _detailTile(
                      c: c,
                      icon: Icons.local_fire_department_rounded,
                      iconColor: CF.burn,
                      value: '$calories',
                      target: '/ ${calTarget > 0 ? calTarget : 2000} kcal',
                      label: 'CALORIES',
                      done: isCalHit,
                      barColor: isCalHit ? CF.success : CF.volt,
                      progress: calTarget > 0
                          ? (calories / calTarget).clamp(0.0, 1.0)
                          : 0.0,
                    ),
                  ),
                ],
              ),

              // Macro breakdown strip (if any food was recorded)
              if (hasMacros) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: c.tile(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _macroColumn(
                        'Protein',
                        '${totalProtein.toStringAsFixed(1)}g',
                        CF.protein,
                        c,
                      ),
                      _macroColumnDivider(c),
                      _macroColumn(
                        'Carbs',
                        '${totalCarbs.toStringAsFixed(1)}g',
                        CF.carbs,
                        c,
                      ),
                      _macroColumnDivider(c),
                      _macroColumn(
                        'Fat',
                        '${totalFat.toStringAsFixed(1)}g',
                        CF.fat,
                        c,
                      ),
                      _macroColumnDivider(c),
                      _macroColumn(
                        'Fiber',
                        '${totalFiber.toStringAsFixed(1)}g',
                        CF.success,
                        c,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 24),

        // ─── Meals Consumed Section ───
        _buildMealsSection(date, history, calTarget, c),

        const SizedBox(height: 24),

        // ─── Water Intake Logs Section ───
        _buildWaterSection(date, history, waterTarget, water, c),
      ],
    );
  }

  Widget _macroColumn(
    String label,
    String value,
    Color accent,
    CFPalette c,
  ) =>
      Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniDot(color: accent, size: 5),
              const SizedBox(width: 4),
              CFLabel(label, size: 9.5, color: c.textMuted),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: CFType.number(18, color: c.text)),
        ],
      );

  Widget _macroColumnDivider(CFPalette c) => Container(
        width: 1,
        height: 24,
        color: c.border,
      );

  Widget _buildMealsSection(
    DateTime date,
    _DayHistory? history,
    int calTarget,
    CFPalette c,
  ) {
    final meals = history?.meals ?? const <MealLog>[];
    final isLoading = _loadingDayHistory && history == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: CF.volt,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'MEALS CONSUMED',
                style: CFType.display(20, color: c.text),
              ),
              const SizedBox(width: 8),
              CFTag(
                '${meals.length}',
                color: c.surfaceAlt,
                textColor: c.text,
              ),
            ],
          ),
        ),
        if (isLoading)
          CFCard(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: c.accentText,
                ),
              ),
            ),
          )
        else if (meals.isNotEmpty)
          ...meals.map((meal) => _mealHistoryCard(meal, calTarget, c))
        else
          CFCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              children: [
                CFIconBadge(
                  icon: Icons.restaurant_rounded,
                  color: c.textMuted,
                  size: 42,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No meals logged on this day',
                        style: CFType.title(14, color: c.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Meals recorded on ${DateFormat('d MMMM').format(date)} will appear here.',
                        style: CFType.body(12, color: c.textMuted, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _mealHistoryCard(MealLog meal, int calTarget, CFPalette c) {
    final mealColor = _getMealColor(meal.mealType);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CFCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        radius: CF.rTile,
        onTap: () {
          FoodNutritionDetailSheet.show(
            context,
            meal: meal,
            onRemove: null,
            dailyCalorieGoal: calTarget > 0 ? calTarget : 2000,
            isReadOnly: true,
          );
        },
        child: Row(
          children: [
            CFIconBadge(
              icon: _getMealIcon(meal.mealType),
              color: mealColor,
              size: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          meal.foodName,
                          style: CFType.title(14.5, color: c.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${meal.calories}',
                        style: CFType.number(20, color: c.accentText),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'kcal',
                        style: CFType.body(
                          11,
                          color: c.textMuted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: mealColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          meal.mealType.toUpperCase(),
                          style: CFType.label(
                            size: 9,
                            color: mealColor,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${meal.servingSize.round()} ${meal.servingUnit}',
                        style: CFType.body(11.5, color: c.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _historyMacroPill(
                        'P',
                        '${meal.protein.toStringAsFixed(1)}g',
                        CF.protein,
                        c,
                      ),
                      _historyMacroPill(
                        'C',
                        '${meal.carbs.toStringAsFixed(1)}g',
                        CF.carbs,
                        c,
                      ),
                      _historyMacroPill(
                        'F',
                        '${meal.fat.toStringAsFixed(1)}g',
                        CF.fat,
                        c,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 18, color: c.textFaint),
          ],
        ),
      ),
    );
  }

  Widget _historyMacroPill(
    String label,
    String value,
    Color color,
    CFPalette c,
  ) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: CFType.label(
                size: 9.5,
                color: color,
                weight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              value,
              style: CFType.number(12.5, color: c.text),
            ),
          ],
        ),
      );

  Widget _buildWaterSection(
    DateTime date,
    _DayHistory? history,
    int waterTarget,
    int waterTotal,
    CFPalette c,
  ) {
    final entries = history?.waterEntries ?? const <WaterEntryEntity>[];
    final isLoading = _loadingDayHistory && history == null;
    final glasses = (waterTotal / 250).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: CF.water,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'WATER INTAKE',
                style: CFType.display(20, color: c.text),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: CF.water.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$waterTotal ML${glasses > 0 ? ' ($glasses)' : ''}',
                  style: CFType.label(
                    size: 10,
                    color: CF.water,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isLoading)
          const CFCard(
            padding: EdgeInsets.all(24),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: CF.water,
                ),
              ),
            ),
          )
        else if (entries.isNotEmpty)
          CFCard(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: entries.map((e) {
                final timeStr = e.createdAt != null
                    ? DateFormat('h:mm a').format(e.createdAt!.toLocal())
                    : 'Logged';
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: CF.water.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.water_drop_rounded,
                        size: 14,
                        color: CF.water,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '+${e.amountMl} ml',
                        style: CFType.number(15, color: c.text),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        timeStr,
                        style: CFType.body(11, color: c.textMuted),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          )
        else if (waterTotal > 0)
          CFCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const CFIconBadge(
                  icon: Icons.water_drop_rounded,
                  color: CF.water,
                  size: 38,
                ),
                const SizedBox(width: 12),
                Text(
                  'Total $waterTotal ml recorded for this day.',
                  style: CFType.title(13.5, color: c.text, weight: FontWeight.w600),
                ),
              ],
            ),
          )
        else
          CFCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              children: [
                const CFIconBadge(
                  icon: Icons.water_drop_outlined,
                  color: CF.water,
                  size: 42,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No water logged on this day',
                        style: CFType.title(14, color: c.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Stay hydrated! Track your water intake to keep your streak alive.',
                        style: CFType.body(12, color: c.textMuted, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  IconData _getMealIcon(String mealType) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return Icons.free_breakfast_rounded;
      case 'lunch':
        return Icons.lunch_dining_rounded;
      case 'dinner':
        return Icons.dinner_dining_rounded;
      case 'snack':
        return Icons.fastfood_rounded;
      default:
        return Icons.restaurant_rounded;
    }
  }

  Color _getMealColor(String mealType) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return CF.carbs;
      case 'lunch':
        return CF.success;
      case 'dinner':
        return CF.fat;
      case 'snack':
        return CF.protein;
      default:
        return CF.burn;
    }
  }

  Widget _detailTile({
    required CFPalette c,
    required IconData icon,
    required Color iconColor,
    required String value,
    required String target,
    required String label,
    required bool done,
    required Color barColor,
    double progress = 0.0,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: c.tile(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  done ? Icons.check_circle_rounded : icon,
                  size: 16,
                  color: done ? CF.success : iconColor,
                ),
                const SizedBox(width: 6),
                CFLabel(label, size: 10, color: c.textMuted),
                const Spacer(),
                if (done)
                  const CFTag(
                    'MET',
                    color: CF.success,
                    textColor: CF.onVolt,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: CFType.number(26, color: c.text)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    target,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.body(11, color: c.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            CFBar(value: progress, color: barColor, height: 5),
          ],
        ),
      );

  static String _monthName(int month) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month - 1];
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _MiniDot extends StatelessWidget {
  const _MiniDot({required this.color, this.size = 5});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

/// In-memory model representing the complete historical details for a selected day.
class _DayHistory {
  const _DayHistory({
    required this.date,
    required this.meals,
    required this.waterEntries,
    required this.totalCalories,
    required this.totalWaterMl,
    required this.totalProtein,
    required this.totalCarbs,
    required this.totalFat,
    required this.totalFiber,
  });

  final DateTime date;
  final List<MealLog> meals;
  final List<WaterEntryEntity> waterEntries;
  final int totalCalories;
  final int totalWaterMl;
  final double totalProtein;
  final double totalCarbs;
  final double totalFat;
  final double totalFiber;

  bool get isEmpty =>
      meals.isEmpty &&
      waterEntries.isEmpty &&
      totalCalories == 0 &&
      totalWaterMl == 0;
}
