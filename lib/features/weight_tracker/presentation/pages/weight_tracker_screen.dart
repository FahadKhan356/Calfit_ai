import 'package:fitfuel_ai/core/constants/app_colors.dart';
import 'package:fitfuel_ai/core/di/service_locator.dart';
import 'package:fitfuel_ai/core/domain/entities/user_profile_entity.dart';
import 'package:fitfuel_ai/core/domain/entities/weight_entry_entity.dart';
import 'package:fitfuel_ai/core/domain/repositories/weight_repository.dart';
import 'package:fitfuel_ai/core/domain/usecases/all_usecases.dart';
import 'package:fitfuel_ai/core/services/home_data_refresh_notifier.dart';
import 'package:fitfuel_ai/core/utils/bmi_calculator.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitfuel_ai/shared/theme/app_theme.dart';

bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
Color _surface(BuildContext context) => _isDark(context) ? AppDarkColors.surface : Colors.white;
Color _purpleSoft(BuildContext context) => _isDark(context) ? AppDarkColors.surfaceAlt : const Color(0xFFF0EDFF);
Color _textPrimary(BuildContext context) => _isDark(context) ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
Color _textSecondary(BuildContext context) => _isDark(context) ? AppDarkColors.textSecondary : const Color(0xFF706D7B);
Color _border(BuildContext context) => _isDark(context) ? AppDarkColors.border : const Color(0xFFE8E4EF);
const _purple = Color(AppColors.authPurple);
const _mint = Color(0xFF20C78B);

double _clamp01(double v) => v.clamp(0.0, 1.0);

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

class _WeightTrackerScreenState extends State<WeightTrackerScreen>
    with TickerProviderStateMixin {
  late final AnimationController _mainCtrl;
  late final AnimationController _pulseCtrl;
  bool isWeekly = true;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? AppDarkColors.background : const Color(0xFFF7F6FB);
  Color get _textPrimary => _isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
  Color get _textSecondary => _isDark ? AppDarkColors.textSecondary : const Color(0xFF706D7B);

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

  /// Whether the first fetch from the DB is still in flight. While true we show
  /// a loading spinner so the screen never flashes stale demo/profile values
  /// before the real data arrives (the flicker the user reported).
  bool _loading = true;

  /// Whether this profile is on a gain goal (goal weight > start weight) or a
  /// loss goal (goal below start). Works for both muscle_gain and weight_loss.
  bool get _isGainGoal => goalWeight > currentWeight;

  /// Progress toward the goal as a percentage (direction-aware). Handles both
  /// losing weight (start > goal) and gaining (start < goal).
  double get goalProgress {
    final span = (goalWeight - startWeight).abs();
    if (span <= 0) return 0;
    final currentProgress =
        _isGainGoal
            ? (currentWeight - startWeight) / span
            : (startWeight - currentWeight) / span;
    return (currentProgress * 100).clamp(0.0, 100.0);
  }

  /// Total kg between start and goal (always positive). Used for milestones.
  double get _totalSpan => (startWeight - goalWeight).abs();

  /// How much weight the user has already moved toward their goal (always >= 0).
  double get _done {
    final done = _isGainGoal
        ? (currentWeight - startWeight)
        : (startWeight - currentWeight);
    return done < 0 ? 0 : done;
  }

  /// How much is left until the goal (>= 0, 0 once reached). Direction-aware.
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
    if (delta == 0) return 'No net change yet';
    return _isGainGoal ? '$unit kg gained so far' : '$unit kg lost so far';
  }

  /// Difference between the latest logged weight and the previous one (used for
  /// the header badge). Positive = gained, negative = lost.
  double get _deltaSinceLastKg {
    final source = _loadedRealData ? _realEntries : weightEntries;
    if (source.length < 2) return 0;
    final sorted = [...source]..sort((a, b) => a.date.compareTo(b.date));
    return sorted.last.weight - sorted[sorted.length - 2].weight;
  }

  // Real profile height (cm) used to compute the live BMI card. Falls back to
  // 175 cm when the profile hasn't loaded yet.
  double _heightCm = 175;

  @override
  void initState() {
    super.initState();
    // 0ms instant warm restore from static cache
    if (_cachedCurrentWeight != null) {
      currentWeight = _cachedCurrentWeight!;
      if (_cachedStartWeight != null) startWeight = _cachedStartWeight!;
      if (_cachedGoalWeight != null) goalWeight = _cachedGoalWeight!;
      if (_cachedHeightCm != null) _heightCm = _cachedHeightCm!;
      if (_cachedEntries != null && _cachedEntries!.isNotEmpty) {
        _realEntries = _cachedEntries!;
        weightEntries = _cachedEntries!;
        _loadedRealData = true;
      }
      _loading = false;
    }

    _mainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
    _loadData();
  }

  Future<void> _loadData() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    // Load profile + weight history in PARALLEL so the screen transitions
    // directly from the loading spinner to the final real data in one setState —
    // never through intermediate profile-only values that cause a flicker.
    UserProfileEntity? profile;
    var history = const <WeightEntryEntity>[];
    try {
      final results = await Future.wait<Object?>([
        sl<LoadUserProfileUseCase>().call(userId),
        sl<WeightRepository>().getWeightHistory(userId),
      ]);
      profile = results[0] as UserProfileEntity?;
      history = (results[1] as List<WeightEntryEntity>?) ?? const [];
    } catch (e) {
      debugPrint('WeightTracker _loadData error: $e');
    }

    if (!mounted) return;

    setState(() {
      final real = history
          .map((e) => WeightEntry(date: e.date, weight: e.weightKg))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      // Profile-derived starting/goal values.
      final effectiveCurrent =
          profile?.currentWeightKg ?? profile?.weightKg;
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
        // Real history wins: latest point is the current weight, first is start.
        currentWeight = effectiveCurrent ?? real.last.weight;
        if (profile?.weightKg == null || profile!.weightKg! <= 0) {
          startWeight = real.first.weight;
        }
        _realEntries = real;
        _loadedRealData = true;
        weightEntries = real;
      } else {
        // No history: single synthetic point from current weight so the chart
        // renders, and current weight comes from the profile.
        currentWeight = effectiveCurrent ?? currentWeight;
        _realEntries = [
          WeightEntry(date: DateTime.now(), weight: currentWeight)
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

  /// Entries shown in the chart: real data when available, otherwise the demo
  /// list. Applies the active Week/Month range; always returns ≥2 points so the
  /// chart never crashes for a brand-new user.
  List<WeightEntry> get _visibleEntries {
    final source = _loadedRealData ? _realEntries : weightEntries;
    if (source.isEmpty) {
      // Synthetic single point so the LineChart still renders a stable dot.
      return [WeightEntry(date: DateTime.now(), weight: currentWeight)];
    }
    final cutoff = DateTime.now().subtract(Duration(days: isWeekly ? 6 : 29));
    final filtered =
        source.where((e) => !e.date.isBefore(cutoff)).toList();
    final eligible = filtered.length >= 2 ? filtered : source;
    if (eligible.length == 1) {
      return [eligible.first, eligible.first];
    }
    return eligible;
  }

  @override
  void dispose() {
    _mainCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ─── Weight Entry Dialog ───
  void _showWeightEntryDialog() {
    showModalBottomSheet(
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
      // Keep only last 7 days of demo data (real data keeps its own history).
      if (weightEntries.length > 7) {
        weightEntries.removeAt(0);
      }
    });
    Navigator.pop(context);
    _persistEntry(weight, date);
  }

  /// Saves a newly-logged weight to the backend, then refreshes the real chart
  /// so the whole screen reflects the persisted data. Fails silently offline.
  Future<void> _persistEntry(double weight, DateTime date) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      await sl<WeightRepository>().addWeightEntry(
        userId,
        date,
        weight,
        _heightCm,
        null, // bodyFat
        null, // notes
      );
      // The add already synced `user_profiles.weight_kg` and recomputed the
      // nutrition goals server-side. Ping every mounted dashboard (home,
      // calendar) so the updated weight + fresh calorie targets appear
      // everywhere immediately, not just on the next cold open.
      HomeDataRefreshNotifier.instance.refresh();
      await _loadData();
    } catch (e) {
      debugPrint('WeightTracker _persistEntry error: $e');
      // Non-fatal — the local UI already updated.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: _bg,
      floatingActionButton: _WeightFab(
        mainCtrl: _mainCtrl,
        onAddWeight: _showWeightEntryDialog,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Row(
                children: [
                  _IconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Weight Tracking',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: _isDark ? AppDarkColors.border : const Color(0xFFECE9F4),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: _purple))
                  : ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  // ── A. Top Weight Display (latest + real delta) ──
                  _WeightHeader(
                    mainCtrl: _mainCtrl,
                    currentWeight: currentWeight,
                    deltaKg: _deltaSinceLastKg,
                  ),
                  const SizedBox(height: 16),
                  // ── B. Weight Trend Chart ──
                  _CardShell(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Weight Trend',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: _textPrimary,
                                  ),
                            ),
                            const Spacer(),
                            _SegmentPill(
                              label: 'WEEK',
                              selected: isWeekly,
                              mainCtrl: _mainCtrl,
                              onTap: () => setState(() => isWeekly = true),
                            ),
                            const SizedBox(width: 8),
                            _SegmentPill(
                              label: 'MONTH',
                              selected: !isWeekly,
                              mainCtrl: _mainCtrl,
                              onTap: () => setState(() => isWeekly = false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isWeekly ? 'Last 7 days' : 'Last 30 days',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _WeightChart(mainCtrl: _mainCtrl, weightEntries: _visibleEntries),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── C. Goal Progress ──
                  _GoalProgressCard(
                    mainCtrl: _mainCtrl,
                    currentWeight: currentWeight,
                    startWeight: startWeight,
                    goalWeight: goalWeight,
                    goalProgress: goalProgress,
                  ),
                  const SizedBox(height: 16),
                  // ── D. Milestones ──
                  Row(
                    children: [
                      Text(
                        'Milestones',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                      ),
                      const Spacer(),
                      Text(
                        'View All',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _purple,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _MilestoneCard(
                    mainCtrl: _mainCtrl,
                    index: 0,
                    icon: Icons.emoji_events_outlined,
                    iconBg: const Color(0xFFE9F3FF),
                    iconColor: const Color(0xFF4A6FFF),
                    title: _isGainGoal ? 'Gained 5kg First' : 'First 5kg Lost',
                    subtitle: _movementLabel == 'No net change yet'
                        ? 'Keep going to reach your first milestone'
                        : _movementLabel,
                    dateLabel: 'IN PROGRESS',
                    highlighted: _reached(5),
                  ),
                  const SizedBox(height: 12),
                  _MilestoneCard(
                    mainCtrl: _mainCtrl,
                    index: 1,
                    icon: Icons.adjust_outlined,
                    iconBg: const Color(0xFFF1F0F7),
                    iconColor: const Color(0xFF8A8A96),
                    title: 'Halfway Point',
                    subtitle: _remainingToGoal > 0
                        ? '${_done.toStringAsFixed(1)}kg done, ${_remainingToGoal.toStringAsFixed(1)}kg to go'
                        : 'You have reached your goal weight',
                    dateLabel: _done >= _totalSpan / 2
                        ? 'REACHED'
                        : 'IN PROGRESS',
                  ),
                  const SizedBox(height: 12),
                  _MilestoneCard(
                    mainCtrl: _mainCtrl,
                    index: 2,
                    icon: Icons.auto_awesome_rounded,
                    iconBg: const Color(0xFFF1ECFF),
                    iconColor: const Color(0xFF5B4EE8),
                    title: 'Going Strong',
                    subtitle: 'Workout streak active — keep logging daily',
                    dateLabel: 'TODAY',
                  ),
                  const SizedBox(height: 12),
                  // ── E. BMI Card ──
                  _BmiCard(
                    mainCtrl: _mainCtrl,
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

// ─────────────────────────────────────────────
//  A. Weight Header – Numeric roll-up + badge slide
// ─────────────────────────────────────────────
class _WeightHeader extends StatelessWidget {

  const _WeightHeader({
    required this.mainCtrl,
    required this.currentWeight,
    required this.deltaKg,
  });
  final Animation<double> mainCtrl;
  final double currentWeight;
  final double deltaKg;

  @override
  Widget build(BuildContext context) {
    final isLoss = deltaKg < 0;
    final isGain = deltaKg > 0;
    final deltaAbs = deltaKg.abs();
    final color = isGain ? const Color(0xFFF59E0B) : _mint;
    final icon = isGain
        ? Icons.trending_up_rounded
        : isLoss
            ? Icons.trending_down_rounded
            : Icons.trending_flat_rounded;
    final label = deltaKg == 0
        ? 'No change since last log'
        : '${isLoss ? '-' : '+'}${deltaAbs.toStringAsFixed(1)}kg since last log';

    // The headline weight renders its real value immediately — the old
    // count-up multiplier (`currentWeight * t`) meant a partial number was on
    // screen while the controller ran. With it gone the surrounding
    // AnimatedBuilder was dead weight, so this subtree no longer rebuilds on
    // every animation tick either.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: currentWeight.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary(context),
                      height: 1,
                    ),
                  ),
                  TextSpan(
                    text: ' kg',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Badge slide & fade
        AnimatedBuilder(
          animation: mainCtrl,
          builder: (context, child) {
            final badgeT = _clamp01(CurvedAnimation(
              parent: mainCtrl,
              curve: const Interval(0.06, 0.24, curve: Curves.easeOutCubic),
            ).value);
            return Transform.translate(
              offset: Offset(-15 * (1 - badgeT), 0),
              child: Opacity(
                opacity: badgeT,
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  B. Weight Trend Chart – Path tracing + area fade
// ─────────────────────────────────────────────
class _WeightChart extends StatelessWidget {

  const _WeightChart({
    required this.mainCtrl,
    required this.weightEntries,
  });
  final Animation<double> mainCtrl;
  final List<WeightEntry> weightEntries;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final revealT = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.10, 0.50, curve: Curves.easeInOutCubic),
        ).value);
        final areaT = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.40, 0.60),
        ).value);

        final animatedMaxX = 0.0 + (revealT * (weightEntries.length - 1).toDouble());

        // Convert weight entries to chart spots
        final spots = List<FlSpot>.generate(
          weightEntries.length,
          (i) => FlSpot(i.toDouble(), weightEntries[i].weight),
        );

        final minWeight = weightEntries.map((e) => e.weight).reduce((a, b) => a < b ? a : b);
        final maxWeight = weightEntries.map((e) => e.weight).reduce((a, b) => a > b ? a : b);

        return SizedBox(
          height: 240,
          child: Padding(
            padding: const EdgeInsets.only(right: 8, top: 6),
            child: LineChart(
              LineChartData(
                minY: (minWeight - 1).floorToDouble(),
                maxY: (maxWeight + 1).ceilToDouble(),
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                        if (value < 0 || value >= weightEntries.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            labels[value.toInt() % 7],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _textSecondary(context),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      interval: (maxWeight - minWeight).abs() < 0.001
                          ? 1.0
                          : (maxWeight - minWeight) / 4,
                      getTitlesWidget: (value, meta) => Text(
                          value.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary(context),
                          ),
                        ),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: _purple,
                    barWidth: 3,
                    curveSmoothness: 0.22,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                          radius: 3,
                          color: _purple,
                          strokeWidth: 2,
                          strokeColor: Colors.white,
                        ),
                    ),
                    belowBarData: BarAreaData(
                      show: areaT > 0,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xAA7C63FF).withValues(alpha: areaT),
                          const Color(0x22FFFFFF).withValues(alpha: areaT * 0.2),
                        ],
                      ),
                    ),
                  ),
                ],
                minX: 0,
                maxX: animatedMaxX.clamp(0.5, (weightEntries.length - 1).toDouble()),
              ),
              duration: const Duration(milliseconds: 1),
            ),
          ),
        );
      },
    );
}

// ─────────────────────────────────────────────
//  C. Goal Progress Card
// ─────────────────────────────────────────────
class _GoalProgressCard extends StatelessWidget {

  const _GoalProgressCard({
    required this.mainCtrl,
    required this.currentWeight,
    required this.startWeight,
    required this.goalWeight,
    required this.goalProgress,
  });
  final Animation<double> mainCtrl;
  final double currentWeight;
  final double startWeight;
  final double goalWeight;
  final double goalProgress;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final t = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.30, 0.50, curve: Curves.easeOutCubic),
        ).value);
        return Transform.translate(
          offset: Offset(0, 24 * (1 - t)),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: _CardShell(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Goal Progress',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary(context),
                      ),
                ),
                const Spacer(),
                _ProgressBadge(
                  mainCtrl: mainCtrl,
                  text: '${goalProgress.toStringAsFixed(0)}% Complete',
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Progress bar fill
            AnimatedBuilder(
              animation: mainCtrl,
              builder: (context, child) {
                final barT = _clamp01(CurvedAnimation(
                  parent: mainCtrl,
                  curve: const Interval(0.30, 0.56, curve: Curves.easeInOutQuart),
                ).value);
                final clampedProgress = (goalProgress / 100).clamp(0.0, 1.0);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: clampedProgress * barT,
                    backgroundColor: const Color(0xFFE7E3EF),
                    valueColor: const AlwaysStoppedAnimation<Color>(_purple),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            // Target numbers — real values, no count-up multiplier so the
            // figures are already correct the instant the card appears.
            AnimatedBuilder(
              animation: mainCtrl,
              builder: (context, child) {
                final reveal = _clamp01(CurvedAnimation(
                  parent: mainCtrl,
                  curve: const Interval(0.34, 0.60, curve: Curves.easeOutCubic),
                ).value);
                return Opacity(
                  opacity: reveal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _MiniStat(
                        label: 'START',
                        value: '${startWeight.round()}kg',
                        valueSize: 16,
                      ),
                      _MiniStat(
                        label: 'CURRENT',
                        value: '${currentWeight.toStringAsFixed(1)}kg',
                        valueSize: 18,
                        accent: _purple,
                      ),
                      _MiniStat(
                        label: 'GOAL',
                        value: '${goalWeight.round()}kg',
                        valueSize: 16,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
}

// ─────────────────────────────────────────────
//  D. Milestone Card – Staggered entry + icon pulse
// ─────────────────────────────────────────────
class _MilestoneCard extends StatelessWidget {

  const _MilestoneCard({
    required this.mainCtrl,
    required this.index,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    this.highlighted = false,
  });
  final Animation<double> mainCtrl;
  final int index;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String dateLabel;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final stagger = 0.44 + (index * 0.08);

    return AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final t = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: Interval(stagger, stagger + 0.20, curve: Curves.easeOutCubic),
        ).value);
        return Transform.translate(
          offset: Offset(0, 25 * (1 - t)),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: _CardShell(
        child: Container(
          decoration: BoxDecoration(
            color: highlighted
                ? (_isDark(context) ? AppDarkColors.surfaceAlt : const Color(0xFFF3F9FF))
                : _surface(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: AnimatedBuilder(
              animation: mainCtrl,
              builder: (context, child) {
                final iconT = _clamp01(CurvedAnimation(
                  parent: mainCtrl,
                  curve: Interval(stagger + 0.04, stagger + 0.16, curve: Curves.elasticOut),
                ).value);
                final iconScale = 0.0 + (iconT * 1.15).clamp(0.0, 1.15);
                return Transform.scale(
                  scale: iconScale > 1.0 ? iconScale - (iconScale - 1.0) * 0.8 : iconScale,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: iconColor, size: 24),
                  ),
                );
              },
            ),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _textPrimary(context),
              ),
            ),
            subtitle: Text(
              '$subtitle\n$dateLabel',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: _textSecondary(context),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFC6C2CF)),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  E. BMI Card – Scale-up + number roll
// ─────────────────────────────────────────────
class _BmiCard extends StatelessWidget {

  const _BmiCard({
    required this.mainCtrl,
    required this.currentWeight,
    required this.heightCm,
  });
  final Animation<double> mainCtrl;
  final double currentWeight;
  final double heightCm;

  @override
  Widget build(BuildContext context) {
    // Live BMI from the real current weight + profile height. Falls back to a
    // safe neutral value when inputs are invalid so the card never breaks.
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
        ? '${idealMin.toStringAsFixed(0)} – ${idealMax.toStringAsFixed(0)} kg'
        : '— —';

    return AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final t = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.60, 0.78, curve: Curves.easeOutCubic),
        ).value);
        return Transform.scale(
          scale: 0.96 + (t * 0.04),
          child: Opacity(
            opacity: t,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF8FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD2EEF9)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _purpleSoft(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.monitor_weight_outlined, color: _purple, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CURRENT BMI',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF27B4D9),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              bmi.toStringAsFixed(1),
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: _textPrimary(context),
                                height: 1,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                categoryLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _textSecondary(context),
                                ),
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
                      Text(
                        'IDEAL RANGE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        idealRange,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  F. FAB – Spring expansion
// ─────────────────────────────────────────────
class _WeightFab extends StatelessWidget {

  const _WeightFab({
    required this.mainCtrl,
    required this.onAddWeight,
  });
  final Animation<double> mainCtrl;
  final VoidCallback onAddWeight;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final t = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.70, 0.90, curve: Curves.elasticOut),
        ).value);
        final scale = 0.0 + (t * 1.0);
        return Transform.scale(
          scale: scale,
          child: FloatingActionButton(
            onPressed: onAddWeight,
            backgroundColor: _purple,
            elevation: 6,
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
          ),
        );
      },
    );
}

// ─────────────────────────────────────────────
//  Shared Widgets
// ─────────────────────────────────────────────

// ─── Weight Entry Bottom Sheet ───
class WeightEntryBottomSheet extends StatefulWidget {

  const WeightEntryBottomSheet({required this.onWeightAdded, required this.currentWeight, super.key,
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
        const SnackBar(content: Text('Please enter a valid weight')),
      );
      return;
    }

    setState(() => isLoading = true);
    // Simulate save with delay
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        widget.onWeightAdded(weight, selectedDate);
      }
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: _surface(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ──
            Row(
              children: [
                Text(
                  'Log Weight',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary(context),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Icon(Icons.close_rounded, color: _textSecondary(context)),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Date Selector ──
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Date',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textSecondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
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
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: _border(context)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today_rounded, size: 18, color: _textSecondary(context)),
                        const SizedBox(width: 10),
                        Text(
                          DateFormat('MMM dd, yyyy').format(selectedDate),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // ── Weight Input ──
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weight (kg)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textSecondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary(context),
                  ),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _border(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _purple, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    hintText: 'Enter weight',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFB0ADB9),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Action Buttons ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _border(context)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _purple,
                      disabledBackgroundColor: _purple.withValues(alpha: 0.5),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Save',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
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

// ─────────────────────────────────────────────
//  Shared Widgets
// ─────────────────────────────────────────────

class _IconButton extends StatelessWidget {
  const _IconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 20,
            color: dark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A),
          ),
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? AppDarkColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? AppDarkColors.border : const Color(0xFFE8E4EF),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.2 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SegmentPill extends StatelessWidget {

  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.mainCtrl,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final Animation<double> mainCtrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.fastOutSlowIn,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (dark ? AppDarkColors.surface : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.2 : 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: selected
                ? (dark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A))
                : (dark ? AppDarkColors.textSecondary : const Color(0xFF706D7B)),
          ),
        ),
      ),
    );
  }
}

class _ProgressBadge extends StatelessWidget {

  const _ProgressBadge({required this.mainCtrl, required this.text});
  final Animation<double> mainCtrl;
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return AnimatedBuilder(
      animation: mainCtrl,
      builder: (context, child) {
        final t = _clamp01(CurvedAnimation(
          parent: mainCtrl,
          curve: const Interval(0.34, 0.48, curve: Curves.elasticOut),
        ).value);
        final scale = 0.85 + (t * 0.15);
        return Transform.scale(
          scale: scale,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: dark ? AppDarkColors.surfaceAlt : const Color(0xFFF0EDFF),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: _purple,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {

  const _MiniStat({
    required this.label,
    required this.value,
    required this.valueSize,
    this.accent,
  });
  final String label;
  final String value;
  final double valueSize;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: dark ? AppDarkColors.textSecondary : const Color(0xFF706D7B),
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: valueSize,
            fontWeight: FontWeight.w800,
            color: accent ?? (dark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A)),
          ),
        ),
      ],
    );
  }
}