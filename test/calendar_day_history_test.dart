import 'package:fitfuel_ai/core/domain/entities/calendar_tracking.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalendarTracking Unit Tests', () {
    final now = DateTime(2026, 11, 3);
    final key = CalendarTracking.keyOf(now);

    test('CalendarTracking keyOf produces YYYY-MM-DD', () {
      expect(key, '2026-11-03');
    });

    test('waterOn and caloriesOn return logged amounts or 0', () {
      final tracking = CalendarTracking(
        waterByDate: {key: 2750},
        caloriesByDate: {key: 3537},
        targetWaterMl: 2775,
        targetCalories: 3011,
      );

      expect(tracking.waterOn(now), 2750);
      expect(tracking.caloriesOn(now), 3537);

      final otherDay = DateTime(2026, 11, 4);
      expect(tracking.waterOn(otherDay), 0);
      expect(tracking.caloriesOn(otherDay), 0);
    });

    test('waterHitOn and caloriesHitOn correctly evaluate goals', () {
      final tracking = CalendarTracking(
        waterByDate: {key: 2750},
        caloriesByDate: {key: 3537},
        targetWaterMl: 2775,
        targetCalories: 3011,
      );

      // Water 2750 < 2775 -> false
      expect(tracking.waterHitOn(now), isFalse);
      // Calories 3537 >= 3011 -> true
      expect(tracking.caloriesHitOn(now), isTrue);
      // anyHitOn -> true
      expect(tracking.anyHitOn(now), isTrue);

      final reachedTracking = CalendarTracking(
        waterByDate: {key: 2800},
        caloriesByDate: {key: 3050},
        targetWaterMl: 2775,
        targetCalories: 3011,
      );

      expect(reachedTracking.waterHitOn(now), isTrue);
      expect(reachedTracking.caloriesHitOn(now), isTrue);
      expect(reachedTracking.anyHitOn(now), isTrue);
    });
  });
}
