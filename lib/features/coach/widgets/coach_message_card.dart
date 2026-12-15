import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';
import '../models/coach_response.dart';
import '../providers/coach_controller.dart';
import 'coach_block_renderer.dart';

/// Renders either a user volt bubble or a flat athletic coach reply card.
class CoachMessageCard extends StatelessWidget {
  const CoachMessageCard({
    required this.message,
    required this.onTapAction,
    required this.onTapFollowup,
    this.isSpeaking = false,
    this.onTapSpeak,
    super.key,
  });

  final ChatUiMessage message;
  final ValueChanged<CoachActionItem> onTapAction;
  final ValueChanged<String> onTapFollowup;
  final bool isSpeaking;
  final VoidCallback? onTapSpeak;

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return _buildUserBubble();
    }

    if (message.isLoading) {
      return const CoachThinkingBubble();
    }

    return _buildCoachReplyCard(context);
  }

  /// User bubble: electric volt fill with black [CF.onVolt] text and 4px tail corner.
  Widget _buildUserBubble() {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: const BoxConstraints(maxWidth: 290),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: CF.volt,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(
          message.userText ?? '',
          style: CFType.body(
            14.5,
            color: CF.onVolt,
            weight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
    );
  }

  /// Coach reply card: flat [c.surface] card with 1px [c.border].
  Widget _buildCoachReplyCard(BuildContext context) {
    final c = context.cf;
    final response = message.coachResponse ??
        const CoachResponse(headline: 'AI Coach', summary: '');
    final timeStr = DateFormat.jm().format(message.timestamp);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: const BoxConstraints(maxWidth: 344),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: c.card(radius: CF.rCard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label row: AI COACH · time + Listen toggle
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: CF.volt,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'AI COACH · $timeStr',
                    style: CFType.label(color: c.accentText, size: 10.5),
                  ),
                ),
                if (onTapSpeak != null && response.spokenText.isNotEmpty)
                  Semantics(
                    button: true,
                    label: isSpeaking
                        ? 'Stop voice playback'
                        : 'Listen to coach reply',
                    child: CFPressable(
                      onTap: onTapSpeak!,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSpeaking
                              ? CF.error.withValues(alpha: 0.14)
                              : c.surfaceAlt,
                          borderRadius: BorderRadius.circular(CF.rPill),
                          border: Border.all(
                            color: isSpeaking
                                ? CF.error.withValues(alpha: 0.4)
                                : c.borderSubtle,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSpeaking
                                  ? Icons.stop_circle_rounded
                                  : Icons.volume_up_rounded,
                              size: 14,
                              color: isSpeaking ? CF.error : c.accentText,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isSpeaking ? 'STOP' : 'LISTEN',
                              style: CFType.label(
                                size: 9.5,
                                color: isSpeaking ? CF.error : c.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Headline
            if (response.headline.isNotEmpty)
              Text(
                response.headline,
                style: CFType.title(
                  16,
                  color: c.text,
                  weight: FontWeight.w800,
                ),
              ),

            // Summary
            if (response.summary.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                response.summary,
                style: CFType.body(
                  13.5,
                  color: c.textMuted,
                  height: 1.45,
                ),
              ),
            ],

            // Visual Blocks (progress_bars, charts, rings)
            if (response.blocks.isNotEmpty) ...[
              const SizedBox(height: 12),
              CoachBlockRenderer(blocks: response.blocks),
            ],

            // Action Chips
            if (response.actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (int i = 0; i < response.actions.length; i++)
                    _buildActionChip(
                      context,
                      response.actions[i],
                      isFirst: i == 0,
                    ),
                ],
              ),
            ],

            // Followup Prompt Chips
            if (response.followups.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final followup in response.followups)
                    _buildFollowupChip(context, followup),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Action chips: first filled volt with [CF.onVolt], others flat [c.surfaceAlt] with border.
  Widget _buildActionChip(
    BuildContext context,
    CoachActionItem action, {
    required bool isFirst,
  }) {
    final c = context.cf;
    IconData iconData = Icons.touch_app_rounded;
    if (action.icon == 'water_drop') {
      iconData = Icons.water_drop_rounded;
    } else if (action.icon == 'restaurant') {
      iconData = Icons.restaurant_rounded;
    }

    final Color contentColor = isFirst ? CF.onVolt : c.text;

    return CFPressable(
      onTap: () => onTapAction(action),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isFirst ? CF.volt : c.surfaceAlt,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: isFirst ? null : Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              iconData,
              size: 15,
              color: isFirst ? CF.onVolt : c.accentText,
            ),
            const SizedBox(width: 6),
            Text(
              action.label,
              style: CFType.title(
                12.5,
                color: contentColor,
                weight: isFirst ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Small followup question chip under actions.
  Widget _buildFollowupChip(BuildContext context, String text) {
    final c = context.cf;
    return CFPressable(
      onTap: () => onTapFollowup(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: Border.all(color: c.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                style: CFType.title(
                  11.5,
                  color: c.text,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_forward_rounded,
              size: 13,
              color: c.accentText,
            ),
          ],
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.delay});
  final int delay;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.accentText.withValues(alpha: 0.28 + _ctrl.value * 0.72),
        ),
      ),
    );
  }
}

/// Standalone 3-dot typing indicator inside a flat athletic card.
class CoachThinkingBubble extends StatelessWidget {
  const CoachThinkingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: c.card(radius: CF.rCard),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PulsingDot(delay: 0),
            SizedBox(width: 6),
            _PulsingDot(delay: 180),
            SizedBox(width: 6),
            _PulsingDot(delay: 360),
          ],
        ),
      ),
    );
  }
}
