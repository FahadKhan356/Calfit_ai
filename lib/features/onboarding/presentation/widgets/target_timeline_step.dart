import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_colors.dart';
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
        _targetWeightKg = _computeDefaultTargetWeight(_currentWeightKg, _goalType);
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now.add(const Duration(days: 60)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(AppColors.authPurple),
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
    final diff = (_targetWeightKg - _currentWeightKg).abs();
    final isLoss = _targetWeightKg < _currentWeightKg;
    final isSame = diff < 0.1;
    final pace = _weeklyPaceKg ?? 0.5;
    final estimatedWeeks = pace > 0 ? (diff / pace).ceil() : 0;
    final estimatedTargetDate = DateTime.now().add(Duration(days: estimatedWeeks * 7));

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
              const _FieldLabel('Target Weight'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(AppColors.authPurple).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Current: ${_currentWeightKg.toStringAsFixed(1)} kg',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(AppColors.authPurple),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _SliderField(
            value: _targetWeightKg,
            min: 35,
            max: 180,
            unit: 'kg',
            onChanged: (v) => setState(() => _targetWeightKg = v),
          ),
          const SizedBox(height: 20),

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

          const _FieldLabel('Weekly Pace'),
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
                    value: '${paceOption.toStringAsFixed(2)} kg/wk',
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

          const _FieldLabel('Target Date (optional)'),
          GestureDetector(
            onTap: _pickDate,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(AppColors.authPurple),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _targetDate == null
                          ? 'Pick a date (optional)'
                          : '${_targetDate!.day}/${_targetDate!.month}/${_targetDate!.year}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _targetDate == null
                            ? const Color(0xFF8A8A9A)
                            : const Color(0xFF14142B),
                      ),
                    ),
                  ),
                  if (_targetDate != null)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _targetDate = null);
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFF8A8A9A),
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
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    if (isSame) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF0EA5E9).withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF0EA5E9).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.balance_rounded,
              color: Color(0xFF0EA5E9),
              size: 26,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Maintenance Target',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Maintaining current weight at ${currentWeight.toStringAsFixed(1)} kg. Nutrition calibrated to support your daily energy output.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final dateStr = '${_months[estimatedDate.month - 1]} ${estimatedDate.day}, ${estimatedDate.year}';
    final months = (estimatedWeeks / 4.3).toStringAsFixed(1);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(AppColors.authPurple).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(AppColors.authPurple).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isLoss ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                color: const Color(AppColors.authPurple),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Plan: ${diff.toStringAsFixed(1)} kg ${isLoss ? 'reduction' : 'gain'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: Color(AppColors.authPurple),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StatItem(
                label: 'Timeline',
                value: '~$estimatedWeeks weeks',
                sub: '($months mos)',
              ),
              _StatItem(
                label: hasCustomDate ? 'Target Goal' : 'Est. Target',
                value: dateStr,
                sub: 'at ${pace.toStringAsFixed(2)} kg/wk',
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
  Widget build(BuildContext context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFF8A8A9A),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Color(0xFF14142B),
          ),
        ),
        Text(
          sub,
          style: const TextStyle(
            fontSize: 10.5,
            color: Color(0xFF8A8A9A),
          ),
        ),
      ],
    );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF14142B),
        ),
      ),
    );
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
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${value.toStringAsFixed(0)} $unit',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF14142B),
                ),
              ),
              Text(
                '${min.toStringAsFixed(0)}-$max',
                style: const TextStyle(fontSize: 12, color: Color(0xFF8A8A9A)),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(AppColors.authPurple),
              inactiveTrackColor:
                  const Color(AppColors.authPurple).withValues(alpha: 0.15),
              thumbColor: const Color(AppColors.authPurple),
              overlayColor:
                  const Color(AppColors.authPurple).withValues(alpha: 0.12),
              trackHeight: 4,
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
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [
                    Color(AppColors.authPurple),
                    Color(AppColors.authPurpleLight),
                  ],
                )
              : null,
          color: isSelected
              ? const Color(AppColors.authPurple)
              : Colors.white.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(AppColors.authPurple)
                : Colors.white.withValues(alpha: 0.8),
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : const Color(0xFF14142B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.9)
                    : const Color(0xFF8A8A9A),
              ),
            ),
          ],
        ),
      ),
    );
}
