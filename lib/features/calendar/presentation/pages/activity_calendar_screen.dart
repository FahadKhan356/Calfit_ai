import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/entities/calendar_tracking.dart';
import '../../../../core/domain/entities/meal_entity.dart';
import '../../../../core/domain/entities/water_entry_entity.dart';
import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../core/domain/repositories/water_repository.dart';
import '../../../../core/domain/usecases/all_usecases.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/services/streak_service.dart';
import '../../../../models/food_result.dart';
import '../../../../shared/theme/app_theme.dart';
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

  static const Color _purple = Color(AppColors.authPurple);
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? AppDarkColors.background : const Color(0xFFF7F6FB);
  Color get _surface => _isDark ? AppDarkColors.surface : Colors.white;
  Color get _purpleSoft => _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF0ECFF);
  Color get _textPrimary => _isDark ? AppDarkColors.textPrimary : const Color(0xFF1F1F2E);
  Color get _textSecondary => _isDark ? AppDarkColors.textSecondary : const Color(0xFF72707F);
  Color get _border => _isDark ? AppDarkColors.border : const Color(0xFFE7E3EF);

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
      final key = '${user.id}-${_selectedDay!.year}-${_selectedDay!.month}-${_selectedDay!.day}';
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
    final cacheKey = '${user.id}-${dateOnly.year}-${dateOnly.month}-${dateOnly.day}';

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
      final waterFuture = sl<WaterRepository>().getWaterEntries(user.id, dateOnly);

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
      // Load the real streak so the "Streak Tracker" pill in the header shows live data.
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
          _error = e.toString();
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
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            if (_loading && _tracking != null)
              const LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(_purple),
              ),
            Expanded(
              child: _tracking != null
                  ? _buildContent()
                  : _loading
                      ? const Center(child: CircularProgressIndicator(color: _purple))
                      : _error != null
                          ? _buildError()
                          : _buildContent(),
            ),
          ],
        ),
      ),
    );

Widget _buildHeader() => Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: Icon(Icons.arrow_back_ios_new_rounded,
                  size: 18, color: _textPrimary),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Activity Calendar',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _textPrimary,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _purpleSoft,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department_rounded,
                    size: 15, color: _purple),
                const SizedBox(width: 4),
                Text(
                  '$_streak Day Streak',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: _purple),
                ),
              ],
            ),
          ),
        ],
      ),
    );

  Widget _buildError() => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off_rounded, size: 42, color: _textSecondary),
          const SizedBox(height: 12),
          Text(
            'Could not load your activity.\n$_error',
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _load,
            style: ElevatedButton.styleFrom(backgroundColor: _purple),
            child: const Text('Retry'),
          ),
        ],
      ),
    );

  Widget _buildContent() => SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          _buildMonthCard(),
          const SizedBox(height: 16),
          _buildLegend(),
          const SizedBox(height: 16),
          _buildSelectedDayDetail(),
        ],
      ),
    );
Widget _buildMonthCard() {
    const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final firstDayWeekday = _month.weekday - 1; // 0 = Monday
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;

    final cells = <Widget>[];
    for (var i = 0; i < firstDayWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_month.year, _month.month, day);
      cells.add(_buildDayCell(date));
    }
    final remaining = (7 - (cells.length % 7)) % 7;
    for (var i = 0; i < remaining; i++) {
      cells.add(const SizedBox.shrink());
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _monthNav(Icons.chevron_left_rounded, _prevMonth),
              Expanded(
                child: Text(
                  '${_monthName(_month.month)} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
              ),
              _monthNav(Icons.chevron_right_rounded, _nextMonth),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: weekDays
                .map((d) => Expanded(
                      child: Text(
                        d,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textSecondary,
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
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

  Widget _buildDayCell(DateTime date) {
    final tracking = _tracking;
    final isToday = _isSameDay(date, _today);
    final isSelected = _selectedDay != null && _isSameDay(date, _selectedDay!);

    final hasWaterGoal = (tracking?.targetWaterMl ?? 0) > 0;
    final hasCalGoal = (tracking?.targetCalories ?? 0) > 0;
    final waterLogged = (tracking?.waterOn(date) ?? 0) > 0;
    final caloriesLogged = (tracking?.caloriesOn(date) ?? 0) > 0;
    final waterHit = tracking?.waterHitOn(date) ?? false;
    final caloriesHit = tracking?.caloriesHitOn(date) ?? false;

    final bg = isToday
        ? _purple
        : isSelected
            ? _purpleSoft
            : (_isDark ? AppDarkColors.surfaceAlt : _surface);
    final numberColor = isToday ? Colors.white : _textPrimary;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedDay = date);
        _loadDayHistory(date);
      },
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: numberColor,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _goalDayIcon(
                  hasGoal: hasWaterGoal,
                  hit: waterHit,
                  logged: waterLogged,
                ),
                const SizedBox(width: 3),
                _goalDayIcon(
                  hasGoal: hasCalGoal,
                  hit: caloriesHit,
                  logged: caloriesLogged,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Per-goal mini mark in a calendar cell:
  /// - green check → goal reached that day
  /// - red cross → activity logged that day but below goal
  /// - gray dot   → nothing logged (or no goal set)
  Widget _goalDayIcon({
    required bool hasGoal,
    required bool hit,
    required bool logged,
  }) {
    if (hasGoal && hit) {
      return const Icon(Icons.check_circle_rounded,
          size: 11, color: Color(0xFF34C759));
    }
    if (hasGoal && logged) {
      return const Icon(Icons.cancel_rounded,
          size: 11, color: Color(0xFFE53935));
    }
    return _MiniDot(
      color: _isDark ? AppDarkColors.border : const Color(0xFFD0CDDD),
      size: 4,
    );
  }
Widget _buildLegend() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _legendItem(
            const Icon(Icons.check_circle_rounded,
                size: 14, color: Color(0xFF34C759)),
            'Goal met',
          ),
          _legendItem(
            const Icon(Icons.cancel_rounded, size: 14, color: Color(0xFFE53935)),
            'Below goal',
          ),
          _legendItem(
            const Icon(Icons.today_rounded, size: 14, color: _purple),
            'Today',
          ),
        ],
      ),
    );

  Widget _legendItem(Widget dot, String label) => Row(
      children: [
        dot,
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _textSecondary,
          ),
        ),
      ],
    );

  Widget _buildSelectedDayDetail() {
    final date = _selectedDay;
    if (date == null) {
      return const SizedBox.shrink();
    }
    final tracking = _tracking;
    final history = _selectedDayHistory;

    final water = history?.totalWaterMl ?? (tracking?.waterOn(date) ?? 0);
    final calories = history?.totalCalories ?? (tracking?.caloriesOn(date) ?? 0);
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
        // ─── Header Gradient Card ───
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF5B4EE8), Color(0xFF8F7DFF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5B4EE8).withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date Title & Badges
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('EEEE, d MMMM').format(date),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (isToday) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'TODAY',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (bothHit)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34C759).withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.stars_rounded, size: 12, color: Colors.white),
                          SizedBox(width: 3),
                          Text(
                            'Goals Met',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Goals row (Water & Calories)
              Row(
                children: [
                  Expanded(
                    child: _detailTile(
                      icon: Icons.water_drop_rounded,
                      value: '$water / ${waterTarget > 0 ? waterTarget : 2000} ml',
                      label: 'Water',
                      done: isWaterHit,
                      progress: waterTarget > 0 ? (water / waterTarget).clamp(0.0, 1.0) : 0.0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _detailTile(
                      icon: Icons.local_fire_department_rounded,
                      value: '$calories / ${calTarget > 0 ? calTarget : 2000} kcal',
                      label: 'Calories',
                      done: isCalHit,
                      progress: calTarget > 0 ? (calories / calTarget).clamp(0.0, 1.0) : 0.0,
                    ),
                  ),
                ],
              ),

              // Macro breakdown pills (if any food was recorded)
              if (hasMacros) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _macroColumn('Protein', '${totalProtein.toStringAsFixed(1)}g'),
                      _macroColumnDivider(),
                      _macroColumn('Carbs', '${totalCarbs.toStringAsFixed(1)}g'),
                      _macroColumnDivider(),
                      _macroColumn('Fat', '${totalFat.toStringAsFixed(1)}g'),
                      _macroColumnDivider(),
                      _macroColumn('Fiber', '${totalFiber.toStringAsFixed(1)}g'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ─── Meals Consumed Section ───
        _buildMealsSection(date, history, calTarget),

        const SizedBox(height: 20),

        // ─── Water Intake Logs Section ───
        _buildWaterSection(date, history, waterTarget, water),
      ],
    );
  }

  Widget _macroColumn(String label, String value) => Column(
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.8),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      );

  Widget _macroColumnDivider() => Container(
        width: 1,
        height: 22,
        color: Colors.white.withValues(alpha: 0.22),
      );

  Widget _buildMealsSection(DateTime date, _DayHistory? history, int calTarget) {
    final meals = history?.meals ?? const <MealLog>[];
    final isLoading = _loadingDayHistory && history == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Meals Consumed',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: _purpleSoft,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                '${meals.length}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _purple,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (isLoading)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: _purple),
              ),
            ),
          )
        else if (meals.isNotEmpty)
          ...meals.map((meal) => _mealHistoryCard(meal, calTarget))
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _purpleSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.restaurant_rounded, color: _purple, size: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No meals logged on this day',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Meals recorded on ${DateFormat('d MMMM').format(date)} will appear here.',
                        style: TextStyle(
                          fontSize: 12,
                          color: _textSecondary,
                          height: 1.3,
                        ),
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

  Widget _mealHistoryCard(MealLog meal, int calTarget) {
    final mealColor = _getMealColor(meal.mealType);
    final dark = _isDark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.20 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            FoodNutritionDetailSheet.show(
              context,
              meal: meal,
              onRemove: null,
              dailyCalorieGoal: calTarget > 0 ? calTarget : 2000,
              isReadOnly: true,
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Meal type icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: mealColor.withValues(alpha: dark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      _getMealIcon(meal.mealType),
                      size: 22,
                      color: mealColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name & Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              meal.foodName,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${meal.calories} kcal',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _purple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: mealColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              meal.mealType.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: mealColor,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${meal.servingSize.round()} ${meal.servingUnit}',
                            style: TextStyle(
                              fontSize: 11,
                              color: _textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Macro mini chips
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _historyMacroPill('P', '${meal.protein.toStringAsFixed(1)}g'),
                          _historyMacroPill('C', '${meal.carbs.toStringAsFixed(1)}g'),
                          _historyMacroPill('F', '${meal.fat.toStringAsFixed(1)}g'),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: _textSecondary.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _historyMacroPill(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFF3F1FA),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: _textSecondary,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
              ),
            ),
          ],
        ),
      );

  Widget _buildWaterSection(
    DateTime date,
    _DayHistory? history,
    int waterTarget,
    int waterTotal,
  ) {
    final entries = history?.waterEntries ?? const <WaterEntryEntity>[];
    final isLoading = _loadingDayHistory && history == null;
    final glasses = (waterTotal / 250).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Water Intake',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                '$waterTotal ml ${glasses > 0 ? '($glasses glasses)' : ''}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF007AFF),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (isLoading)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF007AFF)),
              ),
            ),
          )
        else if (entries.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: entries.map((e) {
                final timeStr = e.createdAt != null
                    ? DateFormat('h:mm a').format(e.createdAt!.toLocal())
                    : 'Logged';
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.water_drop_rounded, size: 14, color: Color(0xFF007AFF)),
                      const SizedBox(width: 4),
                      Text(
                        '+${e.amountMl} ml',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        timeStr,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          )
        else if (waterTotal > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                const Icon(Icons.water_drop_rounded, color: Color(0xFF007AFF), size: 20),
                const SizedBox(width: 10),
                Text(
                  'Total $waterTotal ml recorded for this day.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(Icons.water_drop_outlined, color: Color(0xFF007AFF), size: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No water logged on this day',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Stay hydrated! Track your water intake to keep your streak alive.',
                        style: TextStyle(
                          fontSize: 12,
                          color: _textSecondary,
                          height: 1.3,
                        ),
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
        return const Color(0xFFFF9500);
      case 'lunch':
        return const Color(0xFF34C759);
      case 'dinner':
        return const Color(0xFF5856D6);
      case 'snack':
        return const Color(0xFFFF2D55);
      default:
        return _purple;
    }
  }

  Widget _detailTile({
    required IconData icon,
    required String value,
    required String label,
    required bool done,
    double progress = 0.0,
  }) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (done)
                const Icon(Icons.check_circle_rounded,
                    size: 16, color: Color(0xFF34C759))
              else
                Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              if (done)
                const Text(
                  'MET',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF34C759),
                    letterSpacing: 0.5,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.20),
              valueColor: AlwaysStoppedAnimation<Color>(
                done ? const Color(0xFF34C759) : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

  Widget _monthNav(IconData icon, VoidCallback onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: _purpleSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: _purple),
      ),
    );

  static String _monthName(int month) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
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
      meals.isEmpty && waterEntries.isEmpty && totalCalories == 0 && totalWaterMl == 0;
}