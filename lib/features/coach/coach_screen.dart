import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/services/home_data_refresh_notifier.dart';
import 'providers/coach_controller.dart';
import 'providers/daily_summary_provider.dart';
import 'services/coach_voice_service.dart';
import 'widgets/ai_orb_background.dart';
import 'widgets/ai_quota_exceeded_dialog.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/coach_message_card.dart';
import 'widgets/quick_chips.dart';
import 'widgets/snapshot_strip.dart';
import '../../shared/theme/app_theme.dart';

/// Complete AI Coach screen matching Image A and user specifications.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final title = isUnavailable
        ? 'Voice Input Unavailable'
        : 'Allow Microphone & Speech';
    final message = isUnavailable
        ? 'Speech recognition is not supported or enabled on this device right now.'
        : isPermanent
            ? 'Microphone or speech recognition permission is disabled. Open Settings to let AI Coach listen to your voice.'
            : 'AI Coach needs microphone and speech recognition access so you can speak your questions.';

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          decoration: BoxDecoration(
            color: isDark
                ? AppDarkColors.surface
                : Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? AppDarkColors.border
                  : const Color(0xFFE3DEFF),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5B4BDB).withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF5B4BDB).withValues(alpha: 0.12),
                ),
                child: Icon(
                  isUnavailable
                      ? Icons.mic_off_rounded
                      : Icons.mic_rounded,
                  size: 28,
                  color: const Color(0xFF5B4BDB),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFFF8FAFC)
                      : const Color(0xFF1E1B3A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  height: 1.4,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF5D597A),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isUnavailable ? 'Close' : 'Not Now',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ),
                  if (!isUnavailable) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          if (isPermanent) {
                            openAppSettings();
                          } else {
                            _controller.startVoiceInput();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B4BDB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          isPermanent ? 'Open Settings' : 'Try Again',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: isDark ? AppDarkColors.background : const Color(0xFFF6F4FF),
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // 1. Orb Background (Center around 45% screen height, runs 60fps CustomPainter)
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

                  // Snapshot Strip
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
                            horizontal: 16,
                            vertical: 8,
                          ),
                          itemCount: messages.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canPop = widget.showBackButton && Navigator.of(context).canPop();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Glass Back Button
          if (canPop)
            _buildGlassIconButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            )
          else
            _buildGlassIconButton(
              icon: Icons.auto_awesome_rounded,
              iconColor: isDark ? const Color(0xFF818CF8) : const Color(0xFF5B4BDB),
              onTap: () {
                _sendQuery("What should I focus on right now?");
              },
            ),

          const SizedBox(width: 12),

          // Title & Sync status subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'AI Coach',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E1B3A),
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                ListenableBuilder(
                  listenable: dailySummaryProvider,
                  builder: (context, _) {
                    final summary = dailySummaryProvider.value;
                    final isSyncing = summary.isSyncing;
                    final syncText = isSyncing
                        ? 'Syncing…'
                        : (_controller.syncStatus.isNotEmpty
                            ? _controller.syncStatus
                            : _formatSyncTime(summary.lastSyncedAt));

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSyncing)
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF5B4BDB)),
                            ),
                          )
                        else
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: Color(0xFF16A34A),
                          ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            syncText,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isSyncing
                                  ? const Color(0xFF5B4BDB)
                                  : const Color(0xFF16A34A),
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ],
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
                child: _buildGlassIconButton(
                  icon: voiceOn
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  iconColor: voiceOn
                      ? const Color(0xFF5B4BDB)
                      : (isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8)),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.toggleVoiceReplies();
                  },
                ),
              );
            },
          ),

          // Glass History / Reset Button
          _buildGlassIconButton(
            icon: Icons.history_rounded,
            onTap: () => _showHistorySheet(context),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassIconButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = const Color(0xFF5B4BDB),
  }) {
    return Builder(
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final resolvedIconColor = isDark && iconColor == const Color(0xFF5B4BDB)
            ? const Color(0xFF818CF8)
            : iconColor;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppDarkColors.surface.withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? AppDarkColors.border
                          : Colors.white.withValues(alpha: 0.8),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5B4BDB).withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: resolvedIconColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark
                    ? AppDarkColors.surface.withValues(alpha: 0.95)
                    : Colors.white.withValues(alpha: 0.92),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border.all(
                  color: isDark
                      ? AppDarkColors.border
                      : Colors.white.withValues(alpha: 0.8),
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF282D4A) : const Color(0xFFE3DEFF),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Chat Options',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E1B3A),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ListTile(
                    leading: const Icon(
                      Icons.refresh_rounded,
                      color: Color(0xFF5B4BDB),
                    ),
                    title: Text(
                      'Refresh sync data',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E1B3A),
                      ),
                    ),
                    subtitle: Text(
                      'Re-fetch daily and weekly summary from server',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF7A7699),
                      ),
                    ),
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
                  ListTile(
                    leading: const Icon(
                      Icons.delete_sweep_rounded,
                      color: Color(0xFFF97316),
                    ),
                    title: Text(
                      'Clear conversation',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E1B3A),
                      ),
                    ),
                    subtitle: Text(
                      'Reset chat back to initial state',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF7A7699),
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _controller.clearHistory();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
