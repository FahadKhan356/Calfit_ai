import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/routes.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../widgets/onboarding_progress_bar.dart';

class _ActivityLevel {
  const _ActivityLevel({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
}

const List<_ActivityLevel> _levels = [
  _ActivityLevel(
    id: 'sedentary',
    icon: Icons.air_rounded,
    title: 'Sedentary',
    subtitle: 'Office job, little to no exercise',
  ),
  _ActivityLevel(
    id: 'lightly',
    icon: Icons.show_chart_rounded,
    title: 'Lightly Active',
    subtitle: '1–3 days of light exercise/week',
  ),
  _ActivityLevel(
    id: 'moderately',
    icon: Icons.local_fire_department_rounded,
    title: 'Moderately Active',
    subtitle: '3–5 days of moderate exercise',
  ),
  _ActivityLevel(
    id: 'very',
    icon: Icons.directions_run_rounded,
    title: 'Very Active',
    subtitle: '6–7 days of intense exercise',
  ),
];

class PersonalizeScreen extends StatefulWidget {
  const PersonalizeScreen({super.key});

  @override
  State<PersonalizeScreen> createState() => _PersonalizeScreenState();
}

class _PersonalizeScreenState extends State<PersonalizeScreen> {
  double _height = 175;
  String _selectedActivity = 'moderately';

  int get _suggestedKcal {
    switch (_selectedActivity) {
      case 'sedentary':
        return 1800;
      case 'lightly':
        return 1950;
      case 'moderately':
        return 2150;
      case 'very':
        return 2450;
      default:
        return 2150;
    }
  }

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
                              CFLabel('STEP 3 OF 3', color: c.accentText),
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

                    const OnboardingProgressBar(stepIndex: 2, totalSteps: 3),

                    const SizedBox(height: 24),

                    Text(
                      'TELL US ABOUT YOU',
                      style: CFType.display(
                        38,
                        color: c.text,
                        weight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "We'll use this to calculate your daily metabolic rate.",
                      style: CFType.body(14, color: c.textMuted),
                    ),

                    const SizedBox(height: 22),

                    const Row(
                      children: [
                        Expanded(
                          child: _MetricCard(
                            icon: Icons.monitor_weight_outlined,
                            label: 'WEIGHT',
                            value: '72',
                            unit: 'kg',
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _MetricCard(
                            icon: Icons.track_changes_rounded,
                            label: 'TARGET',
                            value: '68',
                            unit: 'kg',
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    _HeightCard(
                      heightCm: _height,
                      onChanged: (v) => setState(() => _height = v),
                    ),

                    const SizedBox(height: 26),

                    const CFSectionHeader('ACTIVITY LEVEL'),

                    ..._levels.map(
                      (level) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ActivityCard(
                          level: level,
                          isSelected: _selectedActivity == level.id,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedActivity = level.id);
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    _IntakeBanner(kcal: _suggestedKcal),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Sticky bottom button ──
            Container(
              decoration: BoxDecoration(
                color: c.bg,
                border: Border(top: BorderSide(color: c.borderSubtle)),
              ),
              padding: const EdgeInsets.fromLTRB(CF.pagePad, 14, CF.pagePad, 20),
              child: CFButton(
                label: 'CONFIRM & CONTINUE',
                icon: Icons.chevron_right_rounded,
                onPressed: () => context.go(AppRoutes.home),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
      radius: CF.rTile,
      child: Column(
        children: [
          CFIconBadge(
            icon: icon,
            color: c.accentText,
            size: 40,
          ),
          const SizedBox(height: 12),
          CFStat(
            value: value,
            unit: unit,
            label: label,
            size: 36,
            crossAxisAlignment: CrossAxisAlignment.center,
          ),
        ],
      ),
    );
  }
}

class _HeightCard extends StatelessWidget {
  const _HeightCard({required this.heightCm, required this.onChanged});

  final double heightCm;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      radius: CF.rTile,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.straighten_rounded, size: 18, color: c.accentText),
                  const SizedBox(width: 8),
                  const CFLabel('HEIGHT'),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${heightCm.round()}',
                    style: CFType.number(36, color: c.text),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'cm',
                    style: CFType.title(
                      14,
                      color: c.accentText,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 5,
              thumbColor: CF.volt,
              activeTrackColor: CF.volt,
              inactiveTrackColor: c.track,
              overlayColor: CF.volt.withValues(alpha: 0.16),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: heightCm,
              min: 140,
              max: 220,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.level,
    required this.isSelected,
    required this.onTap,
  });

  final _ActivityLevel level;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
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
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isSelected ? CF.volt : c.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                level.icon,
                size: 21,
                color: isSelected ? CF.onVolt : c.textMuted,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    level.title,
                    style: CFType.title(
                      15,
                      color: c.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    level.subtitle,
                    style: CFType.body(12.5, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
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
                  ? const Icon(Icons.check_rounded, size: 15, color: CF.onVolt)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _IntakeBanner extends StatelessWidget {
  const _IntakeBanner({required this.kcal});
  final int kcal;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
      decoration: BoxDecoration(
        color: c.isDark ? c.surface : CF.ink,
        borderRadius: BorderRadius.circular(CF.rCard),
        border: Border.all(color: CF.volt, width: 1.5),
      ),
      child: Column(
        children: [
          const CFLabel('DAILY SUGGESTED INTAKE', color: CF.volt, size: 11),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$kcal',
                style: CFType.number(58, color: CF.volt, weight: FontWeight.w800),
              ),
              const SizedBox(width: 6),
              Text(
                'KCAL',
                style: CFType.display(22, color: CF.chalk.withValues(alpha: 0.7)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: CF.volt.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(CF.rPill),
            ),
            child: Text(
              'MODERATE DEFICIT  •  WEIGHT LOSS GOAL',
              style: CFType.label(color: CF.chalk, size: 10.5, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
