import 'dart:async';

import 'package:fitfuel_ai/features/coach/coach_screen.dart';
import 'package:fitfuel_ai/features/coach/data/coach_repository.dart';
import 'package:fitfuel_ai/features/coach/models/coach_response.dart';
import 'package:fitfuel_ai/features/coach/providers/coach_controller.dart';
import 'package:fitfuel_ai/features/coach/providers/daily_summary_provider.dart';
import 'package:fitfuel_ai/features/coach/services/coach_voice_service.dart';
import 'package:fitfuel_ai/features/coach/widgets/ai_orb_background.dart';
import 'package:fitfuel_ai/features/coach/widgets/chat_input_bar.dart';
import 'package:fitfuel_ai/features/coach/widgets/coach_message_card.dart';
import 'package:fitfuel_ai/features/coach/widgets/snapshot_strip.dart';
import 'package:fitfuel_ai/shared/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCoachRepository implements CoachRepository {
  Completer<CoachResponse> nextReply = Completer<CoachResponse>();
  int askCount = 0;

  @override
  Future<CoachResponse> askCoach({
    required String userId,
    required String question,
  }) {
    askCount++;
    return nextReply.future;
  }

  @override
  Future<DailySummary> fetchDailySummary(String userId) async =>
      DailySummary.initial();

  @override
  Future<List<Map<String, dynamic>>> fetchWeeklySummary(String userId) async =>
      const [];

  @override
  Future<void> logWater({required String userId, required int ml}) async {}
}

class _FakeCoachVoiceService implements CoachVoiceService {
  VoiceAvailability availability = VoiceAvailability.ready;
  bool _listening = false;
  bool _speaking = false;

  ValueChanged<String>? _onPartial;
  ValueChanged<String>? _onFinal;
  VoidCallback? _onStopped;
  VoidCallback? _onSpeakDone;

  final List<String> spokenTexts = [];
  int stopSpeakCalls = 0;

  @override
  bool get isListening => _listening;

  @override
  bool get isSpeaking => _speaking;

  @override
  Future<VoiceAvailability> ensurePermissions() async => availability;

  @override
  Future<bool> startListening({
    required ValueChanged<String> onPartialResult,
    required ValueChanged<String> onFinalResult,
    ValueChanged<double>? onSoundLevel,
    ValueChanged<String>? onError,
    VoidCallback? onListeningStopped,
  }) async {
    if (availability != VoiceAvailability.ready) {
      return false;
    }
    _listening = true;
    _onPartial = onPartialResult;
    _onFinal = onFinalResult;
    _onStopped = onListeningStopped;
    return true;
  }

  void emitPartial(String words) => _onPartial?.call(words);

  void emitFinal(String words) {
    _listening = false;
    _onFinal?.call(words);
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
    _onStopped?.call();
  }

  @override
  Future<void> cancelListening() async {
    _listening = false;
    _onStopped?.call();
  }

  @override
  Future<void> speak(String text, {VoidCallback? onDone}) async {
    _speaking = true;
    spokenTexts.add(text);
    _onSpeakDone = onDone;
  }

  void finishSpeaking() {
    _speaking = false;
    final cb = _onSpeakDone;
    _onSpeakDone = null;
    cb?.call();
  }

  @override
  Future<void> stopSpeaking() async {
    stopSpeakCalls++;
    finishSpeaking();
  }

  @override
  Future<void> dispose() async {
    _listening = false;
    _speaking = false;
  }
}

void main() {
  group('Coach Screen UI Components', () {
    testWidgets('AiOrbBackground mounts and paints without errors across states', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiOrbBackground(state: OrbState.idle),
          ),
        ),
      );

      expect(find.byType(AiOrbBackground), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiOrbBackground(state: OrbState.thinking),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(AiOrbBackground), findsOneWidget);
    });

    testWidgets('SnapshotStrip displays calorie, water and protein values and handles tap', (tester) async {
      String? tappedQuery;

      final summary = DailySummary(
        caloriesConsumed: 411,
        caloriesGoal: 3097,
        waterMl: 1500,
        waterGoalMl: 3000,
        proteinG: 28,
        proteinGoalG: 140,
        carbsG: 7,
        carbsGoalG: 441,
        fatsG: 12,
        fatsGoalG: 70,
        streakDays: 2,
        lastSyncedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SnapshotStrip(
              summary: summary,
              onRingTap: (q) => tappedQuery = q,
            ),
          ),
        ),
      );

      // Animate progress rings
      await tester.pumpAndSettle();

      expect(find.text('411 kcal'), findsOneWidget);
      expect(find.text('1.5 L'), findsOneWidget);
      expect(find.text('28 g'), findsOneWidget);

      // Tap on calories card
      await tester.tap(find.text('411 kcal'));
      expect(tappedQuery, isNotNull);
      expect(tappedQuery, contains('calorie'));
    });

    testWidgets(
      'ChatInputBar clears global InputDecorationTheme borders and stays uncrowded',
      (tester) async {
        String? submittedText;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            home: Scaffold(
              body: ChatInputBar(
                onSend: (value) => submittedText = value,
              ),
            ),
          ),
        );

        final textField = tester.widget<TextField>(find.byType(TextField));
        final decoration = textField.decoration!;
        expect(decoration.filled, isFalse);
        expect(decoration.border, InputBorder.none);
        expect(decoration.enabledBorder, InputBorder.none);
        expect(decoration.focusedBorder, InputBorder.none);
        expect(decoration.disabledBorder, InputBorder.none);
        expect(textField.minLines, 1);
        expect(textField.maxLines, 4);

        final pillSize = tester.getSize(find.byType(AnimatedContainer));
        expect(pillSize.height, greaterThanOrEqualTo(54));

        await tester.enterText(
          find.byType(TextField),
          '  Plan my high protein dinner  ',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();

        expect(submittedText, 'Plan my high protein dinner');
        expect(textField.controller!.text, isEmpty);
      },
    );

    test('AppTheme.borderlessDecoration overrides theme fill and borders', () {
      final decoration = AppTheme.borderlessDecoration(hintText: 'Search');
      expect(decoration.hintText, 'Search');
      expect(decoration.filled, isFalse);
      expect(decoration.fillColor, Colors.transparent);
      expect(decoration.border, InputBorder.none);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(decoration.disabledBorder, InputBorder.none);
      expect(decoration.errorBorder, InputBorder.none);
      expect(decoration.focusedErrorBorder, InputBorder.none);
    });

    testWidgets(
      'CoachScreen shows exactly one CoachThinkingBubble per query and ignores concurrent asks',
      (tester) async {
        final fakeRepo = _FakeCoachRepository();
        final controller = CoachController(
          repository: fakeRepo,
          userIdProvider: () => 'test-user',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: CoachScreen(
              showBackButton: false,
              controller: controller,
            ),
          ),
        );

        expect(find.byType(CoachThinkingBubble), findsNothing);

        await tester.enterText(
          find.byType(TextField),
          'How much protein do I need?',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 16));

        expect(controller.isThinking, isTrue);
        expect(controller.messages.where((m) => m.isLoading), hasLength(1));
        expect(find.byType(CoachThinkingBubble), findsOneWidget);
        expect(fakeRepo.askCount, 1);

        // Concurrent query while thinking should be ignored cleanly.
        await controller.ask('Second concurrent query');
        await tester.pump();
        expect(fakeRepo.askCount, 1);
        expect(controller.messages.where((m) => m.isLoading), hasLength(1));
        expect(find.byType(CoachThinkingBubble), findsOneWidget);

        fakeRepo.nextReply.complete(
          const CoachResponse(
            headline: 'Aim for 140 g protein today.',
            summary: 'Split across 3–4 balanced meals.',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 1500));

        expect(controller.isThinking, isFalse);
        expect(controller.messages.where((m) => m.isLoading), isEmpty);
        expect(find.byType(CoachThinkingBubble), findsNothing);
        expect(find.text('Aim for 140 g protein today.'), findsOneWidget);

        controller.dispose();
      },
    );

    test('CoachResponse.spokenText joins headline and summary cleanly', () {
      const noDot = CoachResponse(
        headline: 'Protein boost needed',
        summary: 'Add 30 g protein at dinner.',
      );
      expect(noDot.spokenText, 'Protein boost needed. Add 30 g protein at dinner.');

      const withDot = CoachResponse(
        headline: 'Great job!',
        summary: 'You hit your target.',
      );
      expect(withDot.spokenText, 'Great job! You hit your target.');
    });

    testWidgets(
      'CoachScreen supports mic voice input and AI Coach TTS voice reply',
      (tester) async {
        final fakeRepo = _FakeCoachRepository();
        final fakeVoice = _FakeCoachVoiceService();
        final controller = CoachController(
          repository: fakeRepo,
          userIdProvider: () => 'test-user',
          voiceService: fakeVoice,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: CoachScreen(
              showBackButton: false,
              controller: controller,
            ),
          ),
        );

        // Tap mic button to start listening.
        await tester.tap(find.byIcon(Icons.mic_none_rounded));
        await tester.pump();

        expect(controller.isListening, isTrue);
        expect(controller.orbState, OrbState.listening);
        expect(find.text('Listening… speak your question'), findsOneWidget);

        // Stream partial speech into the text input bar.
        fakeVoice.emitPartial('How much water');
        await tester.pump();
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller!.text, 'How much water');

        // Finalize speech -> auto-sends query to AI Coach.
        fakeVoice.emitFinal('How much water should I drink?');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 16));

        expect(controller.isListening, isFalse);
        expect(fakeRepo.askCount, 1);
        expect(find.byType(CoachThinkingBubble), findsOneWidget);

        // Deliver Coach response -> AI Coach speaks reply via TTS.
        fakeRepo.nextReply.complete(
          const CoachResponse(
            headline: 'Drink 3 liters today.',
            summary: 'Have 500 ml now.',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          fakeVoice.spokenTexts,
          ['Drink 3 liters today. Have 500 ml now.'],
        );
        expect(controller.isSpeaking, isTrue);
        expect(controller.orbState, OrbState.speaking);
        expect(find.text('AI Coach is speaking…'), findsOneWidget);

        // Finish TTS -> returns orb to idle.
        fakeVoice.finishSpeaking();
        await tester.pump();
        expect(controller.isSpeaking, isFalse);
        expect(controller.orbState, OrbState.idle);

        // Header speaker mute toggle disables auto-speak on next query.
        await tester.tap(find.byIcon(Icons.volume_up_rounded).first);
        await tester.pump();
        expect(controller.voiceRepliesEnabled, isFalse);
        expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

        fakeRepo.nextReply = Completer<CoachResponse>();
        final secondAsk = controller.ask('Dinner ideas?');
        await tester.pump();
        fakeRepo.nextReply.complete(
          const CoachResponse(
            headline: 'Grilled salmon salad',
            summary: 'High protein and light.',
          ),
        );
        await secondAsk;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));

        expect(fakeVoice.spokenTexts, hasLength(1));

        controller.dispose();
      },
    );

    testWidgets(
      'CoachScreen shows permission dialog when mic permission is denied',
      (tester) async {
        final fakeRepo = _FakeCoachRepository();
        final fakeVoice = _FakeCoachVoiceService()
          ..availability = VoiceAvailability.permissionPermanentlyDenied;
        final controller = CoachController(
          repository: fakeRepo,
          userIdProvider: () => 'test-user',
          voiceService: fakeVoice,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: CoachScreen(
              showBackButton: false,
              controller: controller,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.mic_none_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(controller.isListening, isFalse);
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Allow Microphone & Speech'), findsOneWidget);
        expect(find.text('Not Now'), findsOneWidget);
        expect(find.text('Open Settings'), findsOneWidget);

        await tester.tap(find.text('Not Now'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Dialog), findsNothing);

        controller.dispose();
      },
    );
  });
}
