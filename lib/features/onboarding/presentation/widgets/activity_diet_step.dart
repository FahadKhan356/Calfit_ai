import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import 'onboarding_step_scaffold.dart';

/// Step 4 — Activity Level & Diet Preference.
class ActivityDietStep extends StatefulWidget {
  const ActivityDietStep({
    required this.isSubmitting,
    required this.onBack,
    required this.onSubmit,
    this.initialData,
    super.key,
  });

  final bool isSubmitting;
  final VoidCallback onBack;
  final ValueChanged<Map<String, dynamic>> onSubmit;
  final Map<String, dynamic>? initialData;

  @override
  State<ActivityDietStep> createState() => _ActivityDietStepState();
}

class _ActivityDietStepState extends State<ActivityDietStep> {
  String? _activityLevel;
  String? _dietPreference;
  int _workoutFrequency = 3;

  static const _activities = [
    _ActivityOption(
      id: 'sedentary',
      title: 'Sedentary',
      subtitle: 'Little / no exercise',
      icon: Icons.weekend_rounded,
    ),
    _ActivityOption(
      id: 'lightly_active',
      title: 'Lightly Active',
      subtitle: '1–3 days / week',
      icon: Icons.directions_walk_rounded,
    ),
    _ActivityOption(
      id: 'moderately_active',
      title: 'Moderately Active',
      subtitle: '3–5 days / week',
      icon: Icons.directions_run_rounded,
    ),
    _ActivityOption(
      id: 'very_active',
      title: 'Very Active',
      subtitle: '6–7 days / week',
      icon: Icons.fitness_center_rounded,
    ),
  ];

  static const _diets = [
    _DietOption(
      id: 'balanced',
      title: 'Balanced',
      icon: Icons.restaurant_rounded,
    ),
    _DietOption(
      id: 'high_protein',
      title: 'High Protein',
      icon: Icons.egg_alt_rounded,
    ),
    _DietOption(id: 'keto', title: 'Keto', icon: Icons.av_timer_rounded),
    _DietOption(id: 'vegan', title: 'Vegan', icon: Icons.eco_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data != null) {
      final act = data['activity_level'];
      if (act is String) {
        _activityLevel = act;
      }
      final diet = data['diet_preference'];
      if (diet is String) {
        _dietPreference = diet;
      }
      final wf = data['workout_frequency'];
      if (wf is num) {
        _workoutFrequency = wf.toInt().clamp(0, 7);
      }
    }
    _activityLevel ??= 'lightly_active';
    _dietPreference ??= 'balanced';
  }

  @override
  void didUpdateWidget(covariant ActivityDietStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.initialData;
    if (data != null && data != oldWidget.initialData) {
      final act = data['activity_level'];
      if (act is String) {
        _activityLevel = act;
      }
      final diet = data['diet_preference'];
      if (diet is String) {
        _dietPreference = diet;
      }
      final wf = data['workout_frequency'];
      if (wf is num) {
        _workoutFrequency = wf.toInt().clamp(0, 7);
      }
    }
  }

  void _submit() {
    if (_activityLevel == null || _dietPreference == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select activity level and diet preference.'),
          backgroundColor: CF.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    widget.onSubmit({
      'activity_level': _activityLevel,
      'diet_preference': _dietPreference,
      'workout_frequency': _workoutFrequency,
    });
  }

  @override
  Widget build(BuildContext context) => OnboardingStepScaffold(
        title: 'Activity & Diet',
        subtitle:
            "Fuel your body the right way. We'll tailor your daily targets.",
        showBack: true,
        buttonLabel: 'Calculate & Get Started',
        isSubmitting: widget.isSubmitting,
        onBack: () {
          HapticFeedback.lightImpact();
          widget.onBack();
        },
        onPrimary: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CFLabel('ACTIVITY LEVEL'),
            const SizedBox(height: 10),
            Column(
              children: [
                for (final activity in _activities) ...[
                  _ActivityCard(
                    option: activity,
                    isSelected: _activityLevel == activity.id,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _activityLevel = activity.id);
                    },
                  ),
                  if (activity != _activities.last) const SizedBox(height: 10),
                ],
              ],
            ),
            const SizedBox(height: 24),

            const CFLabel('DIET PREFERENCE'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final diet in _diets)
                  CFChip(
                    label: diet.title,
                    icon: diet.icon,
                    selected: _dietPreference == diet.id,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _dietPreference = diet.id);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),

            const CFLabel('WORKOUT FREQUENCY'),
            const SizedBox(height: 10),
            _StepperField(
              value: _workoutFrequency,
              unit: 'days/wk',
              onDecrement: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _workoutFrequency = (_workoutFrequency - 1).clamp(0, 7),
                );
              },
              onIncrement: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _workoutFrequency = (_workoutFrequency + 1).clamp(0, 7),
                );
              },
            ),
          ],
        ),
      );
}

class _ActivityOption {
  const _ActivityOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final _ActivityOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? (c.isDark
                  ? CF.volt.withValues(alpha: 0.08)
                  : CF.volt.withValues(alpha: 0.16))
              : c.surface,
          borderRadius: BorderRadius.circular(CF.rTile),
          border: Border.all(
            color: isSelected ? CF.volt : c.border,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected ? CF.volt : c.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                option.icon,
                color: isSelected ? CF.onVolt : c.textMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.title,
                    style: CFType.title(
                      15,
                      color: c.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    option.subtitle,
                    style: CFType.body(12.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? CF.volt : Colors.transparent,
                border: Border.all(
                  color: isSelected ? CF.volt : c.border,
                  width: 1.8,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check_rounded, color: CF.onVolt, size: 15)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _DietOption {
  const _DietOption({
    required this.id,
    required this.title,
    required this.icon,
  });

  final String id;
  final String title;
  final IconData icon;
}

class _StepperField extends StatelessWidget {
  const _StepperField({
    required this.value,
    required this.unit,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int value;
  final String unit;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      radius: CF.rTile,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CFPressable(
            onTap: onDecrement,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border),
              ),
              child: Icon(Icons.remove_rounded, color: c.text, size: 22),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$value',
                style: CFType.number(40, color: c.text),
              ),
              const SizedBox(width: 6),
              Text(
                unit,
                style: CFType.title(
                  14,
                  color: c.textMuted,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          CFPressable(
            onTap: onIncrement,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border),
              ),
              child: Icon(Icons.add_rounded, color: c.text, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
