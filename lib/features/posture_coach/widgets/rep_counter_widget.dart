import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';

/// Professional animated Rep/Hold & Set Counter HUD card:
/// • Radial progress ring showing current set progress (reps/targetReps or holdSec/targetHoldSec)
/// • Rep flash scale animation on each completed rep
/// • Last rep form grade pill (A+, A, B, etc.)
/// • Set counter + visual set progress dots
class RepCounterWidget extends StatefulWidget {
  final int repCount;
  final int targetReps;
  final int setCount;
  final int targetSets;
  final bool isHoldExercise;
  final double? lastRepScore;
  final String? lastRepGrade;

  const RepCounterWidget({
    super.key,
    required this.repCount,
    this.targetReps = 10,
    required this.setCount,
    required this.targetSets,
    this.isHoldExercise = false,
    this.lastRepScore,
    this.lastRepGrade,
  });

  @override
  State<RepCounterWidget> createState() => _RepCounterWidgetState();
}

class _RepCounterWidgetState extends State<RepCounterWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late Animation<double> _scaleAnim;
  int _prevRepCount = 0;

  @override
  void initState() {
    super.initState();
    _prevRepCount = widget.repCount;
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 1.28)
        .chain(CurveTween(curve: Curves.easeOutBack))
        .animate(_flashController);
  }

  @override
  void didUpdateWidget(RepCounterWidget old) {
    super.didUpdateWidget(old);
    if (widget.repCount != _prevRepCount) {
      _prevRepCount = widget.repCount;
      if (!widget.isHoldExercise && widget.repCount > 0) {
        _flashController.forward().then((_) {
          if (mounted) _flashController.reverse();
        });
      }
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final score = widget.lastRepScore;
    final grade = widget.lastRepGrade;
    final progress = widget.targetReps > 0
        ? (widget.repCount / widget.targetReps).clamp(0.0, 1.0)
        : 0.0;
    final ringColor = score != null ? _scoreColor(score) : CF.volt;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: CF.ink.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(CF.rCard),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Radial Set Progress Ring + Giant Condensed Rep/Hold Count ──
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CustomPaint(
                    painter: _SetProgressRingPainter(
                      progress: progress,
                      ringColor: ringColor,
                    ),
                  ),
                ),
                ScaleTransition(
                  scale: _scaleAnim,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.isHoldExercise
                            ? '${widget.repCount}s'
                            : '${widget.repCount}',
                        style: CFType.number(
                          34,
                          color: CF.volt,
                          weight: FontWeight.w800,
                          height: 0.95,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.isHoldExercise
                            ? '/ ${widget.targetReps}S'
                            : '/ ${widget.targetReps} REPS',
                        style: CFType.label(
                          color: Colors.white60,
                          size: 8.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Last Rep Form Grade Badge ──
          if (grade != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: score != null
                    ? _scoreColor(score).withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'FORM $grade',
                style: CFType.label(
                  color: score != null ? _scoreColor(score) : Colors.white,
                  size: 9.5,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),

          Container(
            height: 1,
            width: 52,
            color: Colors.white.withValues(alpha: 0.12),
          ),

          const SizedBox(height: 7),

          // ── Set Counter ──
          Text(
            'SET ${widget.setCount} / ${widget.targetSets}',
            style: CFType.label(
              color: Colors.white,
              size: 10,
              weight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          // ── Set Progress Dots ──
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(widget.targetSets.clamp(1, 8), (i) {
              final isComplete = i < widget.setCount - 1;
              final isCurrent = i == widget.setCount - 1;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: isCurrent ? 14 : 6,
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: isComplete
                      ? CF.success
                      : isCurrent
                          ? CF.volt
                          : Colors.white.withValues(alpha: 0.22),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Color _scoreColor(double score) {
    if (score >= 85) return CF.volt;
    if (score >= 65) return CF.warning;
    return CF.error;
  }
}

class _SetProgressRingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;

  const _SetProgressRingPainter({
    required this.progress,
    required this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 4.0;
    const strokeWidth = 4.5;
    const startAngle = -math.pi / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = Colors.white.withValues(alpha: 0.14),
    );

    final sweepAngle = progress.clamp(0.0, 1.0) * 2 * math.pi;
    if (sweepAngle > 0.01) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = ringColor,
      );
    }
  }

  @override
  bool shouldRepaint(_SetProgressRingPainter old) =>
      old.progress != progress || old.ringColor != ringColor;
}
