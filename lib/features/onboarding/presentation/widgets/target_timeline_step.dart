import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import 'onboarding_step_scaffold.dart';

/// Step 3 — Target & Timeline (target weight, weekly pace, target date).
class TargetTimelineStep extends StatefulWidget {
  const TargetTimelineStep({
    required this.onBack,
    required this.onContinue,
    this.initialData,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<Map<String, dynamic>> onContinue;
  final Map<String, dynamic>? initialData;

  @override
  State<TargetTimelineStep> createState() => _TargetTimelineStepState();
}

class _TargetTimelineStepState extends State<TargetTimelineStep> {
  double _currentWeightKg = 70;
  String _goalType = 'weight_loss';
  late double _targetWeightKg;
  double? _weeklyPaceKg = 0.5;
  DateTime? _targetDate;

  static const _paces = [0.25, 0.5, 0.75, 1.0];

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data != null) {
      final w = data['weight_kg'];
      if (w is num) {
        _currentWeightKg = w.toDouble();
      }
      final g = data['goal_type'];
      if (g is String) {
        _goalType = g;
      }
      final tw = data['target_weight_kg'];
      if (tw is num) {
        _targetWeightKg = tw.toDouble().clamp(35.0, 180.0);
      } else {
        _targetWeightKg =
            _computeDefaultTargetWeight(_currentWeightKg, _goalType);
      }

      final p = data['weekly_pace_kg'];
      if (p is num) {
        _weeklyPaceKg = p.toDouble();
      } else {
        _weeklyPaceKg = _goalType == 'maintenance' ? 0.25 : 0.5;
      }

      final td = data['target_date'];
      if (td is DateTime) {
        _targetDate = td;
      }
    } else {
      _targetWeightKg = 65.0;
    }
  }

  @override
  void didUpdateWidget(covariant TargetTimelineStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.initialData;
    if (data != null && data != oldWidget.initialData) {
      final w = data['weight_kg'];
      if (w is num) {
        _currentWeightKg = w.toDouble();
      }
      final g = data['goal_type'];
      if (g is String) {
        _goalType = g;
      }
      final tw = data['target_weight_kg'];
      if (tw is num) {
        _targetWeightKg = tw.toDouble().clamp(35.0, 180.0);
      }
      final p = data['weekly_pace_kg'];
      if (p is num) {
        _weeklyPaceKg = p.toDouble();
      }
      final td = data['target_date'];
      if (td is DateTime) {
        _targetDate = td;
      }
    }
  }

  double _computeDefaultTargetWeight(double current, String goal) {
    switch (goal) {
      case 'maintenance':
        return current;
      case 'weight_loss':
        return (current - 5.0).clamp(35.0, 180.0);
      case 'muscle_gain':
      case 'weight_gain':
        return (current + 3.0).clamp(35.0, 180.0);
      default:
        return (current - 5.0).clamp(35.0, 180.0);
    }
  }

  void _continue() {
    unawaited(HapticFeedback.lightImpact());
    final pace = _weeklyPaceKg ?? 0.5;
    widget.onContinue({
      'target_weight_kg': _targetWeightKg,
      'weekly_pace_kg': pace,
      if (_targetDate != null) 'target_date': _targetDate,
    });
  }

  Future<void> _pickDate() async {
    unawaited(HapticFeedback.selectionClick());
    final now = DateTime.now();
    final c = context.cf;
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now.add(const Duration(days: 60)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: c.isDark
              ? ColorScheme.dark(
                  primary: CF.volt,
                  onPrimary: CF.onVolt,
                  surface: c.surface,
                  onSurface: c.text,
                )
              : ColorScheme.light(
                  primary: CF.ink,
                  onPrimary: CF.volt,
                  surface: c.surface,
                  onSurface: c.text,
                ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _targetDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final diff = (_targetWeightKg - _currentWeightKg).abs();
    final isLoss = _targetWeightKg < _currentWeightKg;
    final isSame = diff < 0.1;
    final pace = _weeklyPaceKg ?? 0.5;
    final estimatedWeeks = pace > 0 ? (diff / pace).ceil() : 0;
    final estimatedTargetDate =
        DateTime.now().add(Duration(days: estimatedWeeks * 7));

    return OnboardingStepScaffold(
      title: 'Set your target',
      subtitle: 'Define where you want to be and how fast to get there.',
      showBack: true,
      buttonLabel: 'Continue',
      onBack: () {
        HapticFeedback.lightImpact();
        widget.onBack();
      },
      onPrimary: _continue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CFLabel('TARGET WEIGHT'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(CF.rPill),
                  border: Border.all(color: c.border),
                ),
                child: Text(
                  'CURRENT: ${_currentWeightKg.toStringAsFixed(1)} KG',
                  style: CFType.label(
                    color: c.accentText,
                    size: 10,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SliderField(
            value: _targetWeightKg,
            min: 35,
            max: 180,
            unit: 'kg',
            onChanged: (v) => setState(() => _targetWeightKg = v),
          ),
          const SizedBox(height: 16),

          // Dynamic timeline preview card
          _TimelinePreviewCard(
            isSame: isSame,
            isLoss: isLoss,
            currentWeight: _currentWeightKg,
            targetWeight: _targetWeightKg,
            diff: diff,
            pace: pace,
            estimatedWeeks: estimatedWeeks,
            estimatedDate: _targetDate ?? estimatedTargetDate,
            hasCustomDate: _targetDate != null,
          ),
          const SizedBox(height: 20),

          const CFLabel('WEEKLY PACE'),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final paceOption in _paces) ...[
                Expanded(
                  child: _PaceChip(
                    label: paceOption == 0.25
                        ? 'Gentle'
                        : paceOption == 0.5
                            ? 'Moderate'
                            : paceOption == 0.75
                                ? 'Steady'
                                : 'Fast',
                    value: '${paceOption.toStringAsFixed(2)} kg',
                    isSelected: _weeklyPaceKg == paceOption,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _weeklyPaceKg = paceOption);
                    },
                  ),
                ),
                if (paceOption != _paces.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 20),

          const CFLabel('TARGET DATE (OPTIONAL)'),
          const SizedBox(height: 8),
          CFPressable(
            onTap: _pickDate,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(CF.rTile),
                border: Border.all(
                  color: _targetDate != null ? CF.volt : c.border,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    color: c.accentText,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _targetDate == null
                          ? 'Pick a date (optional)'
                          : '${_targetDate!.day}/${_targetDate!.month}/${_targetDate!.year}',
                      style: CFType.body(
                        15,
                        color: _targetDate == null ? c.textFaint : c.text,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_targetDate != null)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _targetDate = null);
                      },
                      child: Icon(
                        Icons.close_rounded,
                        color: c.textMuted,
                        size: 18,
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

class _TimelinePreviewCard extends StatelessWidget {
  const _TimelinePreviewCard({
    required this.isSame,
    required this.isLoss,
    required this.currentWeight,
    required this.targetWeight,
    required this.diff,
    required this.pace,
    required this.estimatedWeeks,
    required this.estimatedDate,
    required this.hasCustomDate,
  });

  final bool isSame;
  final bool isLoss;
  final double currentWeight;
  final double targetWeight;
  final double diff;
  final double pace;
  final int estimatedWeeks;
  final DateTime estimatedDate;
  final bool hasCustomDate;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    if (isSame) {
      return CFCard(
        padding: const EdgeInsets.all(16),
        radius: CF.rTile,
        borderColor: CF.water.withValues(alpha: 0.5),
        child: Row(
          children: [
            const CFIconBadge(
              icon: Icons.balance_rounded,
              color: CF.water,
              size: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MAINTENANCE TARGET',
                    style: CFType.label(color: CF.water, size: 11),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Maintaining at ${currentWeight.toStringAsFixed(1)} kg. Nutrition calibrated to your daily energy output.',
                    style: CFType.body(12.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final dateStr =
        '${_months[estimatedDate.month - 1]} ${estimatedDate.day}, ${estimatedDate.year}';
    final months = (estimatedWeeks / 4.3).toStringAsFixed(1);

    return CFCard(
      padding: const EdgeInsets.all(16),
      radius: CF.rTile,
      borderColor: CF.volt.withValues(alpha: c.isDark ? 0.45 : 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isLoss ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                color: c.accentText,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'PLAN: ${diff.toStringAsFixed(1)} KG ${isLoss ? 'LOSS' : 'GAIN'}',
                style: CFType.label(
                  color: c.accentText,
                  size: 11,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatItem(
                  label: 'TIMELINE',
                  value: '~$estimatedWeeks wks',
                  sub: '$months months',
                ),
              ),
              Container(width: 1, height: 38, color: c.border),
              const SizedBox(width: 14),
              Expanded(
                child: _StatItem(
                  label: hasCustomDate ? 'TARGET DATE' : 'EST. FINISH',
                  value: dateStr,
                  sub: '${pace.toStringAsFixed(2)} kg/wk',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    required this.sub,
  });

  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CFLabel(label, size: 10),
        const SizedBox(height: 3),
        Text(
          value,
          style: CFType.title(15, color: c.text, weight: FontWeight.w800),
        ),
        Text(
          sub,
          style: CFType.body(11.5, color: c.textMuted),
        ),
      ],
    );
  }
}

class _SliderField extends StatelessWidget {
  const _SliderField({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      radius: CF.rTile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value.toStringAsFixed(0),
                    style: CFType.number(44, color: c.text),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: CFType.title(
                      15,
                      color: c.accentText,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                '${min.toStringAsFixed(0)}–${max.toStringAsFixed(0)} $unit',
                style: CFType.label(color: c.textFaint, size: 10),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: CF.volt,
              inactiveTrackColor: c.track,
              thumbColor: CF.volt,
              overlayColor: CF.volt.withValues(alpha: 0.16),
              trackHeight: 5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: (max - min).round(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaceChip extends StatelessWidget {
  const _PaceChip({
    required this.label,
    required this.value,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? CF.volt : c.surface,
          borderRadius: BorderRadius.circular(CF.rTile),
          border: Border.all(
            color: isSelected ? CF.volt : c.border,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CFType.title(
                12,
                color: isSelected ? CF.onVolt : c.text,
                weight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CFType.body(
                10,
                color: isSelected
                    ? CF.onVolt.withValues(alpha: 0.78)
                    : c.textMuted,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
