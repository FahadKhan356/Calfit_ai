import 'package:flutter/material.dart';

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
      duration: const Duration(milliseconds: 260),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 1.30)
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Radial Set Progress Ring + Rep/Hold Count ──
          SizedBox(
            width: 68,
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CustomPaint(
                    painter: _SetProgressRingPainter(
                      progress: progress,
                      ringColor: score != null
                          ? _scoreColor(score)
                          : const Color(0xFF6366F1),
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.isHoldExercise
                            ? '/ ${widget.targetReps}s'
                            : '/ ${widget.targetReps} REPS',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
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
                    ? _scoreColor(score).withValues(alpha: 0.20)
                    : Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Form $grade',
                style: TextStyle(
                  color: score != null ? _scoreColor(score) : Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),

          Container(
            height: 1,
            width: 48,
            color: Colors.white.withValues(alpha: 0.12),
          ),

          const SizedBox(height: 7),

          // ── Set Counter ──
          Text(
            'SET ${widget.setCount} OF ${widget.targetSets}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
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
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: isCurrent ? 12 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: isComplete
                      ? const Color(0xFF34C759)
                      : isCurrent
                          ? const Color(0xFF6366F1)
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
    if (score >= 85) return const Color(0xFF34C759);
    if (score >= 65) return const Color(0xFFFFCC00);
    if (score >= 45) return const Color(0xFFFFA040);
    return const Color(0xFFEF4444);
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
    const radius = 30.0;
    const strokeWidth = 4.0;
    const startAngle = -3.14159 / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = Colors.white.withValues(alpha: 0.12),
    );

    final sweepAngle = (progress.clamp(0.0, 1.0)) * 2 * 3.14159;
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
