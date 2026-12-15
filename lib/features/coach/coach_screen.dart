import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/services/home_data_refresh_notifier.dart';
import '../../core/theme/cf_tokens.dart';
import '../../shared/widgets/cf_widgets.dart';
import 'providers/coach_controller.dart';
import 'providers/daily_summary_provider.dart';
import 'services/coach_voice_service.dart';
import 'widgets/ai_orb_background.dart';
import 'widgets/ai_quota_exceeded_dialog.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/coach_message_card.dart';
import 'widgets/quick_chips.dart';
import 'widgets/snapshot_strip.dart';

/// Complete AI Coach screen redesigned in the Calfit AI VOLT athletic system.
class CoachScreen extends StatefulWidget {
  const CoachScreen({
    super.key,
    this.showBackButton = true,
    this.bottomPadding = 0.0,
    this.controller,
  });

  final bool showBackButton;
  final double bottomPadding;
  final CoachController? controller;

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  late final CoachController _controller;
  late final bool _ownsController;
  final ScrollController _scrollController = ScrollController();
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? CoachController();
    _lastMessageCount = _controller.messages.length;
    _controller.addListener(_onMessagesChanged);
    HomeDataRefreshNotifier.instance.addListener(_onExternalRefresh);
    _controller.onQuotaExceeded = (quota) {
      if (mounted) {
        AiQuotaExceededDialog.show(
          context,
          quotaType: 'chat',
          usedToday: quota.usedToday,
          dailyLimit: quota.dailyLimit,
          planType: quota.planType,
        );
      }
    };
    _controller.onVoiceUnavailable = _handleVoiceUnavailable;
    _controller.onVoiceError = _handleVoiceError;
    if (_ownsController) {
      _controller.initialize();
    }
  }

  void _handleVoiceUnavailable(VoiceAvailability availability) {
    if (!mounted) {
      return;
    }
    final isPermanent =
        availability == VoiceAvailability.permissionPermanentlyDenied;
    final isUnavailable = availability == VoiceAvailability.unavailable;

    final title = isUnavailable
        ? 'VOICE INPUT UNAVAILABLE'
        : 'ALLOW MICROPHONE & SPEECH';
    final message = isUnavailable
        ? 'Speech recognition is not supported or enabled on this device right now.'
        : isPermanent
            ? 'Microphone or speech recognition permission is disabled. Open Settings to let AI Coach listen to your voice.'
            : 'AI Coach needs microphone and speech recognition access so you can speak your questions.';

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = ctx.cf;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            decoration: c.card(radius: CF.rCard),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CFIconBadge(
                  icon: isUnavailable
                      ? Icons.mic_off_rounded
                      : Icons.mic_rounded,
                  color: isUnavailable ? CF.error : CF.volt,
                  size: 54,
                  solid: !isUnavailable,
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: CFType.display(22, color: c.text),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: CFType.body(13.5, color: c.textMuted, height: 1.45),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: CFButton(
                        label: isUnavailable ? 'Close' : 'Not Now',
                        variant: CFButtonVariant.outline,
                        height: 48,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                    if (!isUnavailable) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: CFButton(
                          label: isPermanent ? 'Settings' : 'Try Again',
                          height: 48,
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            if (isPermanent) {
                              openAppSettings();
                            } else {
                              _controller.startVoiceInput();
                            }
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleVoiceError(String _) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not hear that clearly. Please try again.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _onMessagesChanged() {
    if (!mounted) {
      return;
    }
    final count = _controller.messages.length;
    if (count != _lastMessageCount) {
      _lastMessageCount = count;
      _scrollToBottom();
    }
  }

  void _onExternalRefresh() {
    if (mounted && _ownsController) {
      _controller.syncData();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onMessagesChanged);
    _controller.onVoiceUnavailable = null;
    _controller.onVoiceError = null;
    HomeDataRefreshNotifier.instance.removeListener(_onExternalRefresh);
    if (_ownsController) {
      _controller.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _sendQuery(String text) {
    if (_controller.isThinking) {
      return;
    }
    HapticFeedback.lightImpact();
    _controller.sendMessage(text).then((_) {
      if (mounted) {
        _scrollToBottom();
      }
    });
    _scrollToBottom();
  }

  void _handleRingTap(String query) {
    _sendQuery(query);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (c.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // 1. Subtle Volt/Charcoal Orb Background
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  return AiOrbBackground(
                    state: _controller.orbState,
                    centerYRatio: 0.45,
                  );
                },
              ),

              // 2. Main foreground layout
              Column(
                children: [
                  // Header Row
                  _buildHeaderRow(context),

                  // Scoreboard Snapshot Strip
                  ListenableBuilder(
                    listenable: dailySummaryProvider,
                    builder: (context, _) {
                      final summary = dailySummaryProvider.value;
                      return SnapshotStrip(
                        summary: summary,
                        onRingTap: _handleRingTap,
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // Chat Message List
                  Expanded(
                    child: ListenableBuilder(
                      listenable: _controller,
                      builder: (context, _) {
                        final messages = _controller.messages;

                        return ListView.separated(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: CF.pagePad,
                            vertical: 8,
                          ),
                          itemCount: messages.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            return CoachMessageCard(
                              message: msg,
                              isSpeaking:
                                  identical(_controller.speakingMessage, msg),
                              onTapSpeak: () => _controller.speakMessage(msg),
                              onTapAction: (action) {
                                _controller.executeAction(action, context);
                              },
                              onTapFollowup: (followup) {
                                _sendQuery(followup);
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),

                  // Quick Insight Chips
                  ListenableBuilder(
                    listenable: _controller,
                    builder: (context, _) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
                        child: QuickChips(
                          isBusy: _controller.isThinking,
                          onSelect: _sendQuery,
                        ),
                      );
                    },
                  ),

                  // Input Bar
                  ListenableBuilder(
                    listenable: _controller,
                    builder: (context, _) {
                      return ChatInputBar(
                        isBusy: _controller.isThinking,
                        isListening: _controller.isListening,
                        isSpeaking: _controller.isSpeaking,
                        liveTranscript: _controller.liveTranscript,
                        soundLevel: _controller.soundLevel,
                        onMicTap: () {
                          HapticFeedback.selectionClick();
                          _controller.toggleVoiceInput();
                        },
                        onCancelListening: _controller.cancelVoiceInput,
                        onStopSpeaking: _controller.stopSpeaking,
                        onSend: _sendQuery,
                      );
                    },
                  ),

                  Builder(
                    builder: (ctx) {
                      final mq = MediaQuery.of(ctx);
                      final keyboardOpen = mq.viewInsets.bottom > 0;
                      final double spacerHeight;
                      if (widget.bottomPadding > 0) {
                        spacerHeight = keyboardOpen ? 6.0 : widget.bottomPadding;
                      } else {
                        spacerHeight =
                            keyboardOpen ? 8.0 : (mq.padding.bottom + 8.0);
                      }
                      return SizedBox(height: spacerHeight);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(BuildContext context) {
    final c = context.cf;
    final canPop = widget.showBackButton && Navigator.of(context).canPop();

    return Padding(
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 10, CF.pagePad, 12),
      child: Row(
        children: [
          if (canPop)
            CFIconButton(
              icon: Icons.arrow_back_rounded,
              size: 42,
              onTap: () => Navigator.of(context).maybePop(),
            )
          else
            CFIconButton(
              icon: Icons.bolt_rounded,
              size: 42,
              filled: true,
              onTap: () {
                _sendQuery('What should I focus on right now?');
              },
            ),

          const SizedBox(width: 12),

          // Condensed Athletic Title + Live Status Pill
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'AI COACH',
                      style: CFType.display(26, color: c.text),
                    ),
                    const SizedBox(width: 8),
                    ListenableBuilder(
                      listenable: dailySummaryProvider,
                      builder: (context, _) {
                        final isSyncing = dailySummaryProvider.value.isSyncing;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(CF.rPill),
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isSyncing)
                                SizedBox(
                                  width: 8,
                                  height: 8,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.6,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      c.accentText,
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: CF.success,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              const SizedBox(width: 5),
                              Text(
                                isSyncing ? 'SYNC' : 'LIVE',
                                style: CFType.label(
                                  size: 9,
                                  color: isSyncing ? c.accentText : CF.success,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                ListenableBuilder(
                  listenable: dailySummaryProvider,
                  builder: (context, _) {
                    final summary = dailySummaryProvider.value;
                    final syncText = summary.isSyncing
                        ? 'Syncing with your logs…'
                        : (_controller.syncStatus.isNotEmpty
                            ? _controller.syncStatus
                            : _formatSyncTime(summary.lastSyncedAt));

                    return Text(
                      syncText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.body(11.5, color: c.textMuted, height: 1.2),
                    );
                  },
                ),
              ],
            ),
          ),

          // Auto-speak Voice Replies Toggle
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final voiceOn = _controller.voiceRepliesEnabled;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: CFIconButton(
                  icon: voiceOn
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  size: 42,
                  filled: voiceOn,
                  iconColor: voiceOn ? CF.onVolt : c.textMuted,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.toggleVoiceReplies();
                  },
                ),
              );
            },
          ),

          // History / Options Button
          CFIconButton(
            icon: Icons.history_rounded,
            size: 42,
            onTap: () => _showHistorySheet(context),
          ),
        ],
      ),
    );
  }

  String _formatSyncTime(DateTime? date) {
    if (date == null) return 'Synced with your logs · just now';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 2) return 'Synced with your logs · just now';
    if (diff.inHours < 1) {
      return 'Synced with your logs · ${diff.inMinutes}m ago';
    }
    return 'Synced with your logs · ${DateFormat('h:mm a').format(date)}';
  }

  void _showHistorySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.cf;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: c.border),
              left: BorderSide(color: c.border),
              right: BorderSide(color: c.border),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CFSheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
                child: Text(
                  'CHAT OPTIONS',
                  style: CFType.display(24, color: c.text),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(CF.rCard),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  children: [
                    CFListRow(
                      icon: Icons.refresh_rounded,
                      iconColor: c.accentText,
                      title: 'Refresh sync data',
                      subtitle:
                          'Re-fetch daily and weekly summary from server',
                      onTap: () async {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Syncing data with your logs…'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                        await _controller.syncData();
                      },
                    ),
                    Divider(height: 1, color: c.borderSubtle),
                    CFListRow(
                      icon: Icons.delete_sweep_rounded,
                      title: 'Clear conversation',
                      subtitle: 'Reset chat back to initial state',
                      destructive: true,
                      onTap: () {
                        Navigator.pop(ctx);
                        _controller.clearHistory();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
