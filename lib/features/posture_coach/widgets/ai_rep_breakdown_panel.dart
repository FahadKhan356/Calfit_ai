import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';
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
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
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
    return Align(
      alignment: Alignment.bottomCenter,
      child: SlideTransition(
        position: _slideAnim,
        child: Container(
          constraints: const BoxConstraints(maxHeight: 360),
          decoration: BoxDecoration(
            color: CF.dark.surface.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: CF.dark.border),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Handle bar ──
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CF.dark.surfaceHigh,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // ── Header ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
                  child: Row(
                    children: [
                      const CFIconBadge(
                        icon: Icons.auto_awesome_rounded,
                        color: CF.volt,
                        size: 32,
                        solid: true,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'AI REP ANALYSIS',
                        style: CFType.display(20, color: CF.dark.text),
                      ),
                      const Spacer(),
                      CFPressable(
                        onTap: widget.onDismiss,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: CF.dark.surfaceAlt,
                            shape: BoxShape.circle,
                            border: Border.all(color: CF.dark.border),
                          ),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Rep selector chips ──
                if (widget.repHistory.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 36,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      itemCount: widget.repHistory.length,
                      itemBuilder: (context, i) {
                        final snap = widget.repHistory[i];
                        final isSelected = i == _selectedRep;
                        final scoreColor = _scoreColor(snap.formScore);
                        return GestureDetector(
                          onTap: () => setState(() => _selectedRep = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? scoreColor
                                  : CF.dark.surfaceAlt,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? scoreColor : CF.dark.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'REP ${snap.repNumber}',
                                  style: CFType.label(
                                    color: isSelected
                                        ? CF.onVolt
                                        : CF.dark.textMuted,
                                    size: 10.5,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  snap.grade,
                                  style: CFType.number(
                                    14,
                                    color: isSelected
                                        ? CF.onVolt
                                        : scoreColor,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Selected rep detail ──
                  if (_selectedRep < widget.repHistory.length)
                    Expanded(
                      child: _RepDetail(snap: widget.repHistory[_selectedRep]),
                    ),
                ] else ...[
                  const SizedBox(height: 28),
                  Text(
                    'Complete a rep to see AI analysis',
                    style: CFType.body(13, color: CF.dark.textFaint),
                  ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _scoreColor(double s) {
    if (s >= 85) return CF.volt;
    if (s >= 65) return CF.warning;
    return CF.error;
  }
}

class _RepDetail extends StatelessWidget {
  final RepSnapshot snap;
  const _RepDetail({required this.snap});

  @override
  Widget build(BuildContext context) {
    final scoreColor = _scoreColor(snap.formScore);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Score row ──
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CF.dark.surfaceAlt,
              borderRadius: BorderRadius.circular(CF.rTile),
              border: Border.all(color: CF.dark.border),
            ),
            child: Row(
              children: [
                CFRing(
                  value: snap.formScore / 100,
                  size: 56,
                  stroke: 5,
                  color: scoreColor,
                  trackColor: CF.dark.track,
                  child: Text(
                    '${snap.formScore.round()}',
                    style: CFType.number(
                      20,
                      color: scoreColor,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'GRADE',
                            style: CFType.label(
                              color: CF.dark.textMuted,
                              size: 10,
                            ),
                          ),
                          const SizedBox(width: 6),
                          CFTag(
                            snap.grade,
                            color: scoreColor,
                            textColor: CF.onVolt,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        snap.feedback,
                        style: CFType.body(
                          12.5,
                          color: CF.dark.text,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Joint breakdown ──
          if (snap.joints.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'JOINT ANALYSIS',
              style: CFType.label(
                color: CF.volt,
                size: 10.5,
                weight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            ...snap.joints.map((j) => _JointRow(joint: j)),
          ] else ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: CF.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: CF.success.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: CF.success,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Perfect form! No corrections needed.',
                      style: CFType.title(
                        12.5,
                        color: CF.success,
                        weight: FontWeight.w600,
                      ),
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
    if (s >= 85) return CF.volt;
    if (s >= 65) return CF.warning;
    return CF.error;
  }
}

class _JointRow extends StatelessWidget {
  final JointFeedback joint;
  const _JointRow({required this.joint});

  @override
  Widget build(BuildContext context) {
    final deviation = (joint.angle - joint.idealAngle).abs();
    final color = deviation > 25 ? CF.error : CF.warning;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CF.dark.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              joint.joint.toUpperCase(),
              style: CFType.label(
                color: color,
                size: 9.5,
                weight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              joint.issue,
              style: CFType.body(11.5, color: CF.dark.text),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${joint.angle.round()}°',
                style: CFType.number(
                  16,
                  color: color,
                  weight: FontWeight.w800,
                ),
              ),
              Text(
                'IDEAL ${joint.idealAngle.round()}°',
                style: CFType.label(
                  color: CF.dark.textFaint,
                  size: 8.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
