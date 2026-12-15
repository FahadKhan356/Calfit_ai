import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';

/// Flat athletic pill text input, live voice indicator, and volt send/mic controls for AI Coach chat.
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
    final c = context.cf;
    final Color borderColor = widget.isListening
        ? CF.error
        : _hasFocus
            ? c.accentText
            : c.border;

    return Padding(
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 6, CF.pagePad, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.isListening || widget.isSpeaking)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _VoiceStatusBanner(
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
              // Flat athletic pill text field
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.only(
                    left: 18,
                    right: 6,
                    top: 3,
                    bottom: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(27),
                    border: Border.all(
                      color: borderColor,
                      width: (widget.isListening || _hasFocus) ? 1.5 : 1.0,
                    ),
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
                          cursorColor: c.accentText,
                          style: CFType.body(
                            15,
                            color: c.text,
                            weight: FontWeight.w500,
                            height: 1.35,
                          ),
                          decoration: InputDecoration(
                            hintText: widget.isListening
                                ? 'Listening… speak now'
                                : 'Ask your coach anything…',
                            hintStyle: CFType.body(
                              14.5,
                              color: widget.isListening ? CF.error : c.textMuted,
                              weight: widget.isListening
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              height: 1.35,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Mic icon with active listening state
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
                                      ? CF.error.withValues(alpha: 0.14)
                                      : Colors.transparent,
                                ),
                                child: Icon(
                                  widget.isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 22,
                                  color: widget.isListening
                                      ? CF.error
                                      : c.textMuted,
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
              const SizedBox(width: 10),
              // 50 px circular volt send button
              Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: CFPressable(
                  onTap: () {
                    if (widget.isBusy) return;
                    if (widget.isListening) {
                      widget.onMicTap?.call();
                    } else {
                      _submit();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.isBusy ? c.surfaceHigh : CF.volt,
                    ),
                    child: Center(
                      child: widget.isBusy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(c.accentText),
                              ),
                            )
                          : const Icon(
                              Icons.arrow_upward_rounded,
                              size: 23,
                              color: CF.onVolt,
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
    required this.isListening,
    required this.liveTranscript,
    required this.soundLevel,
    this.onCancel,
    this.onDone,
    this.onStopSpeaking,
  });

  final bool isListening;
  final String liveTranscript;
  final double soundLevel;
  final VoidCallback? onCancel;
  final VoidCallback? onDone;
  final VoidCallback? onStopSpeaking;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final normalizedLevel = soundLevel.clamp(0.0, 10.0) / 10.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(
          color: isListening
              ? CF.error.withValues(alpha: 0.55)
              : c.accentText.withValues(alpha: 0.55),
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
              color: isListening ? CF.error : CF.volt,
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
              style: CFType.title(13, color: c.text, weight: FontWeight.w600),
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
                  style: CFType.title(
                    12,
                    color: c.textMuted,
                    weight: FontWeight.w600,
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
                  style: CFType.title(
                    12,
                    color: c.accentText,
                    weight: FontWeight.w800,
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
              child: Text(
                'Stop',
                style: CFType.title(
                  12,
                  color: CF.error,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
