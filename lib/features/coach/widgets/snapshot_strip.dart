import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';
import '../providers/daily_summary_provider.dart';

/// Top athletic scoreboard strip containing 3 compact metric pills with animated rings.
class SnapshotStrip extends StatefulWidget {
  const SnapshotStrip({
    super.key,
    this.onTapRing,
    this.onRingTap,
    this.summary,
  });

  final ValueChanged<String>? onTapRing;
  final ValueChanged<String>? onRingTap;
  final DailySummary? summary;

  ValueChanged<String>? get callback => onRingTap ?? onTapRing;

  @override
  State<SnapshotStrip> createState() => _SnapshotStripState();
}

class _SnapshotStripState extends State<SnapshotStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _curveAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _curveAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.easeOutCubic,
    );
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([dailySummaryProvider, _curveAnim]),
      builder: (context, _) {
        final summary = widget.summary ?? dailySummaryProvider.summary;
        final double animValue = _curveAnim.value;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
          child: Row(
            children: [
              // 1. Calories Scoreboard Pill
              Expanded(
                child: _buildScorePill(
                  context: context,
                  eyebrow: 'KCAL',
                  ratio: summary.calorieRatio * animValue,
                  percentText: '${(summary.caloriePercent * animValue).round()}%',
                  valueLabel: summary.caloriesLabel,
                  progressColor: CF.kcal,
                  semanticLabel:
                      'Calories ${summary.caloriesConsumed} of ${summary.caloriesGoal}',
                  onTap: () =>
                      widget.callback?.call('How is my calorie balance today?'),
                ),
              ),
              const SizedBox(width: 10),

              // 2. Water Scoreboard Pill
              Expanded(
                child: _buildScorePill(
                  context: context,
                  eyebrow: 'WATER',
                  ratio: summary.waterRatio * animValue,
                  percentText: '${(summary.waterPercent * animValue).round()}%',
                  valueLabel: summary.waterL,
                  progressColor: CF.water,
                  semanticLabel:
                      'Water ${summary.waterL} of ${(summary.waterGoalMl / 1000).toStringAsFixed(1)} L',
                  onTap: () =>
                      widget.callback?.call('How is my hydration today?'),
                ),
              ),
              const SizedBox(width: 10),

              // 3. Protein Scoreboard Pill
              Expanded(
                child: _buildScorePill(
                  context: context,
                  eyebrow: 'PROTEIN',
                  ratio: summary.proteinRatio * animValue,
                  percentText: '${(summary.proteinPercent * animValue).round()}%',
                  valueLabel: summary.proteinLabel,
                  progressColor: CF.protein,
                  semanticLabel:
                      'Protein ${summary.proteinG.toInt()} g of ${summary.proteinGoalG.toInt()} g',
                  onTap: () =>
                      widget.callback?.call('How is my protein intake today?'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScorePill({
    required BuildContext context,
    required String eyebrow,
    required double ratio,
    required String percentText,
    required String valueLabel,
    required Color progressColor,
    required String semanticLabel,
    required VoidCallback onTap,
  }) {
    final c = context.cf;

    return Semantics(
      label: semanticLabel,
      button: true,
      child: CFPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: c.card(radius: CF.rTile),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: ratio.clamp(0.0, 1.0),
                      strokeWidth: 3.8,
                      strokeCap: StrokeCap.round,
                      backgroundColor: c.track,
                      valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                    ),
                    Text(
                      percentText,
                      style: CFType.number(11, color: c.text),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.label(color: c.textMuted, size: 9),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      valueLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.number(16, color: c.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
