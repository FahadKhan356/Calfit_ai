import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/coach_response.dart';
import '../providers/coach_controller.dart';
import 'coach_block_renderer.dart';
import '../../../shared/theme/app_theme.dart';

/// Renders either a user speech bubble or a rich glassmorphic coach reply card.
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

  /// User bubble: translucent glassmorphic purple bubble with blur, subtle white border, and 4px tail corner.
  Widget _buildUserBubble() {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: const BoxConstraints(maxWidth: 290),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4), // 4 px tail corner
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF6352E8).withValues(alpha: 0.78),
                    const Color(0xFF5140D0).withValues(alpha: 0.84),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF5B4BDB).withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                message.userText ?? '',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Coach reply card: transparent glass card with blur 16, subtle tint and responsive dark/light colors.
  Widget _buildCoachReplyCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final response = message.coachResponse ??
        const CoachResponse(headline: 'AI Coach', summary: '');
    final timeStr = DateFormat.jm().format(message.timestamp);

    // Highly transparent glassmorphic aesthetic matching user request
    final cardBg = isDark
        ? const Color(0xFF1E1714).withValues(alpha: 0.25)
        : Colors.white.withValues(alpha: 0.25);
    final cardBorder = isDark
        ? AppDarkColors.border.withValues(alpha: 0.38)
        : Colors.white.withValues(alpha: 0.60);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        constraints: const BoxConstraints(maxWidth: 340),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: cardBorder,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Label row: AI COACH · time + Listen toggle
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'AI COACH · $timeStr',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF9E8FFF)
                                : const Color(0xFF5B4BDB),
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      if (onTapSpeak != null && response.spokenText.isNotEmpty)
                        Semantics(
                          button: true,
                          label: isSpeaking
                              ? 'Stop voice playback'
                              : 'Listen to coach reply',
                          child: InkWell(
                            onTap: onTapSpeak,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isSpeaking
                                        ? Icons.stop_circle_rounded
                                        : Icons.volume_up_rounded,
                                    size: 16,
                                    color: isSpeaking
                                        ? const Color(0xFFEF4444)
                                        : (isDark
                                            ? const Color(0xFF9E8FFF)
                                            : const Color(0xFF5B4BDB)),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isSpeaking ? 'Stop' : 'Listen',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isSpeaking
                                          ? const Color(0xFFEF4444)
                                          : (isDark
                                              ? const Color(0xFF9E8FFF)
                                              : const Color(0xFF5B4BDB)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Headline
                  if (response.headline.isNotEmpty)
                    Text(
                      response.headline,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1B3A),
                        height: 1.3,
                      ),
                    ),

                  // Summary
                  if (response.summary.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      response.summary,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? AppDarkColors.textSecondary : const Color(0xFF4A4670),
                        height: 1.4,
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
                          _buildActionChip(response.actions[i], isFirst: i == 0, isDark: isDark),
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
                          _buildFollowupChip(followup, isDark: isDark),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Action chips: first filled purple, others translucent frosted glass.
  Widget _buildActionChip(CoachActionItem action, {required bool isFirst, required bool isDark}) {
    IconData iconData = Icons.touch_app_rounded;
    if (action.icon == 'water_drop') {
      iconData = Icons.water_drop_rounded;
    } else if (action.icon == 'restaurant') {
      iconData = Icons.restaurant_rounded;
    }

    final chipBg = isFirst
        ? const Color(0xFF5B4BDB).withValues(alpha: 0.88)
        : (isDark
            ? AppDarkColors.surfaceAlt.withValues(alpha: 0.25)
            : Colors.white.withValues(alpha: 0.28));
    final chipBorder = isFirst
        ? Border.all(color: Colors.white.withValues(alpha: 0.30), width: 1.0)
        : Border.all(
            color: isDark
                ? AppDarkColors.border.withValues(alpha: 0.40)
                : Colors.white.withValues(alpha: 0.65),
            width: 1.0,
          );
    final contentColor = isFirst
        ? Colors.white
        : (isDark ? AppDarkColors.textPrimary : const Color(0xFF5B4BDB));

    return GestureDetector(
      onTap: () => onTapAction(action),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: BorderRadius.circular(20),
              border: chipBorder,
              boxShadow: [
                BoxShadow(
                  color: isFirst
                      ? const Color(0xFF5B4BDB).withValues(alpha: 0.25)
                      : Colors.black.withValues(alpha: isDark ? 0.15 : 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  iconData,
                  size: 15,
                  color: contentColor,
                ),
                const SizedBox(width: 6),
                Text(
                  action.label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: contentColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Small followup question chip under actions with transparent frosted glass style.
  Widget _buildFollowupChip(String text, {required bool isDark}) {
    return GestureDetector(
      onTap: () => onTapFollowup(text),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? AppDarkColors.surfaceAlt.withValues(alpha: 0.20)
                  : Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? AppDarkColors.border.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.60),
                width: 0.8,
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDark ? const Color(0xFFC4B8FF) : const Color(0xFF5B4BDB),
              ),
            ),
          ),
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
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => Container(
        width: 6.5,
        height: 6.5,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF5B4BDB).withValues(alpha: 0.3 + _ctrl.value * 0.7),
        ),
      ),
    );
  }
}

/// Standalone 3-dot typing indicator inside a glass card.
class CoachThinkingBubble extends StatelessWidget {
  const CoachThinkingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1714).withValues(alpha: 0.25)
                    : Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? AppDarkColors.border.withValues(alpha: 0.38)
                      : Colors.white.withValues(alpha: 0.60),
                  width: 1.0,
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PulsingDot(delay: 0),
                  SizedBox(width: 5),
                  _PulsingDot(delay: 180),
                  SizedBox(width: 5),
                  _PulsingDot(delay: 360),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
