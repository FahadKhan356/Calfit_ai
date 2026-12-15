import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/routes.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../widgets/onboarding_progress_bar.dart';

class _Goal {
  const _Goal({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
}

const List<_Goal> _goals = [
  _Goal(
    id: 'weight_loss',
    icon: Icons.local_fire_department_rounded,
    title: 'Weight Loss',
    subtitle: 'Burn fat efficiently with a personalized calorie deficit',
    color: CF.burn,
  ),
  _Goal(
    id: 'muscle_gain',
    icon: Icons.fitness_center_rounded,
    title: 'Muscle Gain',
    subtitle: 'Build strength and size by optimizing your protein intake',
    color: CF.volt,
  ),
  _Goal(
    id: 'maintenance',
    icon: Icons.balance_rounded,
    title: 'Maintenance',
    subtitle: 'Keep your current physique while improving overall health',
    color: CF.water,
  ),
  _Goal(
    id: 'healthy_gain',
    icon: Icons.trending_up_rounded,
    title: 'Healthy Weight Gain',
    subtitle: 'Increase body mass with balanced, nutrient-dense foods',
    color: CF.success,
  ),
];

class GoalSelectionScreen extends StatefulWidget {
  const GoalSelectionScreen({super.key});

  @override
  State<GoalSelectionScreen> createState() => _GoalSelectionScreenState();
}

class _GoalSelectionScreenState extends State<GoalSelectionScreen> {
  String _selectedId = 'weight_loss';

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),

                    // ── Header row ──
                    Row(
                      children: [
                        CFIconButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            }
                          },
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CFLabel('STEP 2 OF 3', color: c.accentText),
                              Text(
                                'PERSONALIZE',
                                style: CFType.display(24, color: c.text),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    const OnboardingProgressBar(stepIndex: 1, totalSteps: 3),

                    const SizedBox(height: 24),

                    // ── Main heading ──
                    Text(
                      "WHAT'S YOUR PRIMARY\nGOAL?",
                      style: CFType.display(
                        38,
                        color: c.text,
                        weight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      "We'll customize your daily targets and AI coaching based on what you want to achieve.",
                      style: CFType.body(14, color: c.textMuted),
                    ),

                    const SizedBox(height: 24),

                    // ── Goal cards ──
                    ..._goals.map(
                      (goal) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _GoalCard(
                          goal: goal,
                          isSelected: _selectedId == goal.id,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedId = goal.id);
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ── Pro Tip banner ──
                    CFCard(
                      padding: const EdgeInsets.all(16),
                      radius: CF.rTile,
                      color: c.surfaceAlt,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CFIconBadge(
                            icon: Icons.bolt_rounded,
                            color: c.accentText,
                            size: 36,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: CFType.body(13, color: c.textMuted),
                                children: [
                                  TextSpan(
                                    text: 'Pro Tip: ',
                                    style: CFType.title(
                                      13,
                                      color: c.text,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  const TextSpan(
                                    text:
                                        'You can always change your goal later in settings. Calfit AI adjusts dynamically as you progress.',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Sticky bottom area ──
            Container(
              decoration: BoxDecoration(
                color: c.bg,
                border: Border(top: BorderSide(color: c.borderSubtle)),
              ),
              padding: const EdgeInsets.fromLTRB(CF.pagePad, 14, CF.pagePad, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CFButton(
                    label: 'CONTINUE',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () => context.go(AppRoutes.home),
                  ),
                  const SizedBox(height: 12),
                  CFLabel(
                    'POWERED BY CALFIT AI ENGINE',
                    color: c.textFaint,
                    size: 10,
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

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.isSelected,
    required this.onTap,
  });

  final _Goal goal;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final badgeColor =
        goal.color == CF.volt && !c.isDark ? c.accentText : goal.color;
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
              icon: goal.icon,
              color: badgeColor,
              size: 48,
              solid: isSelected && goal.color == CF.volt,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    goal.title,
                    style: CFType.title(15.5, color: c.text, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    goal.subtitle,
                    style: CFType.body(12.5, color: c.textMuted),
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
