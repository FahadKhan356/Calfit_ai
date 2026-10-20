import 'package:flutter/material.dart';

/// AAA-Grade animated rep counter with:
/// • Form score radial gauge
/// • Rep flash animation on count
/// • Grade letter badge
/// • Set progress dots
class RepCounterWidget extends StatefulWidget {
  final int repCount;
  final int setCount;
  final int targetSets;
  final double? lastRepScore; // 0-100 form score of most recent rep
  final String? lastRepGrade; // A+, A, B etc.

  const RepCounterWidget({
    super.key,
    required this.repCount,
    required this.setCount,
    required this.targetSets,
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
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 1.35)
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_flashController);
  }

  @override
  void didUpdateWidget(RepCounterWidget old) {
    super.didUpdateWidget(old);
    if (widget.repCount != _prevRepCount) {
      _prevRepCount = widget.repCount;
      _flashController.forward().then((_) => _flashController.reverse());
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.13),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Score gauge + rep count ──
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Radial score gauge (drawn with CustomPaint)
                if (score != null)
                  SizedBox.expand(
                    child: CustomPaint(
                      painter: _ScoreGaugePainter(score: score),
                    ),
                  ),
                // Rep count number
                ScaleTransition(
                  scale: _scaleAnim,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${widget.repCount}',
                        style: TextStyle(
                          color: score != null
                              ? _scoreColor(score)
                              : Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          letterSpacing: -1,
                        ),
                      ),
                      const Text(
                        'REPS',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── Grade badge (last rep quality) ──
          if (grade != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: score != null
                    ? _scoreColor(score).withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                grade,
                style: TextStyle(
                  color: score != null ? _scoreColor(score) : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ),

          const SizedBox(height: 8),

          // ── Divider ──
          Container(
            height: 1,
            width: 44,
            color: Colors.white.withValues(alpha: 0.12),
          ),

          const SizedBox(height: 8),

          // ── Set info ──
          Text(
            'SET ${widget.setCount}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          Text(
            'of ${widget.targetSets}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 8),

          // ── Set progress dots ──
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(widget.targetSets, (i) {
              final isComplete = i < widget.setCount - 1;
              final isCurrent = i == widget.setCount - 1;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: isCurrent ? 10 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: isComplete
                      ? const Color(0xFF34C759)
                      : isCurrent
                          ? const Color(0xFF6366F1)
                          : Colors.white.withValues(alpha: 0.2),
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

/// Radial gauge painter for form score ring
class _ScoreGaugePainter extends CustomPainter {
  final double score;
  const _ScoreGaugePainter({required this.score});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 29.0;
    const strokeWidth = 3.5;
    const startAngle = -3.14159 / 2; // top

    // Track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    // Score arc
    final sweepAngle = (score / 100) * 2 * 3.14159;
    final scoreColor = _color(score);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = scoreColor.withValues(alpha: 0.90),
    );
  }

  Color _color(double s) {
    if (s >= 85) return const Color(0xFF34C759);
    if (s >= 65) return const Color(0xFFFFCC00);
    if (s >= 45) return const Color(0xFFFFA040);
    return const Color(0xFFEF4444);
  }

  @override
  bool shouldRepaint(_ScoreGaugePainter old) => old.score != score;
}
