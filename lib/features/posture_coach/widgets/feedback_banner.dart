import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../models/posture_result.dart';

class FeedbackBanner extends StatelessWidget {
  final PostureResult result;

  const FeedbackBanner({super.key, required this.result});

  Color _statusColor() {
    switch (result.severity) {
      case FormSeverity.good:
        return CF.success;
      case FormSeverity.low:
      case FormSeverity.medium:
        return CF.warning;
      case FormSeverity.high:
        return CF.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = _statusColor();
    final progress = result.phaseProgress.clamp(0.0, 1.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: CF.ink.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.72),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top Row: Severity Badge + Phase Label + Live Angle ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (result.isInjuryRisk)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 13,
                          color: accentColor,
                        ),
                      ),
                    Text(
                      result.severityLabel.toUpperCase(),
                      style: CFType.label(
                        color: accentColor,
                        size: 10,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.repPhaseLabel.toUpperCase(),
                  style: CFType.label(
                    color: Colors.white70,
                    size: 10,
                    weight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (result.primaryAngle != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Text(
                    '${result.primaryAngle!.round()}°',
                    style: CFType.number(
                      15,
                      color: CF.volt,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 8),

          // ── Live ROM (Range of Motion) Progress Bar ──
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(
                result.isAtPeak ? CF.volt : accentColor,
              ),
            ),
          ),

          const SizedBox(height: 9),

          // ── Main Coaching Feedback ──
          Text(
            result.feedback,
            style: CFType.title(
              15,
              color: Colors.white,
              weight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),

          // ── Actionable Coaching Tip ──
          if (result.tip != null && result.tip!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              result.tip!,
              style: CFType.body(
                12,
                color: Colors.white.withValues(alpha: 0.72),
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
