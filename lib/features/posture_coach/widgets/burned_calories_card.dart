import 'package:flutter/material.dart';

import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../services/calories_calculator.dart';

class BurnedCaloriesCard extends StatefulWidget {
  const BurnedCaloriesCard({
    super.key,
    this.burnedCalories,
    this.sessions,
  });

  final int? burnedCalories;
  final List<Map<String, dynamic>>? sessions;

  @override
  State<BurnedCaloriesCard> createState() => _BurnedCaloriesCardState();
}

class _BurnedCaloriesCardState extends State<BurnedCaloriesCard> {
  double _totalBurned = 0;
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _totalBurned = (widget.burnedCalories ?? 0).toDouble();
    _sessions = widget.sessions ?? [];
    if (widget.burnedCalories != null || widget.sessions != null) {
      _loading = false;
    }
    HomeDataRefreshNotifier.instance.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(covariant BurnedCaloriesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burnedCalories != oldWidget.burnedCalories &&
        widget.burnedCalories != null) {
      _totalBurned = widget.burnedCalories!.toDouble();
    }
    if (widget.sessions != oldWidget.sessions && widget.sessions != null) {
      _sessions = widget.sessions!;
    }
  }

  @override
  void dispose() {
    HomeDataRefreshNotifier.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait<Object>([
      CaloriesCalculator.fetchTodayBurned(),
      CaloriesCalculator.fetchTodaySessions(),
    ]);
    final total = results[0] as double;
    final sessions = results[1] as List<Map<String, dynamic>>;
    if (mounted) {
      setState(() {
        _totalBurned = total;
        _sessions = sessions;
        _loading = false;
      });
    }
  }

  IconData _exerciseIcon(String name) {
    switch (name) {
      case 'Plank':
        return Icons.bolt_rounded;
      case 'Deadlift':
        return Icons.local_fire_department_rounded;
      case 'Push-up':
      case 'Pull-up':
      case 'Sit-up':
        return Icons.accessibility_new_rounded;
      default:
        return Icons.fitness_center_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    if (_loading) {
      return const CFCard(
        padding: EdgeInsets.symmetric(vertical: 26),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              color: CF.burn,
              strokeWidth: 2.4,
            ),
          ),
        ),
      );
    }

    return CFCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Header row (always visible)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _sessions.isEmpty
                ? null
                : () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const CFIconBadge(
                    icon: Icons.local_fire_department_rounded,
                    color: CF.burn,
                    size: 44,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const CFLabel('BURNED TODAY', size: 10),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '${_totalBurned.round()}',
                              style: CFType.number(30, color: c.text),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'kcal',
                              style: CFType.title(
                                13,
                                color: c.textMuted,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_sessions.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: CF.burn.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(CF.rPill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_sessions.length} ${_sessions.length == 1 ? 'SESSION' : 'SESSIONS'}',
                            style: CFType.label(
                              color: CF.burn,
                              size: 9.5,
                              weight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            _expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: CF.burn,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Expanded: per-exercise breakdown
          if (_expanded && _sessions.isNotEmpty) ...[
            Divider(height: 1, color: c.borderSubtle),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              itemCount: _sessions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final s = _sessions[i];
                final name = (s['exercise_name'] as String?) ?? 'Workout';
                final kcal = ((s['calories_burned'] as num?) ?? 0).round();
                final sets = (s['sets_completed'] as num?)?.toInt() ?? 0;
                final reps = (s['reps_completed'] as num?)?.toInt() ?? 0;
                final dur = (s['duration_seconds'] as num?)?.toInt() ?? 0;

                return Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: c.tile(radius: 11),
                      child: Icon(
                        _exerciseIcon(name),
                        size: 18,
                        color: CF.burn,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CFType.title(
                              14,
                              color: c.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            name == 'Plank'
                                ? '${dur}s hold'
                                : '$sets sets × $reps reps',
                            style: CFType.body(12, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: CF.burn.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$kcal kcal',
                        style: CFType.title(
                          12,
                          color: CF.burn,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],

          // Empty state
          if (_sessions.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: c.tile(radius: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.fitness_center_rounded,
                      size: 15,
                      color: c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No workouts today — start one in AI Posture Coach',
                        style: CFType.body(12, color: c.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
