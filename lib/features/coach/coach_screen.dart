import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'providers/coach_controller.dart';
import 'providers/daily_summary_provider.dart';
import 'widgets/ai_orb_background.dart';
import 'widgets/ai_quota_exceeded_dialog.dart';
import 'widgets/coach_message_card.dart';
import 'widgets/quick_chips.dart';
import 'widgets/snapshot_strip.dart';
import '../../shared/theme/app_theme.dart';

/// Complete AI Coach screen matching Image A and user specifications.
class CoachScreen extends StatefulWidget {
  final bool showBackButton;
  final double bottomPadding;

  const CoachScreen({
    super.key,
    this.showBackButton = true,
    this.bottomPadding = 0.0,
  });

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final CoachController _controller = CoachController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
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
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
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
    HapticFeedback.lightImpact();
    _controller.sendMessage(text);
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
                        final isThinking = _controller.isThinking;

                        return ListView.separated(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          itemCount: messages.length + (isThinking ? 1 : 0),
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            if (index == messages.length && isThinking) {
                              return const CoachThinkingBubble();
                            }
                            final msg = messages[index];
                            return CoachMessageCard(
                              message: msg,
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

                  // Smart Prompt Trigger Pill (Textfield appears on-demand!)
                  _buildPromptTriggerPill(context, isDark),

                  SizedBox(
                    height: widget.bottomPadding > 0
                        ? widget.bottomPadding + 14
                        : 16,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPromptTriggerPill(BuildContext context, bool isDark) =>
      GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          _openTypingSheet(context);
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1714) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? const Color(0xFF3D2F27) : const Color(0xFFECE8F8),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.35)
                    : const Color(0xFF6366F1).withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8F5BFF), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 15,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Ask anything about nutrition...',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF7A7699),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF29201B)
                      : const Color(0xFFF3F0FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.edit_rounded,
                      size: 12,
                      color: isDark
                          ? const Color(0xFFC084FC)
                          : const Color(0xFF6366F1),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Type',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFC084FC)
                            : const Color(0xFF6366F1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  void _openTypingSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1714) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: isDark ? const Color(0xFF3D2F27) : const Color(0xFFECE8F8),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3D2F27)
                          : const Color(0xFFDDD8EC),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),

                // Header
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF8F5BFF), Color(0xFF6366F1)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Ask AI Coach',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1E1B3A),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF29201B)
                              : const Color(0xFFF3F0FF),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Suggested Prompt Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (final prompt in [
                        'Suggest a high-protein dinner',
                        'How are my calories today?',
                        'Best post-workout snack',
                        'How much water should I drink?',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () {
                              textController.text = prompt;
                              textController.selection =
                                  TextSelection.fromPosition(
                                TextPosition(offset: prompt.length),
                              );
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF29201B)
                                    : const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF3D2F27)
                                      : const Color(0xFFE4E0FA),
                                ),
                              ),
                              child: Text(
                                prompt,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? const Color(0xFFC084FC)
                                      : const Color(0xFF6366F1),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                  const SizedBox(height: 14),

                  // Input Box Row
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF29201B)
                                : const Color(0xFFF8F7FD),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF3D2F27)
                                  : const Color(0xFFE0DCF5),
                            ),
                          ),
                          child: TextField(
                            controller: textController,
                            autofocus: true,
                            maxLines: 3,
                            minLines: 1,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (val) {
                              final text = val.trim();
                              if (text.isNotEmpty) {
                                Navigator.pop(ctx);
                                _sendQuery(text);
                              }
                            },
                            style: TextStyle(
                              fontSize: 14.5,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Type your question...',
                              hintStyle: TextStyle(
                                fontSize: 13.5,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF7A7699),
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  Icons.mic_none_rounded,
                                  color: isDark
                                      ? const Color(0xFFC084FC)
                                      : const Color(0xFF6366F1),
                                  size: 20,
                                ),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Listening... speak your question',
                                      ),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Send Button
                      GestureDetector(
                        onTap: () {
                          final text = textController.text.trim();
                          if (text.isNotEmpty) {
                            Navigator.pop(ctx);
                            _sendQuery(text);
                          }
                        },
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF8F5BFF), Color(0xFF6366F1)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF8F5BFF)
                                    .withValues(alpha: 0.4),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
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
                    final syncText = _controller.syncStatus.isNotEmpty
                        ? _controller.syncStatus
                        : (summary.isLoading
                            ? 'Syncing…'
                            : _formatSyncTime(summary.lastSyncedAt));

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF16A34A),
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
                    onTap: () {
                      Navigator.pop(ctx);
                      dailySummaryProvider.refresh();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Syncing data with your logs…'),
                          duration: Duration(seconds: 1),
                        ),
                      );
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
