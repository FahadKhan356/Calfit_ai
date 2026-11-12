import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/routes.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/domain/entities/user_ai_limits_entity.dart';
import '../../../core/domain/repositories/ai_quota_repository.dart';
import '../../../core/services/home_data_cache.dart';
import '../data/coach_repository.dart';
import '../models/coach_response.dart';
import '../services/coach_voice_service.dart';
import '../widgets/ai_orb_background.dart';
import 'daily_summary_provider.dart';

class ChatUiMessage {
  ChatUiMessage({
    required this.isUser,
    required this.timestamp,
    this.userText,
    this.coachResponse,
    this.isLoading = false,
  });

  final bool isUser;
  final DateTime timestamp;
  final String? userText;
  final CoachResponse? coachResponse;
  final bool isLoading;
}

class CoachController extends ChangeNotifier {
  CoachController({
    CoachRepository? repository,
    AiQuotaRepository? quotaRepository,
    String? Function()? userIdProvider,
    CoachVoiceService? voiceService,
    bool voiceRepliesEnabled = true,
  })  : _repository = repository ?? CoachRepository(),
        _quotaRepository = quotaRepository,
        _userIdProvider = userIdProvider,
        _voiceService = voiceService ?? DefaultCoachVoiceService(),
        _voiceRepliesEnabled = voiceRepliesEnabled {
    _initInitialState();
  }

  final CoachRepository _repository;
  final AiQuotaRepository? _quotaRepository;
  final String? Function()? _userIdProvider;
  final CoachVoiceService _voiceService;

  ValueChanged<QuotaCheckResult>? onQuotaExceeded;
  ValueChanged<VoiceAvailability>? onVoiceUnavailable;
  ValueChanged<String>? onVoiceError;

  final List<ChatUiMessage> _messages = [];
  List<ChatUiMessage> get messages => List.unmodifiable(_messages);

  OrbState _orbState = OrbState.idle;
  OrbState get orbState => _orbState;
  bool _isAsking = false;
  bool _isDisposed = false;
  bool _voiceRepliesEnabled;
  bool _isListening = false;
  bool _isSpeaking = false;
  double _soundLevel = 0.0;
  String _liveTranscript = '';
  ChatUiMessage? _speakingMessage;

  bool get isThinking => _isAsking || _orbState == OrbState.thinking;
  bool get voiceRepliesEnabled => _voiceRepliesEnabled;
  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  double get soundLevel => _soundLevel;
  String get liveTranscript => _liveTranscript;
  ChatUiMessage? get speakingMessage => _speakingMessage;
  String get syncStatus => dailySummaryProvider.summary.syncStatusText;

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_voiceService.dispose());
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> toggleVoiceReplies() async {
    _voiceRepliesEnabled = !_voiceRepliesEnabled;
    if (!_voiceRepliesEnabled && _isSpeaking) {
      await stopSpeaking();
      return;
    }
    _safeNotify();
  }

  Future<void> toggleVoiceInput() async {
    if (_isListening) {
      await stopVoiceInputAndSend();
    } else {
      await startVoiceInput();
    }
  }

  Future<void> startVoiceInput() async {
    if (isThinking) {
      return;
    }
    await stopSpeaking();

    final availability = await _voiceService.ensurePermissions();
    if (_isDisposed) {
      return;
    }
    if (availability != VoiceAvailability.ready) {
      onVoiceUnavailable?.call(availability);
      return;
    }

    _isListening = true;
    _liveTranscript = '';
    _soundLevel = 0.0;
    _orbState = OrbState.listening;
    _safeNotify();

    final started = await _voiceService.startListening(
      onPartialResult: (words) {
        if (_isDisposed || !_isListening) {
          return;
        }
        _liveTranscript = words;
        _safeNotify();
      },
      onFinalResult: (words) {
        if (_isDisposed) {
          return;
        }
        _isListening = false;
        _liveTranscript = '';
        _soundLevel = 0.0;
        if (_orbState == OrbState.listening) {
          _orbState = OrbState.idle;
        }
        _safeNotify();
        final trimmed = words.trim();
        if (trimmed.isNotEmpty) {
          unawaited(ask(trimmed));
        }
      },
      onSoundLevel: (level) {
        if (_isDisposed || !_isListening) {
          return;
        }
        _soundLevel = level;
        _safeNotify();
      },
      onError: (msg) {
        if (_isDisposed) {
          return;
        }
        _isListening = false;
        _soundLevel = 0.0;
        if (_orbState == OrbState.listening) {
          _orbState = OrbState.idle;
        }
        _safeNotify();
        onVoiceError?.call(msg);
      },
      onListeningStopped: () {
        if (_isDisposed) {
          return;
        }
        if (_isListening) {
          _isListening = false;
          _soundLevel = 0.0;
          if (_orbState == OrbState.listening) {
            _orbState = OrbState.idle;
          }
          _safeNotify();
        }
      },
    );

    if (!started && !_isDisposed) {
      _isListening = false;
      _soundLevel = 0.0;
      if (_orbState == OrbState.listening) {
        _orbState = OrbState.idle;
      }
      _safeNotify();
    }
  }

  Future<void> stopVoiceInputAndSend() async {
    if (!_isListening) {
      return;
    }
    await _voiceService.stopListening();
  }

  Future<void> cancelVoiceInput() async {
    _isListening = false;
    _liveTranscript = '';
    _soundLevel = 0.0;
    if (_orbState == OrbState.listening) {
      _orbState = OrbState.idle;
    }
    _safeNotify();
    await _voiceService.cancelListening();
  }

  Future<void> speakMessage(ChatUiMessage message) async {
    if (message.isLoading || message.isUser || message.coachResponse == null) {
      return;
    }
    if (_isSpeaking && identical(_speakingMessage, message)) {
      await stopSpeaking();
      return;
    }
    await _speakResponseMessage(message);
  }

  Future<void> _speakResponseMessage(ChatUiMessage message) async {
    final text = message.coachResponse?.spokenText ?? '';
    if (text.trim().isEmpty) {
      return;
    }
    await stopSpeaking();
    _speakingMessage = message;
    _isSpeaking = true;
    _orbState = OrbState.speaking;
    _safeNotify();

    await _voiceService.speak(
      text,
      onDone: () {
        if (_isDisposed) {
          return;
        }
        if (identical(_speakingMessage, message)) {
          _speakingMessage = null;
          _isSpeaking = false;
          if (_orbState == OrbState.speaking) {
            _orbState = OrbState.idle;
          }
          _safeNotify();
        }
      },
    );
  }

  Future<void> stopSpeaking() async {
    final wasSpeaking = _isSpeaking || _speakingMessage != null;
    _speakingMessage = null;
    _isSpeaking = false;
    if (_orbState == OrbState.speaking) {
      _orbState = OrbState.idle;
    }
    if (wasSpeaking) {
      _safeNotify();
    }
    await _voiceService.stopSpeaking();
  }

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  void _initInitialState() {
    // Seed initial greeting and structured response matching Image A
    _messages.add(
      ChatUiMessage(
        isUser: true,
        userText: "How's my calorie balance today?",
        timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    );

    _messages.add(
      ChatUiMessage(
        isUser: false,
        timestamp: DateTime.now(),
        coachResponse: CoachResponse(
          headline: "You're on track, but protein is behind.",
          summary: "2,686 kcal left. Aim for 40 g protein at lunch.",
          actions: const [
            CoachActionItem(
              label: 'Log 250 ml',
              icon: 'water_drop',
              action: CoachAction.logWater,
              payload: {'ml': 250},
            ),
            CoachActionItem(
              label: 'Plan lunch',
              icon: 'restaurant',
              action: CoachAction.openMealPlanner,
              payload: {'protein_g': 40},
            ),
          ],
          followups: const [
            "What should I eat for dinner?",
            "Show my weekly protein",
          ],
        ),
      ),
    );

    _isInitialized = true;
    notifyListeners();
  }

  void updateInitialGreetingWithSummary(DailySummary summary) {
    if (_messages.length >= 2 && _messages[0].isUser && !_messages[1].isUser) {
      // Only customize if it's the auto-generated initial greeting
      if (_messages[0].userText == "How's my calorie balance today?") {
        final remainingCals = math.max(0, summary.caloriesGoal - summary.caloriesConsumed);
        final remainingProtein = math.max(0, summary.proteinGoalG - summary.proteinG).toInt();

        String headline;
        String summaryText;
        if (summary.caloriesConsumed == 0) {
          headline = "Start strong: Hit your macro goals!";
          summaryText = "You have ${summary.proteinGoalG.toInt()}g protein and $remainingCals kcal remaining today.";
        } else if (summary.proteinRatio >= 0.8) {
          headline = "Great job! Protein goal almost reached.";
          summaryText = "$remainingCals kcal and ${remainingProtein}g protein remaining.";
        } else {
          headline = "You're making progress today.";
          summaryText = "$remainingCals kcal left. Aim for ${remainingProtein > 0 ? remainingProtein : 30}g protein to hit your target.";
        }

        _messages[1] = ChatUiMessage(
          isUser: false,
          timestamp: _messages[1].timestamp,
          coachResponse: CoachResponse(
            headline: headline,
            summary: summaryText,
            actions: [
              const CoachActionItem(
                label: 'Log 250 ml',
                icon: 'water_drop',
                action: CoachAction.logWater,
                payload: {'ml': 250},
              ),
              CoachActionItem(
                label: 'Plan meal',
                icon: 'restaurant',
                action: CoachAction.openMealPlanner,
                payload: {'protein_g': remainingProtein > 0 ? remainingProtein : 40},
              ),
            ],
            followups: const [
              "What should I eat for dinner?",
              "Show my weekly protein",
            ],
          ),
        );
        notifyListeners();
      }
    }
  }

  Future<void> syncData() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    dailySummaryProvider.setSyncing(true);
    if (userId != null) {
      // 1. Immediately apply cached data if valid for zero delay
      final cached = HomeDataCache.getCached(userId);
      if (cached != null && cached.isCurrent) {
        dailySummaryProvider.updateFromHomeCache(
          consumedCalories: cached.consumedCalories,
          targetCalories: cached.targetCalories,
          consumedWaterMl: cached.consumedWaterMl,
          targetWaterMl: cached.targetWaterMl,
          consumedProtein: cached.consumedProtein,
          targetProtein: cached.targetProtein,
          consumedCarbs: cached.consumedCarbs,
          targetCarbs: cached.targetCarbs,
          consumedFat: cached.consumedFat,
          targetFat: cached.targetFat,
        );
        updateInitialGreetingWithSummary(dailySummaryProvider.summary);
      }
      // 2. Fetch full sync from repository
      try {
        final summary = await _repository.fetchDailySummary(userId);
        updateInitialGreetingWithSummary(summary);
      } catch (e) {
        debugPrint('⚠️ [CoachController] syncData error: $e');
      }
    }
    dailySummaryProvider.setSyncing(false);
  }

  Future<void> ask(String question) async {
    final text = question.trim();
    if (text.isEmpty || isThinking) {
      return;
    }

    _isAsking = true;
    ChatUiMessage? loadingMsg;
    try {
      await stopSpeaking();
      if (_isListening) {
        await cancelVoiceInput();
      }
      final userId = _userIdProvider?.call() ??
          Supabase.instance.client.auth.currentUser?.id ??
          'guest';

      // 1. Add user message
      _messages.add(
        ChatUiMessage(
          isUser: true,
          userText: text,
          timestamp: DateTime.now(),
        ),
      );

      // Check daily quota limits
      final quotaRepo = _quotaRepository ??
          (sl.isRegistered<AiQuotaRepository>()
              ? sl<AiQuotaRepository>()
              : null);
      if (quotaRepo != null) {
        final quota = await quotaRepo.checkAndConsumeQuota(
          userId: userId,
          quotaType: 'chat',
        );
        if (!quota.allowed) {
          _messages.add(
            ChatUiMessage(
              isUser: false,
              timestamp: DateTime.now(),
              coachResponse: CoachResponse(
                headline:
                    'Daily limit reached (${quota.dailyLimit}/${quota.dailyLimit} used).',
                summary:
                    'Upgrade to Unlimited Access to get up to 100 queries daily and 24/7 personalized coaching.',
                actions: const [
                  CoachActionItem(
                    label: 'Upgrade to Unlimited',
                    icon: 'workspace_premium',
                    action: CoachAction.unknown,
                    payload: {'route': '/subscription'},
                  ),
                ],
                followups: const ['Why upgrade to Premium?'],
              ),
              isLoading: false,
            ),
          );
          _orbState = OrbState.idle;
          _safeNotify();
          onQuotaExceeded?.call(quota);
          return;
        }
      }

      // 2. Add a single loading placeholder for coach
      loadingMsg = ChatUiMessage(
        isUser: false,
        timestamp: DateTime.now(),
        isLoading: true,
      );
      _messages.add(loadingMsg);

      _orbState = OrbState.thinking;
      _safeNotify();

      final response = await _repository.askCoach(
        userId: userId,
        question: text,
      );

      // Replace loading message with real response
      final replyMsg = ChatUiMessage(
        isUser: false,
        timestamp: DateTime.now(),
        coachResponse: response,
        isLoading: false,
      );
      final index = _messages.indexOf(loadingMsg);
      if (index != -1) {
        _messages[index] = replyMsg;
      }
      _orbState = OrbState.speaking;
      _safeNotify();

      if (_voiceRepliesEnabled) {
        unawaited(_speakResponseMessage(replyMsg));
      } else {
        // Return orb to idle after reply arrives
        Future.delayed(const Duration(milliseconds: 1400), () {
          if (_isDisposed) {
            return;
          }
          if (_orbState == OrbState.speaking) {
            _orbState = OrbState.idle;
            _safeNotify();
          }
        });
      }
    } catch (_) {
      if (loadingMsg != null) {
        final index = _messages.indexOf(loadingMsg);
        if (index != -1) {
          _messages[index] = ChatUiMessage(
            isUser: false,
            timestamp: DateTime.now(),
            coachResponse: const CoachResponse(
              headline: "Couldn't reach AI Coach right now.",
              summary: 'Please check your network connection and try again.',
              followups: ['Retry'],
            ),
            isLoading: false,
          );
        }
      }
      _orbState = OrbState.idle;
      _safeNotify();
    } finally {
      _isAsking = false;
    }
  }

  Future<void> initialize() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      final cached = HomeDataCache.getCached(userId);
      if (cached != null && cached.isCurrent) {
        dailySummaryProvider.updateFromHomeCache(
          consumedCalories: cached.consumedCalories,
          targetCalories: cached.targetCalories,
          consumedWaterMl: cached.consumedWaterMl,
          targetWaterMl: cached.targetWaterMl,
          consumedProtein: cached.consumedProtein,
          targetProtein: cached.targetProtein,
          consumedCarbs: cached.consumedCarbs,
          targetCarbs: cached.targetCarbs,
          consumedFat: cached.consumedFat,
          targetFat: cached.targetFat,
        );
        updateInitialGreetingWithSummary(dailySummaryProvider.summary);
      }
    }
    await syncData();
  }

  Future<void> sendMessage(String text) => ask(text);

  void clearHistory() {
    unawaited(stopSpeaking());
    unawaited(cancelVoiceInput());
    _messages.clear();
    _initInitialState();
    _safeNotify();
  }

  Future<void> executeAction(
    CoachActionItem actionItem,
    BuildContext context,
  ) async {
    final route = actionItem.payload['route'] as String?;
    if (route == AppRoutes.subscription ||
        route == '/subscription' ||
        actionItem.label.toLowerCase().contains('upgrade')) {
      if (context.mounted) {
        context.push(AppRoutes.subscription);
      }
      return;
    }

    await handleAction(
      actionItem,
      onLogWaterSuccess: () {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Added ${(actionItem.payload['ml'] as num?)?.toInt() ?? 250} ml',
              ),
              backgroundColor: const Color(0xFF16A34A),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      onOpenMealPlanner: (payload) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Opening meal planner with target ${payload['protein_g'] ?? 40} g protein',
              ),
              backgroundColor: const Color(0xFF5B4BDB),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    );
  }

  Future<void> handleAction(
    CoachActionItem actionItem, {
    required VoidCallback onLogWaterSuccess,
    required ValueChanged<Map<String, dynamic>> onOpenMealPlanner,
  }) async {
    final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';

    switch (actionItem.action) {
      case CoachAction.logWater:
        final ml = (actionItem.payload['ml'] as num?)?.toInt() ?? 250;
        await _repository.logWater(userId: userId, ml: ml);
        onLogWaterSuccess();
        break;
      case CoachAction.openMealPlanner:
        onOpenMealPlanner(actionItem.payload);
        break;
      case CoachAction.unknown:
        break;
    }
  }
}
