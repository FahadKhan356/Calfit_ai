import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

/// Frosted pill text input, live voice indicator, and send/mic controls for AI Coach chat.
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    required this.onSend,
    super.key,
    this.onMicTap,
    this.onCancelListening,
    this.onStopSpeaking,
    this.isBusy = false,
    this.isListening = false,
    this.isSpeaking = false,
    this.liveTranscript = '',
    this.soundLevel = 0.0,
  });

  final ValueChanged<String> onSend;
  final VoidCallback? onMicTap;
  final VoidCallback? onCancelListening;
  final VoidCallback? onStopSpeaking;
  final bool isBusy;
  final bool isListening;
  final bool isSpeaking;
  final String liveTranscript;
  final double soundLevel;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant ChatInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening &&
        widget.liveTranscript != oldWidget.liveTranscript) {
      _textController.value = TextEditingValue(
        text: widget.liveTranscript,
        selection: TextSelection.collapsed(
          offset: widget.liveTranscript.length,
        ),
      );
    } else if (oldWidget.isListening &&
        !widget.isListening &&
        widget.liveTranscript.isEmpty &&
        _textController.text.trim() == oldWidget.liveTranscript.trim()) {
      _textController.clear();
    }
  }

  void _handleFocusChange() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _textController.text.trim();
    if (text.isEmpty || widget.isBusy) {
      return;
    }
    _textController.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = widget.isListening
        ? const Color(0xFFEF4444).withValues(alpha: 0.78)
        : _hasFocus
            ? (isDark ? const Color(0xFF818CF8) : const Color(0xFF5B4BDB))
                .withValues(alpha: 0.75)
            : (isDark
                ? AppDarkColors.border.withValues(alpha: 0.65)
                : const Color(0xFFE0DCF5));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.isListening || widget.isSpeaking)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _VoiceStatusBanner(
                isDark: isDark,
                isListening: widget.isListening,
                liveTranscript: widget.liveTranscript,
                soundLevel: widget.soundLevel,
                onCancel: widget.onCancelListening,
                onDone: widget.onMicTap,
                onStopSpeaking: widget.onStopSpeaking,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Spacious frosted pill text field without nested inner box
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(27),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.only(
                        left: 20,
                        right: 6,
                        top: 3,
                        bottom: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1A1E2E).withValues(alpha: 0.88)
                            : Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(27),
                        border: Border.all(
                          color: borderColor,
                          width: (widget.isListening || _hasFocus) ? 1.5 : 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.22 : 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _textController,
                              focusNode: _focusNode,
                              enabled: !widget.isBusy,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              textAlignVertical: TextAlignVertical.center,
                              onSubmitted: (_) => _submit(),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w400,
                                color: isDark
                                    ? const Color(0xFFF8FAFC)
                                    : const Color(0xFF1E1B3A),
                              ),
                              decoration: AppTheme.borderlessDecoration(
                                hintText: widget.isListening
                                    ? 'Listening… speak now'
                                    : 'Ask anything about nutrition…',
                                hintStyle: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                  height: 1.35,
                                  color: widget.isListening
                                      ? const Color(0xFFEF4444)
                                      : (isDark
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF7A7699)),
                                  fontWeight: widget.isListening
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // Mic icon with live active listening highlight
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Semantics(
                              button: true,
                              label: widget.isListening
                                  ? 'Stop voice input'
                                  : 'Start voice input',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: widget.isBusy ? null : widget.onMicTap,
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: widget.isListening
                                          ? const Color(0xFFEF4444)
                                              .withValues(alpha: 0.14)
                                          : Colors.transparent,
                                    ),
                                    child: Icon(
                                      widget.isListening
                                          ? Icons.mic_rounded
                                          : Icons.mic_none_rounded,
                                      size: 22,
                                      color: widget.isListening
                                          ? const Color(0xFFEF4444)
                                          : (isDark
                                              ? const Color(0xFFB4A8FF)
                                              : const Color(0xFF5B4BDB)),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // 50 px round purple send button aligned cleanly with the 54 px pill
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF5B4BDB),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5B4BDB).withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(25),
                      onTap: widget.isBusy
                          ? null
                          : (widget.isListening ? widget.onMicTap : _submit),
                      child: Center(
                        child: widget.isBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoiceStatusBanner extends StatelessWidget {
  const _VoiceStatusBanner({
    required this.isDark,
    required this.isListening,
    required this.liveTranscript,
    required this.soundLevel,
    this.onCancel,
    this.onDone,
    this.onStopSpeaking,
  });

  final bool isDark;
  final bool isListening;
  final String liveTranscript;
  final double soundLevel;
  final VoidCallback? onCancel;
  final VoidCallback? onDone;
  final VoidCallback? onStopSpeaking;

  @override
  Widget build(BuildContext context) {
    final normalizedLevel = soundLevel.clamp(0.0, 10.0) / 10.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1A1E2E).withValues(alpha: 0.90)
                : Colors.white.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isListening
                  ? const Color(0xFFEF4444).withValues(alpha: 0.45)
                  : const Color(0xFF5B4BDB).withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 10 + normalizedLevel * 4,
                height: 10 + normalizedLevel * 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isListening
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF5B4BDB),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isListening
                      ? (liveTranscript.isNotEmpty
                          ? liveTranscript
                          : 'Listening… speak your question')
                      : 'AI Coach is speaking…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF1E1B3A),
                  ),
                ),
              ),
              if (isListening) ...[
                if (onCancel != null)
                  TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                if (onDone != null)
                  TextButton(
                    onPressed: onDone,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      liveTranscript.trim().isNotEmpty ? 'Send' : 'Stop',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF5B4BDB),
                      ),
                    ),
                  ),
              ] else if (onStopSpeaking != null) ...[
                TextButton(
                  onPressed: onStopSpeaking,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Stop',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
