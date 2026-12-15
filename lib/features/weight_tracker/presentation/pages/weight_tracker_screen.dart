import 'package:fitfuel_ai/core/di/service_locator.dart';
import 'package:fitfuel_ai/core/domain/entities/user_profile_entity.dart';
import 'package:fitfuel_ai/core/domain/entities/weight_entry_entity.dart';
import 'package:fitfuel_ai/core/domain/repositories/weight_repository.dart';
import 'package:fitfuel_ai/core/domain/usecases/all_usecases.dart';
import 'package:fitfuel_ai/core/services/home_data_refresh_notifier.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/utils/bmi_calculator.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ─────────────────────────────────────────────
//  Weight Entry Model
// ─────────────────────────────────────────────
class WeightEntry {
  WeightEntry({required this.date, required this.weight});
  final DateTime date;
  final double weight;
}

class WeightTrackerScreen extends StatefulWidget {
  const WeightTrackerScreen({super.key});

  @override
  State<WeightTrackerScreen> createState() => _WeightTrackerScreenState();
}

class _WeightTrackerScreenState extends State<WeightTrackerScreen> {
  bool isWeekly = true;

  // ── In-memory static cache for instant 0ms screen opening ──
  static double? _cachedCurrentWeight;
  static double? _cachedStartWeight;
  static double? _cachedGoalWeight;
  static double? _cachedHeightCm;
  static List<WeightEntry>? _cachedEntries;

  // ─── Weight Data State (real values loaded from Supabase, demo as fallback) ───
  double currentWeight = 72.4;
  double startWeight = 77;
  double goalWeight = 68;
  List<WeightEntry> weightEntries = [
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 6)), weight: 74.25),
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 5)), weight: 73.95),
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 4)), weight: 73.85),
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 3)), weight: 73.6),
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 2)), weight: 72.95),
    WeightEntry(date: DateTime.now().subtract(const Duration(days: 1)), weight: 72.55),
    WeightEntry(date: DateTime.now(), weight: 72.35),
  ];

  /// Real weight history used for the chart (kept distinct from the demo list
  /// so the Week/Month toggle never mutates fallback data).
  List<WeightEntry> _realEntries = [];
  bool _loadedRealData = false;

  /// Whether the first fetch from the DB is still in flight.
  bool _loading = true;

  /// Whether this profile is on a gain goal (goal weight > current weight).
  bool get _isGainGoal => goalWeight > currentWeight;

  /// Progress toward the goal as a percentage (direction-aware).
  double get goalProgress {
    final span = (goalWeight - startWeight).abs();
    if (span <= 0) {
      return 0;
    }
    final currentProgress = _isGainGoal
        ? (currentWeight - startWeight) / span
        : (startWeight - currentWeight) / span;
    return (currentProgress * 100).clamp(0.0, 100.0);
  }

  /// Total kg between start and goal (always positive).
  double get _totalSpan => (startWeight - goalWeight).abs();

  /// How much weight the user has already moved toward their goal (always >= 0).
  double get _done {
    final done = _isGainGoal
        ? (currentWeight - startWeight)
        : (startWeight - currentWeight);
    return done < 0 ? 0 : done;
  }

  /// How much is left until the goal (>= 0, 0 once reached).
  double get _remainingToGoal => (_totalSpan - _done).clamp(0, double.infinity);

  /// True when the user has already made at least [thresholdKg] of progress in
  /// their goal direction (loss or gain).
  bool _reached(double thresholdKg) {
    final done = _isGainGoal
        ? (currentWeight - startWeight)
        : (startWeight - currentWeight);
    return done >= thresholdKg;
  }

  /// Human label of net movement so far: "X kg gained" vs "X kg lost".
  String get _movementLabel {
    final delta = (currentWeight - startWeight).abs();
    final unit = delta.toStringAsFixed(1);
    if (delta == 0) {
      return 'No net change yet';
    }
    return _isGainGoal ? '$unit kg gained so far' : '$unit kg lost so far';
  }

  /// Difference between the latest logged weight and the previous one.
  double get _deltaSinceLastKg {
    final source = _loadedRealData ? _realEntries : weightEntries;
    if (source.length < 2) {
      return 0;
    }
    final sorted = [...source]..sort((a, b) => a.date.compareTo(b.date));
    return sorted.last.weight - sorted[sorted.length - 2].weight;
  }

  // Real profile height (cm) used to compute the live BMI card.
  double _heightCm = 175;

  @override
  void initState() {
    super.initState();
    // 0ms instant warm restore from static cache
    if (_cachedCurrentWeight != null) {
      currentWeight = _cachedCurrentWeight!;
      if (_cachedStartWeight != null) {
        startWeight = _cachedStartWeight!;
      }
      if (_cachedGoalWeight != null) {
        goalWeight = _cachedGoalWeight!;
      }
      if (_cachedHeightCm != null) {
        _heightCm = _cachedHeightCm!;
      }
      if (_cachedEntries != null && _cachedEntries!.isNotEmpty) {
        _realEntries = _cachedEntries!;
        weightEntries = _cachedEntries!;
        _loadedRealData = true;
      }
      _loading = false;
    }

    _loadData();
  }

  Future<void> _loadData() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }

    UserProfileEntity? profile;
    var history = const <WeightEntryEntity>[];
    try {
      final results = await Future.wait<Object?>([
        sl<LoadUserProfileUseCase>().call(userId),
        sl<WeightRepository>().getWeightHistory(userId),
      ]);
      profile = results[0] as UserProfileEntity?;
      history = (results[1] as List<WeightEntryEntity>?) ?? const [];
    } on Object catch (e) {
      debugPrint('WeightTracker _loadData error: $e');
    }

    if (!mounted) {
      return;
    }

    setState(() {
      final real = history
          .map((e) => WeightEntry(date: e.date, weight: e.weightKg))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      final effectiveCurrent = profile?.currentWeightKg ?? profile?.weightKg;
      if (profile != null) {
        if (profile.heightCm != null && profile.heightCm! > 0) {
          _heightCm = profile.heightCm!;
        }
        if (profile.weightKg != null && profile.weightKg! > 0) {
          startWeight = profile.weightKg!;
        }
        if (profile.goalWeightKg != null && profile.goalWeightKg! > 0) {
          goalWeight = profile.goalWeightKg!;
        }
      }

      if (real.isNotEmpty) {
        currentWeight = effectiveCurrent ?? real.last.weight;
        if (profile?.weightKg == null || profile!.weightKg! <= 0) {
          startWeight = real.first.weight;
        }
        _realEntries = real;
        _loadedRealData = true;
        weightEntries = real;
      } else {
        currentWeight = effectiveCurrent ?? currentWeight;
        _realEntries = [
          WeightEntry(date: DateTime.now(), weight: currentWeight),
        ];
        _loadedRealData = true;
        weightEntries = _realEntries;
      }

      _cachedCurrentWeight = currentWeight;
      _cachedStartWeight = startWeight;
      _cachedGoalWeight = goalWeight;
      _cachedHeightCm = _heightCm;
      _cachedEntries = _realEntries;

      _loading = false;
    });
  }

  /// Entries shown in the chart: always returns >= 2 points.
  List<WeightEntry> get _visibleEntries {
    final source = _loadedRealData ? _realEntries : weightEntries;
    if (source.isEmpty) {
      return [WeightEntry(date: DateTime.now(), weight: currentWeight)];
    }
    final cutoff = DateTime.now().subtract(Duration(days: isWeekly ? 6 : 29));
    final filtered = source.where((e) => !e.date.isBefore(cutoff)).toList();
    final eligible = filtered.length >= 2 ? filtered : source;
    if (eligible.length == 1) {
      return [eligible.first, eligible.first];
    }
    return eligible;
  }

  /// Entries shown in the recent history list (latest first, unique entries).
  List<WeightEntry> get _historyEntries {
    final source = _loadedRealData ? _realEntries : weightEntries;
    final sorted = [...source]..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(6).toList();
  }

  void _showWeightEntryDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => WeightEntryBottomSheet(
        onWeightAdded: _addWeightEntry,
        currentWeight: currentWeight,
      ),
    );
  }

  void _addWeightEntry(double weight, DateTime date) {
    HapticFeedback.lightImpact();
    setState(() {
      currentWeight = weight;
      _cachedCurrentWeight = weight;
      weightEntries.add(WeightEntry(date: date, weight: weight));
      if (weightEntries.length > 7) {
        weightEntries.removeAt(0);
      }
    });
    Navigator.pop(context);
    _persistEntry(weight, date);
  }

  Future<void> _persistEntry(double weight, DateTime date) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    try {
      await sl<WeightRepository>().addWeightEntry(
        userId,
        date,
        weight,
        _heightCm,
        null,
        null,
      );
      HomeDataRefreshNotifier.instance.refresh();
      await _loadData();
    } on Object catch (e) {
      debugPrint('WeightTracker _persistEntry error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(CF.pagePad, 12, CF.pagePad, 14),
          decoration: BoxDecoration(
            color: c.bg,
            border: Border(top: BorderSide(color: c.borderSubtle)),
          ),
          child: CFButton(
            label: 'LOG WEIGHT',
            icon: Icons.add_rounded,
            onPressed: _showWeightEntryDialog,
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const CFScreenHeader(
              title: 'WEIGHT',
              subtitle: 'BODY PROGRESS',
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: c.accentText),
                    )
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        CF.pagePad,
                        4,
                        CF.pagePad,
                        28,
                      ),
                      children: [
                        // ── A. Hero Current / Target / Change Stat Card ──
                        _HeroWeightCard(
                          currentWeight: currentWeight,
                          startWeight: startWeight,
                          goalWeight: goalWeight,
                          deltaSinceLastKg: _deltaSinceLastKg,
                          isGainGoal: _isGainGoal,
                        ),
                        const SizedBox(height: 16),

                        // ── B. Weight Trend Chart Card ──
                        CFCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const CFLabel('WEIGHT TREND'),
                                        const SizedBox(height: 2),
                                        Text(
                                          isWeekly ? 'Last 7 days' : 'Last 30 days',
                                          style: CFType.body(12, color: c.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: c.surfaceAlt,
                                      borderRadius: BorderRadius.circular(CF.rPill),
                                      border: Border.all(color: c.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _RangePill(
                                          label: 'WEEK',
                                          selected: isWeekly,
                                          onTap: () => setState(() => isWeekly = true),
                                        ),
                                        _RangePill(
                                          label: 'MONTH',
                                          selected: !isWeekly,
                                          onTap: () => setState(() => isWeekly = false),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _WeightChart(weightEntries: _visibleEntries),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── C. Goal Progress Card ──
                        _GoalProgressCard(
                          currentWeight: currentWeight,
                          startWeight: startWeight,
                          goalWeight: goalWeight,
                          goalProgress: goalProgress,
                        ),
                        const SizedBox(height: 26),

                        // ── D. Recent Entries History ──
                        if (_historyEntries.isNotEmpty) ...[
                          const CFSectionHeader('RECENT ENTRIES'),
                          _WeightHistoryCard(entries: _historyEntries),
                          const SizedBox(height: 26),
                        ],

                        // ── E. Milestones ──
                        const CFSectionHeader('MILESTONES'),
                        _MilestoneCard(
                          icon: Icons.emoji_events_rounded,
                          iconColor: CF.xp,
                          title: _isGainGoal ? 'Gained 5kg First' : 'First 5kg Lost',
                          subtitle: _movementLabel == 'No net change yet'
                              ? 'Keep going to reach your first milestone'
                              : _movementLabel,
                          statusLabel: _reached(5) ? 'REACHED' : 'IN PROGRESS',
                          reached: _reached(5),
                        ),
                        const SizedBox(height: 10),
                        _MilestoneCard(
                          icon: Icons.track_changes_rounded,
                          iconColor: CF.weight,
                          title: 'Halfway Point',
                          subtitle: _remainingToGoal > 0
                              ? '${_done.toStringAsFixed(1)}kg done, ${_remainingToGoal.toStringAsFixed(1)}kg to go'
                              : 'You have reached your goal weight',
                          statusLabel:
                              _done >= _totalSpan / 2 ? 'REACHED' : 'IN PROGRESS',
                          reached: _done >= _totalSpan / 2,
                        ),
                        const SizedBox(height: 10),
                        const _MilestoneCard(
                          icon: Icons.bolt_rounded,
                          iconColor: CF.volt,
                          title: 'Going Strong',
                          subtitle: 'Workout streak active — keep logging daily',
                          statusLabel: 'TODAY',
                          reached: false,
                        ),
                        const SizedBox(height: 16),

                        // ── F. BMI Summary Card ──
                        _BmiSummaryCard(
                          currentWeight: currentWeight,
                          heightCm: _heightCm,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  A. Hero Current / Target / Change Stat Card
// ─────────────────────────────────────────────
class _HeroWeightCard extends StatelessWidget {
  const _HeroWeightCard({
    required this.currentWeight,
    required this.startWeight,
    required this.goalWeight,
    required this.deltaSinceLastKg,
    required this.isGainGoal,
  });

  final double currentWeight;
  final double startWeight;
  final double goalWeight;
  final double deltaSinceLastKg;
  final bool isGainGoal;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final netChange = currentWeight - startWeight;
    final isLoss = deltaSinceLastKg < 0;
    final isGain = deltaSinceLastKg > 0;
    final deltaColor = deltaSinceLastKg == 0
        ? c.textMuted
        : (isGain == isGainGoal ? CF.success : CF.warning);
    final deltaLabel = deltaSinceLastKg == 0
        ? 'NO CHANGE'
        : '${isLoss ? '-' : '+'}${deltaSinceLastKg.abs().toStringAsFixed(1)} KG LAST';

    final netColor = netChange == 0
        ? c.text
        : ((netChange > 0) == isGainGoal ? CF.success : CF.warning);
    final netStr = netChange == 0
        ? '0.0'
        : '${netChange > 0 ? '+' : '-'}${netChange.abs().toStringAsFixed(1)}';

    return CFCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CFLabel('CURRENT WEIGHT'),
              CFTag(
                deltaLabel,
                color: deltaSinceLastKg == 0
                    ? c.surfaceAlt
                    : deltaColor.withValues(alpha: 0.16),
                textColor: deltaColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                currentWeight.toStringAsFixed(1),
                style: CFType.number(60, color: c.text),
              ),
              const SizedBox(width: 6),
              Text(
                'kg',
                style: CFType.title(20, color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: c.borderSubtle),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CFStat(
                  value: startWeight.toStringAsFixed(1),
                  unit: 'kg',
                  label: 'START',
                  size: 26,
                ),
              ),
              Expanded(
                child: CFStat(
                  value: goalWeight.toStringAsFixed(1),
                  unit: 'kg',
                  label: 'TARGET',
                  color: c.accentText,
                  size: 26,
                  crossAxisAlignment: CrossAxisAlignment.center,
                ),
              ),
              Expanded(
                child: CFStat(
                  value: netStr,
                  unit: 'kg',
                  label: 'CHANGE',
                  color: netColor,
                  size: 26,
                  crossAxisAlignment: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  B. Weight Trend Chart (VOLT restyled fl_chart)
// ─────────────────────────────────────────────
class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.weightEntries});

  final List<WeightEntry> weightEntries;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final lineColor = c.isDark ? CF.volt : CF.weight;

    final spots = List<FlSpot>.generate(
      weightEntries.length,
      (i) => FlSpot(i.toDouble(), weightEntries[i].weight),
    );

    final minWeight =
        weightEntries.map((e) => e.weight).reduce((a, b) => a < b ? a : b);
    final maxWeight =
        weightEntries.map((e) => e.weight).reduce((a, b) => a > b ? a : b);

    final minY = (minWeight - 1).floorToDouble();
    final maxY = (maxWeight + 1).ceilToDouble();
    final spanY = (maxY - minY).abs();
    final intervalY = spanY < 0.001 ? 1.0 : spanY / 4;

    return SizedBox(
      height: 220,
      child: Padding(
        padding: const EdgeInsets.only(right: 8, top: 6),
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            minX: 0,
            maxX: (weightEntries.length - 1).toDouble().clamp(1, double.infinity),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: intervalY,
              getDrawingHorizontalLine: (_) => FlLine(
                color: c.border,
                strokeWidth: 1,
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: weightEntries.length > 7
                      ? (weightEntries.length / 5).ceilToDouble()
                      : 1,
                  getTitlesWidget: (value, meta) {
                    final idx = value.round();
                    if (idx < 0 || idx >= weightEntries.length) {
                      return const SizedBox.shrink();
                    }
                    final date = weightEntries[idx].date;
                    final label = weightEntries.length <= 7
                        ? DateFormat('E').format(date).toUpperCase()
                        : DateFormat('d/M').format(date);
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        label,
                        style: CFType.number(
                          12,
                          color: c.textMuted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: intervalY,
                  getTitlesWidget: (value, meta) => Text(
                    value.toStringAsFixed(1),
                    style: CFType.number(
                      12,
                      color: c.textMuted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => c.surfaceHigh,
                getTooltipItems: (touchedSpots) => touchedSpots
                    .map(
                      (s) => LineTooltipItem(
                        '${s.y.toStringAsFixed(1)} kg',
                        CFType.number(16, color: c.text),
                      ),
                    )
                    .toList(),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: lineColor,
                barWidth: 3,
                curveSmoothness: 0.22,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (spot, percent, barData, index) =>
                      FlDotCirclePainter(
                    radius: 3.5,
                    color: lineColor,
                    strokeWidth: 2,
                    strokeColor: c.surface,
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      lineColor.withValues(alpha: 0.22),
                      lineColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 220),
        ),
      ),
    );
  }
}

class _RangePill extends StatelessWidget {
  const _RangePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? CF.volt : Colors.transparent,
          borderRadius: BorderRadius.circular(CF.rPill),
        ),
        child: Text(
          label,
          style: CFType.label(
            color: selected ? CF.onVolt : c.textMuted,
            size: 10,
            weight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  C. Goal Progress Card
// ─────────────────────────────────────────────
class _GoalProgressCard extends StatelessWidget {
  const _GoalProgressCard({
    required this.currentWeight,
    required this.startWeight,
    required this.goalWeight,
    required this.goalProgress,
  });

  final double currentWeight;
  final double startWeight;
  final double goalWeight;
  final double goalProgress;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CFLabel('GOAL PROGRESS'),
              const Spacer(),
              CFTag(
                '${goalProgress.toStringAsFixed(0)}% COMPLETE',
                color: CF.volt,
                textColor: CF.onVolt,
              ),
            ],
          ),
          const SizedBox(height: 14),
          CFBar(
            value: (goalProgress / 100).clamp(0.0, 1.0),
            color: CF.volt,
            height: 10,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CFStat(
                label: 'START',
                value: startWeight.toStringAsFixed(1),
                unit: 'kg',
                size: 22,
              ),
              CFStat(
                label: 'CURRENT',
                value: currentWeight.toStringAsFixed(1),
                unit: 'kg',
                color: c.accentText,
                size: 24,
                crossAxisAlignment: CrossAxisAlignment.center,
              ),
              CFStat(
                label: 'GOAL',
                value: goalWeight.toStringAsFixed(1),
                unit: 'kg',
                size: 22,
                crossAxisAlignment: CrossAxisAlignment.end,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  D. Flat Entry History Card
// ─────────────────────────────────────────────
class _WeightHistoryCard extends StatelessWidget {
  const _WeightHistoryCard({required this.entries});

  final List<WeightEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            Builder(
              builder: (context) {
                final entry = entries[i];
                final prev = i + 1 < entries.length ? entries[i + 1] : null;
                final diff = prev != null ? entry.weight - prev.weight : 0;
                final diffStr = prev == null || diff == 0
                    ? '—'
                    : '${diff > 0 ? '+' : '-'}${diff.abs().toStringAsFixed(1)} kg';
                final diffColor = prev == null || diff == 0
                    ? c.textMuted
                    : (diff < 0 ? CF.success : CF.warning);

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const CFIconBadge(
                        icon: Icons.monitor_weight_rounded,
                        color: CF.weight,
                        size: 38,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat('EEE, MMM d').format(entry.date),
                              style: CFType.title(14.5, color: c.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormat('yyyy').format(entry.date),
                              style: CFType.body(12, color: c.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                entry.weight.toStringAsFixed(1),
                                style: CFType.number(24, color: c.text),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'kg',
                                style: CFType.body(12, color: c.textMuted),
                              ),
                            ],
                          ),
                          Text(
                            diffStr,
                            style: CFType.body(
                              11,
                              color: diffColor,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            if (i != entries.length - 1)
              Divider(height: 1, thickness: 1, color: c.borderSubtle),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  E. Milestone Card
// ─────────────────────────────────────────────
class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.reached,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String statusLabel;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(14),
      borderColor: reached ? CF.volt : c.border,
      child: Row(
        children: [
          CFIconBadge(
            icon: icon,
            color: reached ? CF.volt : iconColor,
            solid: reached,
            size: 42,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CFType.title(15, color: c.text),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: CFType.body(12.5, color: c.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CFTag(
            statusLabel,
            color: reached ? CF.volt : c.surfaceAlt,
            textColor: reached ? CF.onVolt : c.textMuted,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  F. BMI Summary Card
// ─────────────────────────────────────────────
class _BmiSummaryCard extends StatelessWidget {
  const _BmiSummaryCard({
    required this.currentWeight,
    required this.heightCm,
  });

  final double currentWeight;
  final double heightCm;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final double bmi;
    final double idealMin;
    final double idealMax;
    final String categoryLabel;

    if (currentWeight > 0 && heightCm > 0) {
      final result = BmiCalculator.calculate(
        weightKg: currentWeight,
        heightCm: heightCm,
      );
      bmi = result.bmi;
      idealMin = result.healthyWeightMinKg;
      idealMax = result.healthyWeightMaxKg;
      categoryLabel = result.category.label;
    } else {
      bmi = 0;
      idealMin = 0;
      idealMax = 0;
      categoryLabel = '—';
    }

    final idealRange = idealMax > 0
        ? '${idealMin.toStringAsFixed(0)}–${idealMax.toStringAsFixed(0)} kg'
        : '— —';

    return CFCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const CFIconBadge(
            icon: Icons.speed_rounded,
            color: CF.volt,
            size: 44,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CFLabel('CURRENT BMI', color: c.accentText),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      bmi.toStringAsFixed(1),
                      style: CFType.number(30, color: c.text),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        categoryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.body(13, color: c.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const CFLabel('IDEAL RANGE'),
              const SizedBox(height: 6),
              Text(
                idealRange,
                style: CFType.number(22, color: c.text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Weight Entry Bottom Sheet
// ─────────────────────────────────────────────
class WeightEntryBottomSheet extends StatefulWidget {
  const WeightEntryBottomSheet({
    required this.onWeightAdded,
    required this.currentWeight,
    super.key,
  });

  final Function(double, DateTime) onWeightAdded;
  final double currentWeight;

  @override
  State<WeightEntryBottomSheet> createState() => _WeightEntryBottomSheetState();
}

class _WeightEntryBottomSheetState extends State<WeightEntryBottomSheet> {
  late TextEditingController _weightController;
  DateTime selectedDate = DateTime.now();
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: widget.currentWeight.toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final weight = double.tryParse(_weightController.text);
    if (weight == null || weight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid weight'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => isLoading = true);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        widget.onWeightAdded(weight, selectedDate);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: c.border)),
        ),
        padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CFSheetHandle(),

            // ── Header ──
            Row(
              children: [
                Expanded(
                  child: Text(
                    'LOG WEIGHT',
                    style: CFType.display(24, color: c.text),
                  ),
                ),
                CFIconButton(
                  icon: Icons.close_rounded,
                  size: 38,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── Date Selector ──
            const CFLabel('DATE'),
            const SizedBox(height: 8),
            CFPressable(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  setState(() => selectedDate = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: c.accentText,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      DateFormat('MMM dd, yyyy').format(selectedDate),
                      style: CFType.title(15, color: c.text),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: c.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ── Weight Input ──
            const CFLabel('WEIGHT (KG)'),
            const SizedBox(height: 8),
            TextField(
              controller: _weightController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: CFType.number(28, color: c.text),
              decoration: InputDecoration(
                filled: true,
                fillColor: c.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: CF.volt, width: 1.8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                hintText: 'Enter weight',
                hintStyle: CFType.body(14, color: c.textFaint),
                suffixText: 'kg',
                suffixStyle: CFType.title(15, color: c.textMuted),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),

            // ── Action Buttons ──
            Row(
              children: [
                Expanded(
                  child: CFButton(
                    label: 'CANCEL',
                    variant: CFButtonVariant.outline,
                    height: 52,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CFButton(
                    label: 'SAVE',
                    height: 52,
                    loading: isLoading,
                    onPressed: isLoading ? null : _handleSave,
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
