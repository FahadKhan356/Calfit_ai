import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import 'onboarding_step_scaffold.dart';

/// Step 1 — Primary Goal Selection.
class GoalStep extends StatefulWidget {
  const GoalStep({
    required this.onContinue,
    this.initialGoal,
    super.key,
  });

  final ValueChanged<Map<String, dynamic>> onContinue;
  final String? initialGoal;

  @override
  State<GoalStep> createState() => _GoalStepState();
}

class _GoalStepState extends State<GoalStep> {
  String? _selectedGoal;

  @override
  void initState() {
    super.initState();
    _selectedGoal = widget.initialGoal;
  }

  @override
  void didUpdateWidget(covariant GoalStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialGoal != null && widget.initialGoal != _selectedGoal) {
      _selectedGoal = widget.initialGoal;
    }
  }

  static const _goals = [
    _GoalOption(
      id: 'weight_loss',
      title: 'Weight Loss',
      subtitle: 'Burn fat & shed kilos',
      icon: Icons.local_fire_department_rounded,
      color: CF.burn,
    ),
    _GoalOption(
      id: 'muscle_gain',
      title: 'Muscle Gain',
      subtitle: 'Build strength & lean mass',
      icon: Icons.fitness_center_rounded,
      color: CF.volt,
    ),
    _GoalOption(
      id: 'maintenance',
      title: 'Maintain Weight',
      subtitle: 'Stay balanced & healthy',
      icon: Icons.balance_rounded,
      color: CF.water,
    ),
    _GoalOption(
      id: 'weight_gain',
      title: 'Healthy Weight Gain',
      subtitle: 'Add mass with nutrient-dense foods',
      icon: Icons.trending_up_rounded,
      color: CF.success,
    ),
  ];

  void _continue() {
    if (_selectedGoal == null) {
      _showValidation();
      return;
    }
    widget.onContinue({'goal_type': _selectedGoal});
  }

  void _showValidation() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please select a primary goal.'),
        backgroundColor: CF.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OnboardingStepScaffold(
        title: "What's your primary goal?",
        subtitle: 'This helps us personalize your calorie & macro targets.',
        showBack: false,
        buttonLabel: 'Continue',
        onBack: () {},
        onPrimary: _continue,
        child: Column(
          children: [
            for (final goal in _goals) ...[
              _GoalCard(
                option: goal,
                isSelected: _selectedGoal == goal.id,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedGoal = goal.id);
                },
              ),
              if (goal != _goals.last) const SizedBox(height: 12),
            ],
          ],
        ),
      );
}

class _GoalOption {
  const _GoalOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final _GoalOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final iconColor = option.color == CF.volt && !c.isDark
        ? c.accentText
        : option.color;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? (c.isDark
                  ? CF.volt.withValues(alpha: 0.08)
                  : CF.volt.withValues(alpha: 0.16))
              : c.surface,
          borderRadius: BorderRadius.circular(CF.rCard),
          border: Border.all(
            color: isSelected ? CF.volt : c.border,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            CFIconBadge(
              icon: option.icon,
              color: iconColor,
              size: 48,
              solid: isSelected && option.color == CF.volt,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.title,
                    style: CFType.title(16, color: c.text, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    option.subtitle,
                    style: CFType.body(13, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? CF.volt : Colors.transparent,
                border: Border.all(
                  color: isSelected ? CF.volt : c.border,
                  width: 1.8,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      color: CF.onVolt,
                      size: 16,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
