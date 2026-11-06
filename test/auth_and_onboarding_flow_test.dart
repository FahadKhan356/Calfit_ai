import 'package:fitfuel_ai/features/onboarding/presentation/widgets/activity_diet_step.dart';
import 'package:fitfuel_ai/features/onboarding/presentation/widgets/goal_step.dart';
import 'package:fitfuel_ai/features/onboarding/presentation/widgets/metrics_step.dart';
import 'package:fitfuel_ai/features/onboarding/presentation/widgets/target_timeline_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Auth Email Validation', () {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
    );

    test('validates correct email formats', () {
      expect(emailRegex.hasMatch('test@fitfuel.ai'), isTrue);
      expect(emailRegex.hasMatch('user.name+tag@example.co.uk'), isTrue);
      expect(emailRegex.hasMatch('athlete123@domain.org'), isTrue);
    });

    test('rejects malformed email formats', () {
      expect(emailRegex.hasMatch(''), isFalse);
      expect(emailRegex.hasMatch('abc'), isFalse);
      expect(emailRegex.hasMatch('user@'), isFalse);
      expect(emailRegex.hasMatch('@domain.com'), isFalse);
      expect(emailRegex.hasMatch('user@domain'), isFalse);
    });
  });

  group('Onboarding Steps Initial Data Preservation', () {
    testWidgets('GoalStep respects initialGoal', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GoalStep(
              initialGoal: 'muscle_gain',
              onContinue: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Muscle Gain'), findsOneWidget);
      // Verify checkmark is rendered for the selected goal
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('MetricsStep populates name, age, gender, height, and weight from initialData', (tester) async {
      final initialData = {
        'name': 'Sarah Connor',
        'age': 32,
        'gender': 'female',
        'height_cm': 168.0,
        'weight_kg': 62.0,
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MetricsStep(
              initialData: initialData,
              onBack: () {},
              onContinue: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Sarah Connor'), findsOneWidget);
      expect(find.text('32 yrs'), findsOneWidget);
      expect(find.text('168 cm'), findsOneWidget);
      expect(find.text('62 kg'), findsOneWidget);
    });

    testWidgets('TargetTimelineStep displays maintenance target when goal is maintenance', (tester) async {
      final initialData = {
        'weight_kg': 65.0,
        'goal_type': 'maintenance',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TargetTimelineStep(
              initialData: initialData,
              onBack: () {},
              onContinue: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Maintenance Target'), findsOneWidget);
      expect(find.textContaining('Current: 65.0 kg'), findsOneWidget);
    });

    testWidgets('TargetTimelineStep computes timeline for weight loss', (tester) async {
      final initialData = {
        'weight_kg': 80.0,
        'goal_type': 'weight_loss',
        'target_weight_kg': 75.0,
        'weekly_pace_kg': 0.5,
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TargetTimelineStep(
              initialData: initialData,
              onBack: () {},
              onContinue: (_) {},
            ),
          ),
        ),
      );

      // 5.0 kg loss at 0.5 kg/wk = 10 weeks
      expect(find.text('Plan: 5.0 kg reduction'), findsOneWidget);
      expect(find.text('~10 weeks'), findsOneWidget);
    });

    testWidgets('ActivityDietStep restores selections from initialData', (tester) async {
      final initialData = {
        'activity_level': 'very_active',
        'diet_preference': 'high_protein',
        'workout_frequency': 5,
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActivityDietStep(
              initialData: initialData,
              isSubmitting: false,
              onBack: () {},
              onSubmit: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Very Active'), findsOneWidget);
      expect(find.text('High Protein'), findsOneWidget);
      expect(find.text('5 days/wk'), findsOneWidget);
    });
  });
}

