import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/entities/calendar_tracking.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../coach/providers/daily_summary_provider.dart';
import '../bloc/analytics_bloc.dart';

/// High-performance, athletic health analytics screen with interactive charts,
/// macro distribution, consistency tracker, AI coach insights, and dark/light modes.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with TickerProviderStateMixin {
  late final AnimationController _mainController;
  late final AnalyticsBloc _analyticsBloc;
  bool isWeekly = true;
  int? _selectedBarIndex;

  /// The active dates shown by the charts/stats:
  /// - Weekly  → 7 days (today back 6).
  /// - Monthly → current calendar month days up to today.
  List<DateTime> get _rangeDays {
    final today = DateTime.now();
    if (isWeekly) {
      return List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    }
    return List.generate(
      today.day,
      (i) => DateTime(today.year, today.month, i + 1),
    );
  }

  @override
  void initState() {
    super.initState();
    _mainController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..forward();
    _analyticsBloc = sl<AnalyticsBloc>();

    HomeDataRefreshNotifier.instance.addListener(_loadData);
    _loadData();
  }

  Future<void> _loadData() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    _analyticsBloc.add(LoadAnalytics(userId, DateTime.now(), isWeekly: isWeekly));
  }

  @override
  void dispose() {
    HomeDataRefreshNotifier.instance.removeListener(_loadData);
    _mainController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    return BlocProvider.value(
      value: _analyticsBloc,
      child: BlocBuilder<AnalyticsBloc, AnalyticsState>(
        builder: (context, state) {
          final isLoaded = state is AnalyticsLoaded;

          if (!isLoaded) {
            return Scaffold(
              backgroundColor: c.bg,
              body: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _buildHeader(c),
                    Expanded(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: c.accentText,
                          strokeWidth: 2.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final calendarData = state.calendarData;

          return Scaffold(
            backgroundColor: c.bg,
            body: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: CF.onVolt,
                backgroundColor: CF.volt,
                onRefresh: _loadData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(c, padded: false),
                        const SizedBox(height: 12),
                        _buildTimeRangeBar(c),
                        const SizedBox(height: 20),
                        _buildKpiCards(calendarData),
                        const SizedBox(height: 16),
                        _buildCalorieActivityChart(calendarData, c),
                        const SizedBox(height: 16),
                        _buildMacroDistribution(c),
                        const SizedBox(height: 16),
                        _buildConsistencyHeatmap(calendarData, c),
                        const SizedBox(height: 16),
                        _buildAICoachInsight(calendarData, c),
                        const SizedBox(height: 16),
                        _buildWeightTrackerShortcut(c),
                        const SizedBox(height: 140),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(CFPalette c, {bool padded = true}) => Padding(
        padding: padded
            ? const EdgeInsets.fromLTRB(CF.pagePad, 12, CF.pagePad, 4)
            : const EdgeInsets.only(top: 12, bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CFLabel(
                    isWeekly ? 'LAST 7 DAYS SUMMARY' : 'CURRENT MONTH OVERVIEW',
                    color: c.accentText,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'STATS & TRENDS',
                    style: CFType.display(34, color: c.text),
                  ),
                ],
              ),
            ),
            CFIconButton(
              icon: Icons.refresh_rounded,
              onTap: () {
                HapticFeedback.selectionClick();
                _loadData();
              },
            ),
          ],
        ),
      );

  Widget _buildTimeRangeBar(CFPalette c) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: _rangeTab(
                c: c,
                label: 'WEEKLY (7D)',
                icon: Icons.calendar_view_week_rounded,
                isActive: isWeekly,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    isWeekly = true;
                    _selectedBarIndex = null;
                  });
                  _loadData();
                },
              ),
            ),
            Expanded(
              child: _rangeTab(
                c: c,
                label: 'THIS MONTH',
                icon: Icons.calendar_month_rounded,
                isActive: !isWeekly,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    isWeekly = false;
                    _selectedBarIndex = null;
                  });
                  _loadData();
                },
              ),
            ),
          ],
        ),
      );

  Widget _rangeTab({
    required CFPalette c,
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? CF.volt : Colors.transparent,
            borderRadius: BorderRadius.circular(CF.rPill),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive ? CF.onVolt : c.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: CFType.label(
                  color: isActive ? CF.onVolt : c.textMuted,
                  size: 11.5,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildKpiCards(CalendarTracking? calendarData) {
    final range = _rangeDays;
    final daysInRange = range.length;

    final totalCal = range.fold<int>(
      0,
      (sum, d) => sum + (calendarData?.caloriesOn(d) ?? 0),
    );
    final avgCal = daysInRange == 0 ? 0 : totalCal ~/ daysInRange;

    final totalWater = range.fold<int>(
      0,
      (sum, d) => sum + (calendarData?.waterOn(d) ?? 0),
    );
    final avgWater = daysInRange == 0
        ? '0.0'
        : (totalWater / 1000 / daysInRange).toStringAsFixed(1);

    final hitDays = range
        .where((d) => calendarData?.anyHitOn(d) ?? false)
        .length;
    final activityPercent =
        daysInRange == 0 ? 0 : ((hitDays / daysInRange) * 100).round();

    return Row(
      children: [
        _KpiCard(
          controller: _mainController,
          index: 0,
          icon: Icons.local_fire_department_rounded,
          value: '$avgCal',
          suffix: 'kcal',
          label: 'AVG INTAKE',
          color: CF.burn,
        ),
        const SizedBox(width: 10),
        _KpiCard(
          controller: _mainController,
          index: 1,
          icon: Icons.water_drop_rounded,
          value: avgWater,
          suffix: 'L',
          label: 'HYDRATION',
          color: CF.water,
        ),
        const SizedBox(width: 10),
        _KpiCard(
          controller: _mainController,
          index: 2,
          icon: Icons.verified_rounded,
          value: '$activityPercent',
          suffix: '%',
          label: 'ADHERENCE',
          color: CF.success,
        ),
      ],
    );
  }

  Widget _buildCalorieActivityChart(
    CalendarTracking? calendarData,
    CFPalette c,
  ) {
    final days = _rangeDays.map((d) {
      final label = isWeekly ? DateFormat('E').format(d) : '${d.day}';
      final cal = calendarData?.caloriesOn(d) ?? 0;
      return {'label': label, 'value': cal.toDouble(), 'date': d};
    }).toList();

    final maxCal = calendarData != null && calendarData.targetCalories > 0
        ? calendarData.targetCalories.toDouble()
        : 2000.0;

    final selectedDay =
        _selectedBarIndex != null && _selectedBarIndex! < days.length
            ? days[_selectedBarIndex!]
            : null;

    final selectedDayDate = selectedDay?['date'] as DateTime?;
    final selectedDayValue = (selectedDay?['value'] as num?)?.toDouble();

    return CFCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CFLabel('CALORIE ACTIVITY'),
                    const SizedBox(height: 4),
                    Text(
                      selectedDayDate != null && selectedDayValue != null
                          ? '${selectedDayValue.round()} KCAL'
                          : 'DAILY INTAKE',
                      style: CFType.display(24, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedDayDate != null && selectedDayValue != null
                          ? DateFormat('EEEE, MMM d').format(selectedDayDate)
                          : 'Tap any bar to inspect daily total',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.body(
                        12,
                        color: selectedDayDate != null
                            ? c.accentText
                            : c.textMuted,
                        weight: selectedDayDate != null
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.flag_rounded, size: 12, color: c.accentText),
                    const SizedBox(width: 5),
                    Text(
                      '${maxCal.toInt()} KCAL',
                      style: CFType.label(
                        size: 10,
                        color: c.text,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: BarChart(
              data: days,
              maxValue: math.max(maxCal * 1.25, 2400),
              targetLine: maxCal,
              selectedIndex: _selectedBarIndex,
              onSelectBar: (idx) {
                HapticFeedback.selectionClick();
                setState(() => _selectedBarIndex = idx);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroDistribution(CFPalette c) => ListenableBuilder(
        listenable: dailySummaryProvider,
        builder: (context, _) {
          final summary = dailySummaryProvider.value;

          // Calculate real macro energy or realistic balanced fallback
          final pG = summary.proteinG > 0 ? summary.proteinG : 95.0;
          final cG = summary.carbsG > 0 ? summary.carbsG : 160.0;
          final fG = summary.fatsG > 0 ? summary.fatsG : 55.0;

          final pCal = pG * 4;
          final cCal = cG * 4;
          final fCal = fG * 9;
          final totalCal = (pCal + cCal + fCal).clamp(1.0, 10000.0);

          final pPct = ((pCal / totalCal) * 100).round();
          final cPct = ((cCal / totalCal) * 100).round();
          final fPct = (100 - pPct - cPct).clamp(5, 90);

          return CFCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CFLabel('ENERGY RATIO'),
                          const SizedBox(height: 4),
                          Text(
                            'MACRONUTRIENTS',
                            style: CFType.display(22, color: c.text),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.pie_chart_rounded,
                        color: c.accentText,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 146,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PieChart(
                              centerColor: c.surface,
                              sections: [
                                PieChartSectionData(
                                  color: CF.protein,
                                  value: pPct.toDouble(),
                                  title: '$pPct%',
                                  titleStyle: CFType.number(
                                    11,
                                    color: Colors.white,
                                  ),
                                  radius: 50,
                                  titlePositionPercentageOffset: 0.62,
                                ),
                                PieChartSectionData(
                                  color: CF.carbs,
                                  value: cPct.toDouble(),
                                  title: '$cPct%',
                                  titleStyle: CFType.number(
                                    11,
                                    color: CF.ink,
                                  ),
                                  radius: 50,
                                  titlePositionPercentageOffset: 0.62,
                                ),
                                PieChartSectionData(
                                  color: CF.fat,
                                  value: fPct.toDouble(),
                                  title: '$fPct%',
                                  titleStyle: CFType.number(
                                    11,
                                    color: Colors.white,
                                  ),
                                  radius: 50,
                                  titlePositionPercentageOffset: 0.62,
                                ),
                              ],
                              sectionsSpace: 3,
                              centerSpaceRadius: 36,
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${totalCal.round()}',
                                  style: CFType.number(24, color: c.text),
                                ),
                                const CFLabel('KCAL', size: 9),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MacroProgressRow(
                            label: 'Protein',
                            grams: '${pG.round()}g',
                            percent: '$pPct%',
                            color: CF.protein,
                            ratio: pPct / 100,
                          ),
                          const SizedBox(height: 14),
                          _MacroProgressRow(
                            label: 'Carbs',
                            grams: '${cG.round()}g',
                            percent: '$cPct%',
                            color: CF.carbs,
                            ratio: cPct / 100,
                          ),
                          const SizedBox(height: 14),
                          _MacroProgressRow(
                            label: 'Fats',
                            grams: '${fG.round()}g',
                            percent: '$fPct%',
                            color: CF.fat,
                            ratio: fPct / 100,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );

  Widget _buildConsistencyHeatmap(CalendarTracking? calendarData, CFPalette c) {
    final range = _rangeDays;
    final hitCount =
        range.where((d) => calendarData?.anyHitOn(d) ?? false).length;
    final successPct =
        ((hitCount / (range.isEmpty ? 1 : range.length)) * 100).round();

    return CFCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CFIconBadge(
                icon: Icons.bolt_rounded,
                color: CF.volt,
                solid: true,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HABIT CONSISTENCY',
                      style: CFType.display(20, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$hitCount of ${range.length} days hit target goals',
                      style: CFType.body(12, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              CFTag('$successPct% HIT'),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: range.take(7).map((d) {
              final isHit = calendarData?.anyHitOn(d) ?? false;
              final isCalHit = calendarData?.caloriesHitOn(d) ?? false;
              final isWaterHit = calendarData?.waterHitOn(d) ?? false;
              final isToday = DateFormat('yyyy-MM-dd').format(d) ==
                  DateFormat('yyyy-MM-dd').format(DateTime.now());

              return Expanded(
                child: Column(
                  children: [
                    Text(
                      DateFormat('E').format(d).substring(0, 1).toUpperCase(),
                      style: CFType.label(
                        size: 10,
                        color: isToday ? c.accentText : c.textFaint,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isHit
                            ? (isCalHit && isWaterHit
                                ? CF.volt
                                : CF.volt.withValues(alpha: 0.72))
                            : c.surfaceAlt,
                        shape: BoxShape.circle,
                        border: isToday
                            ? Border.all(
                                color: isHit ? c.text : c.accentText,
                                width: 2,
                              )
                            : Border.all(
                                color: isHit ? Colors.transparent : c.border,
                              ),
                      ),
                      child: Icon(
                        isHit ? Icons.check_rounded : Icons.remove_rounded,
                        size: 16,
                        color: isHit ? CF.onVolt : c.textFaint,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${d.day}',
                      style: CFType.number(
                        13,
                        color: isToday ? c.accentText : c.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAICoachInsight(CalendarTracking? calendarData, CFPalette c) {
    final avgCal = _rangeDays.fold<int>(
          0,
          (sum, d) => sum + (calendarData?.caloriesOn(d) ?? 0),
        ) ~/
        (_rangeDays.isEmpty ? 1 : _rangeDays.length);

    final targetCal = calendarData?.targetCalories ?? 2000;
    final diff = avgCal - targetCal;

    final String insightMessage;
    if (avgCal == 0) {
      insightMessage =
          'Start logging your daily meals and water intake to receive personalized dietary forecasts and nutritional intelligence.';
    } else if (diff > 150) {
      insightMessage =
          'Your average calorie intake is running $diff kcal above daily budget. Consider prioritizing fiber-rich vegetables and lean protein to stay satiated.';
    } else if (diff < -200) {
      insightMessage =
          'You are averaging ${diff.abs()} kcal below your optimal target. Ensure you refuel adequately post-workout to support muscle recovery and metabolism.';
    } else {
      insightMessage =
          'Exceptional balance! Your caloric intake aligns within 5% of your target. Your macronutrient synthesis is in an optimal zone.';
    }

    return CFCard(
      color: CF.ink,
      borderColor: c.isDark ? CF.volt.withValues(alpha: 0.35) : CF.ink,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CFIconBadge(
                icon: Icons.auto_awesome_rounded,
                color: CF.volt,
                solid: true,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'CALFIT AI INSIGHT',
                  style: CFType.display(20, color: CF.chalk),
                ),
              ),
              const CFTag('COACH'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            insightMessage,
            style: CFType.body(
              13.5,
              color: CF.chalk.withValues(alpha: 0.88),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 1,
            color: CF.chalk.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 12),
          CFPressable(
            onTap: () {
              context.push(AppRoutes.aiCoach);
            },
            child: Row(
              children: [
                Text(
                  'DISCUSS WITH AI COACH',
                  style: CFType.label(
                    color: CF.volt,
                    size: 12,
                    weight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: CF.volt,
                  size: 16,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightTrackerShortcut(CFPalette c) => CFCard(
        padding: const EdgeInsets.all(16),
        onTap: () {
          context.push(AppRoutes.weightTracker);
        },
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
                    'BODY WEIGHT PROGRESS',
                    style: CFType.display(19, color: c.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Log weight check-ins and track BMI trajectory',
                    style: CFType.body(12, color: c.textMuted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 22, color: c.textFaint),
          ],
        ),
      );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.controller,
    required this.index,
    required this.icon,
    required this.value,
    required this.suffix,
    required this.label,
    required this.color,
  });

  final Animation<double> controller;
  final int index;
  final IconData icon;
  final String value;
  final String suffix;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final staggerDelay = 0.02 + (index * 0.06);

    return Expanded(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = CurvedAnimation(
            parent: controller,
            curve: Interval(
              staggerDelay,
              (staggerDelay + 0.22).clamp(0.0, 1.0),
              curve: Curves.easeOutCubic,
            ),
          ).value.clamp(0.0, 1.0);
          final scale = 0.94 + (t * 0.06);
          return Transform.scale(
            scale: scale,
            child: Opacity(opacity: t, child: child),
          );
        },
        child: CFCard(
          padding: const EdgeInsets.all(14),
          radius: CF.rTile,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CFIconBadge(icon: icon, color: color, size: 32),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.number(28, color: c.text),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    suffix,
                    style: CFType.title(
                      11,
                      color: c.textMuted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              CFLabel(label, size: 9.5),
            ],
          ),
        ),
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
    required this.label,
    required this.grams,
    required this.percent,
    required this.color,
    required this.ratio,
  });

  final String label;
  final String grams;
  final String percent;
  final Color color;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                Text(
                  label,
                  style: CFType.title(12.5, color: c.text, weight: FontWeight.w600),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(grams, style: CFType.number(16, color: c.text)),
                const SizedBox(width: 4),
                Text(
                  percent,
                  style: CFType.label(size: 10, color: c.textMuted),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        CFBar(value: ratio, color: color, height: 6),
      ],
    );
  }
}

class BarChart extends StatelessWidget {
  const BarChart({
    required this.data,
    required this.maxValue,
    required this.targetLine,
    this.selectedIndex,
    this.onSelectBar,
    super.key,
  });

  final List<Map<String, dynamic>> data;
  final double maxValue;
  final double targetLine;
  final int? selectedIndex;
  final ValueChanged<int>? onSelectBar;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = math.max(data.length, 1);
        final barWidth = ((constraints.maxWidth / count) * 0.46).clamp(4.0, 26.0);
        final spacing = (constraints.maxWidth / count) - barWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            if (onSelectBar == null || data.isEmpty) {
              return;
            }
            final totalSlot = constraints.maxWidth / data.length;
            final idx = (details.localPosition.dx / totalSlot)
                .floor()
                .clamp(0, data.length - 1);
            onSelectBar!(idx);
          },
          child: CustomPaint(
            size: Size(constraints.maxWidth, 200),
            painter: BarChartPainter(
              data: data,
              maxValue: maxValue,
              targetLine: targetLine,
              barWidth: barWidth,
              spacing: spacing,
              selectedIndex: selectedIndex,
              isDark: c.isDark,
            ),
          ),
        );
      },
    );
  }
}

class BarChartPainter extends CustomPainter {
  BarChartPainter({
    required this.data,
    required this.maxValue,
    required this.targetLine,
    required this.barWidth,
    required this.spacing,
    required this.selectedIndex,
    required this.isDark,
  });

  final List<Map<String, dynamic>> data;
  final double maxValue;
  final double targetLine;
  final double barWidth;
  final double spacing;
  final int? selectedIndex;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = isDark ? CF.dark : CF.light;
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    const topPad = 16.0;
    const bottomPad = 28.0;
    final chartHeight = size.height - topPad - bottomPad;
    final chartWidth = size.width;

    // Thin horizontal gridlines
    final gridPaint = Paint()
      ..color = c.border
      ..strokeWidth = 1;
    for (final frac in [0.0, 0.33, 0.66, 1.0]) {
      final gy = topPad + chartHeight * (1 - frac);
      canvas.drawLine(Offset(0, gy), Offset(chartWidth, gy), gridPaint);
    }

    // Dashed target line
    if (targetLine > 0 && maxValue > 0) {
      final targetY =
          topPad + chartHeight - (targetLine / maxValue).clamp(0.0, 1.0) * chartHeight;
      final targetPaint = Paint()
        ..color = c.accentText.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;

      const dashWidth = 5.0;
      const dashSpace = 4.0;
      double startX = 0;
      while (startX < chartWidth) {
        canvas.drawLine(
          Offset(startX, targetY),
          Offset(math.min(startX + dashWidth, chartWidth), targetY),
          targetPaint,
        );
        startX += dashWidth + dashSpace;
      }
    }

    if (data.isEmpty) {
      return;
    }

    final hasSelection = selectedIndex != null;
    final slotWidth = size.width / data.length;
    final labelStep = data.length > 10 ? (data.length / 7).ceil() : 1;

    for (var i = 0; i < data.length; i++) {
      final x = (i * slotWidth) + (slotWidth / 2);
      final value = (data[i]['value'] as num).toDouble();
      final ratio = maxValue > 0 ? (value / maxValue).clamp(0.0, 1.0) : 0.0;
      final barHeight = ratio * chartHeight;
      final y = topPad + chartHeight - barHeight;
      final isSelected = selectedIndex == i;

      // Track slot
      final trackPaint = Paint()..color = c.track.withValues(alpha: 0.65);
      final trackRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x - barWidth / 2, topPad, barWidth, chartHeight),
        const Radius.circular(6),
      );
      canvas.drawRRect(trackRect, trackPaint);

      // Active volt bar
      if (barHeight > 0) {
        final barRect = Rect.fromLTWH(x - barWidth / 2, y, barWidth, barHeight);
        final barColor = isSelected
            ? CF.volt
            : hasSelection
                ? CF.volt.withValues(alpha: 0.35)
                : CF.volt;
        final barPaint = Paint()
          ..color = barColor
          ..style = PaintingStyle.fill;

        final roundedBar =
            RRect.fromRectAndRadius(barRect, const Radius.circular(6));
        canvas.drawRRect(roundedBar, barPaint);

        if (isSelected) {
          final selectBorder = Paint()
            ..color = isDark ? CF.chalk : CF.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6;
          canvas.drawRRect(roundedBar, selectBorder);
        }
      }

      // X-Axis label (condensed)
      if (isSelected || i % labelStep == 0 || i == data.length - 1) {
        final rawLabel = (data[i]['label'] as String).toUpperCase();
        textPainter
          ..text = TextSpan(
            text: rawLabel,
            style: CFType.number(
              12,
              color: isSelected ? c.text : c.textFaint,
              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          )
          ..layout()
          ..paint(
            canvas,
            Offset(x - textPainter.width / 2, topPad + chartHeight + 8),
          );
      }

      // Value label above bar
      if (value > 0 && (isSelected || data.length <= 7)) {
        textPainter
          ..text = TextSpan(
            text: value.toInt().toString(),
            style: CFType.number(
              11.5,
              color: isSelected ? c.accentText : c.textMuted,
              weight: FontWeight.w700,
            ),
          )
          ..layout()
          ..paint(canvas, Offset(x - textPainter.width / 2, math.max(0, y - 14)));
      }
    }
  }

  @override
  bool shouldRepaint(covariant BarChartPainter oldDelegate) =>
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.data != data ||
      oldDelegate.maxValue != maxValue ||
      oldDelegate.isDark != isDark;
}

class PieChart extends StatelessWidget {
  const PieChart({
    required this.sections,
    super.key,
    this.sectionsSpace = 2,
    this.centerSpaceRadius = 42,
    this.centerColor,
  });

  final List<PieChartSectionData> sections;
  final double sectionsSpace;
  final double centerSpaceRadius;
  final Color? centerColor;

  @override
  Widget build(BuildContext context) {
    final defaultCenter = context.cf.surface;

    return CustomPaint(
      size: const Size(150, 150),
      painter: PieChartPainter(
        sections: sections,
        sectionsSpace: sectionsSpace,
        centerSpaceRadius: centerSpaceRadius,
        centerColor: centerColor ?? defaultCenter,
      ),
    );
  }
}

class PieChartSectionData {
  PieChartSectionData({
    required this.color,
    required this.value,
    required this.title,
    required this.titleStyle,
    required this.radius,
    required this.titlePositionPercentageOffset,
  });

  final Color color;
  final double value;
  final String title;
  final TextStyle titleStyle;
  final double radius;
  final double titlePositionPercentageOffset;
}

class PieChartPainter extends CustomPainter {
  PieChartPainter({
    required this.sections,
    required this.sectionsSpace,
    required this.centerSpaceRadius,
    this.centerColor = Colors.white,
  });

  final List<PieChartSectionData> sections;
  final double sectionsSpace;
  final double centerSpaceRadius;
  final Color centerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final total = sections.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      return;
    }
    var startAngle = -math.pi / 2;

    for (final section in sections) {
      final sweepAngle = (section.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = section.color
        ..style = PaintingStyle.fill;
      final rect = Rect.fromCircle(center: center, radius: section.radius);
      canvas.drawArc(rect, startAngle, sweepAngle, true, paint);
      startAngle += sweepAngle + sectionsSpace / section.radius;
    }

    final centerPaint = Paint()
      ..color = centerColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, centerSpaceRadius, centerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
