import 'package:fitfuel_ai/features/coach/providers/daily_summary_provider.dart';
import 'package:fitfuel_ai/features/coach/widgets/ai_orb_background.dart';
import 'package:fitfuel_ai/features/coach/widgets/chat_input_bar.dart';
import 'package:fitfuel_ai/features/coach/widgets/snapshot_strip.dart';
import 'package:fitfuel_ai/shared/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });
}
