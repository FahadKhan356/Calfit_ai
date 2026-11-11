import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

/// Frosted pill text input and 50 px purple send button for AI Coach chat.
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    required this.onSend,
    super.key,
    this.onMicTap,
    this.isBusy = false,
  });

  final ValueChanged<String> onSend;
  final VoidCallback? onMicTap;
  final bool isBusy;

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
    final borderColor = _hasFocus
        ? (isDark ? const Color(0xFF818CF8) : const Color(0xFF5B4BDB))
            .withValues(alpha: 0.75)
        : (isDark
            ? AppDarkColors.border.withValues(alpha: 0.65)
            : const Color(0xFFE0DCF5));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(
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
                      width: _hasFocus ? 1.5 : 1.1,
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
                            hintText: 'Ask anything about nutrition…',
                            hintStyle: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              height: 1.35,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : const Color(0xFF7A7699),
                              fontWeight: FontWeight.w400,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Mic icon with generous tap area
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: widget.onMicTap ??
                                () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Voice input is ready to listen',
                                      ),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.mic_none_rounded,
                                size: 22,
                                color: isDark
                                    ? const Color(0xFFB4A8FF)
                                    : const Color(0xFF5B4BDB),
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
                  onTap: widget.isBusy ? null : _submit,
                  child: Center(
                    child: widget.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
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
    );
  }
}
