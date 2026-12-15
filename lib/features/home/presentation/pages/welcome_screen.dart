import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/routes.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // ── Top brand bar ──
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CFLogo(size: 36),
                  CFTag('VISION AI'),
                ],
              ),

              const Spacer(),

              // ── Athletic Hero Headline ──
              CFLabel('PERFORMANCE NUTRITION', color: c.accentText),
              const SizedBox(height: 12),
              Text(
                'FUEL SMART.',
                style: CFType.display(58, color: c.text, weight: FontWeight.w900)
                    .copyWith(height: 0.96),
              ),
              Text(
                'TRAIN HARD.',
                style: CFType.display(
                  58,
                  color: c.accentText,
                  weight: FontWeight.w900,
                ).copyWith(height: 0.96),
              ),
              const SizedBox(height: 18),
              Text(
                'The fastest way to track calories, dial in macros, and hit daily targets — straight from your lens.',
                style: CFType.body(15, color: c.textMuted, height: 1.5),
              ),

              const SizedBox(height: 28),

              // ── Concise Value Pills ──
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ValuePill(
                    icon: Icons.camera_alt_rounded,
                    label: 'AI MEAL SCAN',
                    color: CF.volt,
                  ),
                  _ValuePill(
                    icon: Icons.bolt_rounded,
                    label: 'LIVE MACROS',
                    color: CF.protein,
                  ),
                  _ValuePill(
                    icon: Icons.local_fire_department_rounded,
                    label: 'DAILY STREAKS',
                    color: CF.burn,
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── Scoreboard Preview Strip ──
              CFCard(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const CFStat(
                      value: '3s',
                      label: 'LOG SPEED',
                      color: CF.volt,
                      size: 30,
                    ),
                    Container(width: 1, height: 36, color: c.border),
                    const CFStat(
                      value: '98%',
                      label: 'VISION ACCURACY',
                      size: 30,
                    ),
                    Container(width: 1, height: 36, color: c.border),
                    const CFStat(
                      value: '24/7',
                      label: 'AI COACH',
                      color: CF.water,
                      size: 30,
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // ── Primary Volt CTA ──
              CFButton(
                label: 'GET STARTED',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => context.go(AppRoutes.home),
              ),

              const SizedBox(height: 14),

              Center(
                child: CFLabel(
                  'POWERED BY CALFIT VISION AI',
                  color: c.textFaint,
                  size: 10,
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValuePill extends StatelessWidget {
  const _ValuePill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(CF.rPill),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: color == CF.volt ? c.accentText : color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: CFType.label(color: c.text, size: 11, weight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
