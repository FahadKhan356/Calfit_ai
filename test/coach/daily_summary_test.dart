import 'package:fitfuel_ai/features/coach/providers/daily_summary_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DailySummary calculations & formatting', () {
    test('calculates correct percentages and formatted labels', () {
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

      expect(summary.caloriesLabel, '411 kcal');
      expect(summary.waterL, '1.5 L');
      expect(summary.proteinLabel, '28 g');

      expect(summary.caloriePercent, 13);
      expect(summary.waterPercent, 50);
      expect(summary.proteinPercent, 20);
    });

    test('handles zero goals without dividing by zero', () {
      final summary = DailySummary(
        caloriesConsumed: 100,
        caloriesGoal: 0,
        waterMl: 0,
        waterGoalMl: 0,
        proteinG: 0,
        proteinGoalG: 0,
        carbsG: 0,
        carbsGoalG: 0,
        fatsG: 0,
        fatsGoalG: 0,
        streakDays: 0,
        lastSyncedAt: DateTime.now(),
      );

      expect(summary.calorieRatio, 0.0);
      expect(summary.waterRatio, 0.0);
      expect(summary.proteinRatio, 0.0);
      expect(summary.caloriePercent, 0);
    });

    test('dailySummaryProvider updates correctly', () {
      final notifier = DailySummaryNotifier.instance;
      notifier.addWaterMl(250);

      expect(notifier.summary.waterMl >= 250, isTrue);
    });

    test('updateFromHomeCache updates all metrics and targets immediately', () {
      final notifier = DailySummaryNotifier.instance;
      notifier.updateFromHomeCache(
        consumedCalories: 739,
        targetCalories: 3011,
        consumedWaterMl: 500,
        targetWaterMl: 2800,
        consumedProtein: 39.0,
        targetProtein: 130.0,
        consumedCarbs: 100.0,
        targetCarbs: 435.0,
        consumedFat: 22.0,
        targetFat: 84.0,
      );

      final s = notifier.summary;
      expect(s.caloriesConsumed, 739);
      expect(s.caloriesGoal, 3011);
      expect(s.waterMl, 500);
      expect(s.waterGoalMl, 2800);
      expect(s.proteinG, 39.0);
      expect(s.proteinGoalG, 130.0);
      expect(s.carbsG, 100.0);
      expect(s.carbsGoalG, 435.0);
      expect(s.fatsG, 22.0);
      expect(s.fatsGoalG, 84.0);
      expect(s.isSyncing, false);
      expect(s.caloriePercent, 25);
      expect(s.proteinPercent, 30);
    });

    test('refresh invokes registered fetcher', () async {
      final notifier = DailySummaryNotifier.instance;
      bool fetcherCalled = false;
      notifier.fetcher = (userId) async {
        fetcherCalled = true;
        return DailySummary.initial().copyWith(caloriesConsumed: 999);
      };

      await notifier.refresh('test-user');
      expect(fetcherCalled, isTrue);
      expect(notifier.summary.caloriesConsumed, 999);
    });
  });
}
