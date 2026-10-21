import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';

const Map<String, double> kExerciseMET = {
  'Squat': 5.0,
  'Push-up': 3.8,
  'Lunge': 4.0,
  'Plank': 3.0,
  'Bicep Curl': 3.2,
  'Shoulder Press': 4.0,
  'Deadlift': 6.0,
  'Pull-up': 8.0,
  'Lateral Raise': 3.0,
  'Sit-up': 3.5,
};

/// Base calories burned per single rep (calibrated from sports science data)
const Map<String, double> kExerciseCaloriesPerRep = {
  'Squat': 0.48,
  'Deadlift': 0.60,
  'Pull-up': 0.65,
  'Push-up': 0.38,
  'Lunge': 0.42,
  'Bicep Curl': 0.35,
  'Shoulder Press': 0.38,
  'Lateral Raise': 0.28,
  'Sit-up': 0.32,
};

class CaloriesCalculator {
  static const Map<String, double> _met = kExerciseMET;
  static const Map<String, double> _repKcal = kExerciseCaloriesPerRep;

  // ── Calculate calories burned ──────────────────────────────────────
  static double calculate({
    required String exerciseName,
    required int sets,
    required int reps,
    required int durationSeconds,
    required double userWeightKg,
  }) {
    final weight = userWeightKg > 0 ? userWeightKg : 70.0;
    final weightFactor = weight / 70.0;
    final met = _met[exerciseName] ?? 4.0;

    double calories = 0.0;
    if (exerciseName == 'Plank') {
      // Plank is isometric time-based: MET * Weight * Hours
      final duration = durationSeconds > 0 ? durationSeconds : (reps * 3);
      final hours = duration / 3600.0;
      calories = met * weight * hours;
    } else {
      // Rep-based: reps * cal_per_rep * weightFactor + time-based metabolic burn
      final calPerRep = _repKcal[exerciseName] ?? 0.35;
      final repBurn = reps * calPerRep * weightFactor;

      // Active duration burn (rest + mechanical time)
      final activeSeconds = durationSeconds > 0 ? durationSeconds : (reps * 3 + (sets > 1 ? (sets - 1) * 45 : 0));
      final hours = activeSeconds / 3600.0;
      final timeBurn = met * weight * hours * 0.4;

      calories = repBurn + timeBurn;
    }

    // Realistic floor: if any reps or meaningful seconds were done, ensure minimum display
    if (calories < 0.1 && (reps > 0 || durationSeconds > 5)) {
      calories = reps > 0 ? (reps * 0.30 * weightFactor) : 1.0;
    }

    return double.parse(calories.toStringAsFixed(1));
  }

  // ── Save session to Local Cache + Supabase ─────────────────────────
  static Future<bool> saveSession({
    required String exerciseName,
    required int sets,
    required int reps,
    required int durationSeconds,
    required double userWeightKg,
  }) async {
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final calories = calculate(
        exerciseName: exerciseName,
        sets: sets,
        reps: reps,
        durationSeconds: durationSeconds,
        userWeightKg: userWeightKg,
      );

      final sessionData = {
        'id': 'local_${DateTime.now().millisecondsSinceEpoch}',
        'exercise_name': exerciseName,
        'sets_completed': sets,
        'reps_completed': reps,
        'duration_seconds': durationSeconds,
        'calories_burned': calories,
        'met_value': _met[exerciseName] ?? 4.0,
        'session_date': today,
        'created_at': DateTime.now().toIso8601String(),
      };

      // 1. Save to SharedPreferences (Guaranteed instant offline persistence)
      await _saveToLocalCache(sessionData, today, calories);

      // 2. Sync to Supabase if signed in
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        try {
          await Supabase.instance.client.from('workout_sessions').insert({
            'user_id': userId,
            'exercise_name': exerciseName,
            'sets_completed': sets,
            'reps_completed': reps,
            'duration_seconds': durationSeconds,
            'calories_burned': calories,
            'met_value': _met[exerciseName] ?? 4.0,
            'session_date': today,
          });
        } catch (e) {
          debugPrint('[CaloriesCalculator] Supabase sync notice (offline/schema): $e');
        }
      }

      // 3. Notify all listeners (Home Screen calorie ring, BurnedCaloriesCard, etc.)
      HomeDataRefreshNotifier.instance.refresh();

      return true;
    } catch (e) {
      debugPrint('[CaloriesCalculator] saveSession error: $e');
      return false;
    }
  }

  static Future<void> _saveToLocalCache(
      Map<String, dynamic> session, String dateKey, double addedCalories) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'workout_sessions_$dateKey';
      final existingJson = prefs.getString(key);
      List<dynamic> list = [];
      if (existingJson != null && existingJson.isNotEmpty) {
        try {
          list = jsonDecode(existingJson) as List<dynamic>;
        } catch (_) {}
      }
      list.insert(0, session);
      await prefs.setString(key, jsonEncode(list));

      // Update total burned today in prefs
      final totalKey = 'today_burned_calories_$dateKey';
      final currentTotal = prefs.getDouble(totalKey) ?? 0.0;
      await prefs.setDouble(totalKey, currentTotal + addedCalories);
    } catch (e) {
      debugPrint('[CaloriesCalculator] _saveToLocalCache error: $e');
    }
  }

  // ── Fetch today's total burned calories ────────────────────────────
  static Future<double> fetchTodayBurned() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    double localTotal = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      localTotal = prefs.getDouble('today_burned_calories_$today') ?? 0.0;
    } catch (_) {}

    // Check Supabase if signed in
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final rows = await Supabase.instance.client
            .from('workout_sessions')
            .select('calories_burned')
            .eq('user_id', userId)
            .eq('session_date', today);

        double supabaseTotal = 0;
        for (final row in (rows as List)) {
          supabaseTotal += (row['calories_burned'] as num? ?? 0).toDouble();
        }

        // Return whichever is higher (combining or freshest synced value)
        if (supabaseTotal > localTotal) {
          return double.parse(supabaseTotal.toStringAsFixed(1));
        }
      }
    } catch (e) {
      debugPrint('[CaloriesCalculator] fetchTodayBurned remote notice: $e');
    }

    return double.parse(localTotal.toStringAsFixed(1));
  }

  // ── Fetch today's sessions list ────────────────────────────────────
  static Future<List<Map<String, dynamic>>> fetchTodaySessions() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final localSessions = <Map<String, dynamic>>[];

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('workout_sessions_$today');
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map) {
            localSessions.add(Map<String, dynamic>.from(item));
          }
        }
      }
    } catch (_) {}

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final rows = await Supabase.instance.client
            .from('workout_sessions')
            .select()
            .eq('user_id', userId)
            .eq('session_date', today)
            .order('created_at', ascending: false);

        final remoteList = List<Map<String, dynamic>>.from(rows as List);
        if (remoteList.length >= localSessions.length && remoteList.isNotEmpty) {
          return remoteList;
        }
      }
    } catch (e) {
      debugPrint('[CaloriesCalculator] fetchTodaySessions remote notice: $e');
    }

    return localSessions;
  }
}
