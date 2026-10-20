import 'package:flutter/material.dart';
import '../models/posture_result.dart';

/// A single rep's snapshot data
class RepSnapshot {
  final int repNumber;
  final double formScore;
  final String grade;
  final List<JointFeedback> joints;
  final FormSeverity severity;
  final String feedback;

  const RepSnapshot({
    required this.repNumber,
    required this.formScore,
    required this.grade,
    required this.joints,
    required this.severity,
    required this.feedback,
  });
}

/// ─────────────────────────────────────────────────────────────────────────
/// AI Rep Breakdown Panel
/// Slides up from the bottom to show per-rep joint analysis
/// ─────────────────────────────────────────────────────────────────────────
class AiRepBreakdownPanel extends StatefulWidget {
  final List<RepSnapshot> repHistory;
  final VoidCallback onDismiss;

  const AiRepBreakdownPanel({
    super.key,
    required this.repHistory,
    required this.onDismiss,
  });

  @override
  State<AiRepBreakdownPanel> createState() => _AiRepBreakdownPanelState();
}

class _AiRepBreakdownPanelState extends State<AiRepBreakdownPanel>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnim;
  int _selectedRep = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 340));
    _slideAnim = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_controller);
    _controller.forward();
    // Default: show last rep
    if (widget.repHistory.isNotEmpty) {
      _selectedRep = widget.repHistory.length - 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AiRepBreakdownPanel old) {
    super.didUpdateWidget(old);
    // Auto-select latest rep when new rep comes in
    if (widget.repHistory.length > old.repHistory.length) {
      setState(() => _selectedRep = widget.repHistory.length - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slideAnim,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 340),
        decoration: const BoxDecoration(
          color: Color(0xFF0F0F1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Handle bar ──
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // ── Header ──
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Row(
                children: [
                  const Text(
                    '🤖 AI Rep Analysis',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: widget.onDismiss,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.keyboard_arrow_down_rounded,
                          color: Colors.white70, size: 18),
                    ),
                  ),
                ],
              ),
            ),

            // ── Rep selector chips ──
            if (widget.repHistory.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: widget.repHistory.length,
                  itemBuilder: (context, i) {
                    final snap = widget.repHistory[i];
                    final isSelected = i == _selectedRep;
                    final scoreColor = _scoreColor(snap.formScore);
                    return GestureDetector(
                      onTap: () => setState(() => _selectedRep = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? scoreColor.withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? scoreColor.withValues(alpha: 0.7)
                                : Colors.white.withValues(alpha: 0.1),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Rep ${snap.repNumber}',
                              style: TextStyle(
                                color: isSelected ? scoreColor : Colors.white60,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              snap.grade,
                              style: TextStyle(
                                color: isSelected
                                    ? scoreColor
                                    : Colors.white.withValues(alpha: 0.4),
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // ── Selected rep detail ──
              if (_selectedRep < widget.repHistory.length)
                Expanded(
                  child: _RepDetail(snap: widget.repHistory[_selectedRep]),
                ),
            ] else ...[
              const SizedBox(height: 30),
              const Text(
                'Complete a rep to see AI analysis',
                style: TextStyle(color: Colors.white38, fontSize: 13),
              ),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }

  Color _scoreColor(double s) {
    if (s >= 85) return const Color(0xFF34C759);
    if (s >= 65) return const Color(0xFFFFCC00);
    if (s >= 45) return const Color(0xFFFFA040);
    return const Color(0xFFEF4444);
  }
}

class _RepDetail extends StatelessWidget {
  final RepSnapshot snap;
  const _RepDetail({required this.snap});

  @override
  Widget build(BuildContext context) {
    final scoreColor = _scoreColor(snap.formScore);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Score row ──
          Row(
            children: [
              // Score ring
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: snap.formScore / 100,
                      strokeWidth: 4,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                    ),
                    Text(
                      '${snap.formScore.round()}',
                      style: TextStyle(
                        color: scoreColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Grade: ',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          snap.grade,
                          style: TextStyle(
                            color: scoreColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      snap.feedback,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Joint breakdown ──
          if (snap.joints.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'JOINT ANALYSIS',
              style: TextStyle(
                color: Color(0xFF818CF8),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            ...snap.joints.map((j) => _JointRow(joint: j)),
          ] else ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF34C759).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Text('✅', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    'Perfect form! No corrections needed.',
                    style: TextStyle(
                      color: const Color(0xFF34C759).withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _scoreColor(double s) {
    if (s >= 85) return const Color(0xFF34C759);
    if (s >= 65) return const Color(0xFFFFCC00);
    if (s >= 45) return const Color(0xFFFFA040);
    return const Color(0xFFEF4444);
  }
}

class _JointRow extends StatelessWidget {
  final JointFeedback joint;
  const _JointRow({required this.joint});

  @override
  Widget build(BuildContext context) {
    final deviation = (joint.angle - joint.idealAngle).abs();
    final severity = deviation > 25 ? 'high' : (deviation > 12 ? 'medium' : 'low');
    final color = severity == 'high'
        ? const Color(0xFFEF4444)
        : (severity == 'medium' ? const Color(0xFFFFA040) : const Color(0xFFFFCC00));

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          // Joint name pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              joint.joint,
              style: TextStyle(
                color: color,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              joint.issue,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Angle vs ideal
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${joint.angle.round()}°',
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'ideal ${joint.idealAngle.round()}°',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.35),
                  fontSize: 8.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
