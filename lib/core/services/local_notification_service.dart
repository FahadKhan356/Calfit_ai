import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';

enum NotificationType {
  streak,
  hydration,
  workout,
  meal,
  achievement,
  milestone,
  general,
}

class NotificationHistoryItem {
  NotificationHistoryItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.payload,
  });

  factory NotificationHistoryItem.fromJson(Map<String, dynamic> json) {
    NotificationType parseType(String? val) {
      switch (val) {
        case 'streak':
          return NotificationType.streak;
        case 'hydration':
          return NotificationType.hydration;
        case 'workout':
          return NotificationType.workout;
        case 'meal':
          return NotificationType.meal;
        case 'achievement':
          return NotificationType.achievement;
        case 'milestone':
          return NotificationType.milestone;
        default:
          return NotificationType.general;
      }
    }

    return NotificationHistoryItem(
      id: json['id'] as String? ?? 'notif_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'FitFuel AI Notification',
      body: json['body'] as String? ?? '',
      type: parseType(json['type'] as String?),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      isRead: json['isRead'] as bool? ?? false,
      payload: json['payload'] as String?,
    );
  }

  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final DateTime timestamp;
  bool isRead;
  final String? payload;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.name,
        'timestamp': timestamp.toIso8601String(),
        'isRead': isRead,
        'payload': payload,
      };

  IconData get icon {
    switch (type) {
      case NotificationType.streak:
        return Icons.local_fire_department_rounded;
      case NotificationType.hydration:
        return Icons.water_drop_rounded;
      case NotificationType.workout:
        return Icons.fitness_center_rounded;
      case NotificationType.meal:
        return Icons.restaurant_rounded;
      case NotificationType.achievement:
        return Icons.emoji_events_rounded;
      case NotificationType.milestone:
        return Icons.trending_up_rounded;
      case NotificationType.general:
        return Icons.notifications_rounded;
    }
  }

  Color get iconColor {
    switch (type) {
      case NotificationType.streak:
        return const Color(AppColors.streakOrange);
      case NotificationType.hydration:
        return const Color(AppColors.secondary);
      case NotificationType.workout:
        return const Color(0xFFEF4444);
      case NotificationType.meal:
        return const Color(AppColors.primary);
      case NotificationType.achievement:
        return const Color(AppColors.xpGold);
      case NotificationType.milestone:
        return const Color(AppColors.success);
      case NotificationType.general:
        return const Color(0xFF6366F1);
    }
  }

  Color get iconBg {
    switch (type) {
      case NotificationType.streak:
        return const Color(0xFFFFF0DE);
      case NotificationType.hydration:
        return const Color(0xFFE0F2FE);
      case NotificationType.workout:
        return const Color(0xFFFFEDE6);
      case NotificationType.meal:
        return const Color(0xFFDBEAFE);
      case NotificationType.achievement:
        return const Color(0xFFFEF3C7);
      case NotificationType.milestone:
        return const Color(0xFFD1FAE5);
      case NotificationType.general:
        return const Color(0xFFEEF2FF);
    }
  }

  String get timeAgo {
    final now = DateTime.now();
    final diff = now.difference(timestamp);

    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
    }
  }
}

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  static const String _storageKey = 'fitfuel_real_notifications_history';
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  /// Initializes FlutterLocalNotificationsPlugin for iOS and Android
  Future<void> init() async {
    if (_isInitialized) return;

    // Android settings
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS Darwin settings
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          debugPrint('[LocalNotificationService] onDidReceiveNotificationResponse: ${response.payload}');
        },
      );

      // Create Android Notification Channel
      const androidChannel = AndroidNotificationChannel(
        'fitfuel_main_channel',
        'FitFuel AI Notifications',
        description: 'Workout, meal, water, and fitness reminders',
        importance: Importance.high,
        playSound: true,
      );

      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(androidChannel);
      }

      _isInitialized = true;
      debugPrint('[LocalNotificationService] Initialized successfully');

      // Seed initial welcoming notifications if first launch
      await _seedWelcomeNotificationsIfEmpty();
    } catch (e) {
      debugPrint('[LocalNotificationService] Initialization error: $e');
    }
  }

  /// Triggers a real local notification (system banner + sound) and saves to history
  Future<void> showNotification({
    required String title,
    required String body,
    NotificationType type = NotificationType.general,
    String? payload,
    int? id,
  }) async {
    final notifId = id ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    const androidDetails = AndroidNotificationDetails(
      'fitfuel_main_channel',
      'FitFuel AI Notifications',
      channelDescription: 'Workout, meal, water, and fitness reminders',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      playSound: true,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _notificationsPlugin.show(
        notifId,
        title,
        body,
        notificationDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] show error: $e');
    }

    // Save to persistent notification history
    await _addHistory(NotificationHistoryItem(
      id: notifId.toString(),
      title: title,
      body: body,
      type: type,
      timestamp: DateTime.now(),
      isRead: false,
      payload: payload,
    ));
  }

  // ── Pre-configured Event Helpers ──────────────────────────────────────────

  /// Triggered when user completes workout reps
  Future<void> triggerWorkoutCompletedNotification({
    required String exerciseName,
    required int reps,
    required int sets,
    required double caloriesBurned,
  }) async {
    await showNotification(
      title: 'Workout Logged! 🔥',
      body: 'Outstanding work! You completed $sets sets of $reps reps on $exerciseName and burned ${caloriesBurned.round()} kcal.',
      type: NotificationType.workout,
      payload: '/profile',
    );
  }

  /// Triggered when a meal is logged
  Future<void> triggerMealLoggedNotification({
    required String mealType,
    required String foodName,
    required int calories,
  }) async {
    final capitalized = mealType.isNotEmpty
        ? '${mealType[0].toUpperCase()}${mealType.substring(1)}'
        : 'Meal';
    await showNotification(
      title: '$capitalized Logged 🥗',
      body: 'Added $foodName ($calories kcal) to your daily nutrition diary.',
      type: NotificationType.meal,
      payload: '/meal-tracking',
    );
  }

  /// Triggered when water is logged
  Future<void> triggerWaterLoggedNotification({
    required int loggedMl,
    required int currentTotalMl,
    required int targetMl,
  }) async {
    final pct = targetMl > 0 ? ((currentTotalMl / targetMl) * 100).round() : 0;
    final message = currentTotalMl >= targetMl
        ? '🎉 Congratulations! You reached 100% of your daily water intake goal ($targetMl ml)!'
        : 'Drank $loggedMl ml water! Daily progress: $currentTotalMl / $targetMl ml ($pct%).';

    await showNotification(
      title: 'Hydration Tracked 💧',
      body: message,
      type: NotificationType.hydration,
      payload: '/water-tracker',
    );
  }

  /// Triggered for daily streak milestone
  Future<void> triggerStreakNotification({required int streakDays}) async {
    await showNotification(
      title: 'Streak Active! 🔥',
      body: 'You are on a $streakDays-day health streak! Keep the momentum strong.',
      type: NotificationType.streak,
      payload: '/',
    );
  }

  // ── History Persistence & Management ─────────────────────────────────────

  Future<List<NotificationHistoryItem>> getHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      if (jsonStr == null || jsonStr.isEmpty) {
        return [];
      }
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(NotificationHistoryItem.fromJson)
          .toList();
    } catch (e) {
      debugPrint('[LocalNotificationService] getHistory error: $e');
      return [];
    }
  }

  Future<void> markAsRead(String id) async {
    final list = await getHistory();
    for (final item in list) {
      if (item.id == id) {
        item.isRead = true;
        break;
      }
    }
    await _saveHistory(list);
  }

  Future<void> markAllAsRead() async {
    final list = await getHistory();
    for (final item in list) {
      item.isRead = true;
    }
    await _saveHistory(list);
  }

  Future<void> deleteNotification(String id) async {
    final list = await getHistory();
    list.removeWhere((item) => item.id == id);
    await _saveHistory(list);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _addHistory(NotificationHistoryItem item) async {
    final list = await getHistory();
    list.insert(0, item);
    // Keep at most 50 recent notifications
    if (list.length > 50) {
      list.removeRange(50, list.length);
    }
    await _saveHistory(list);
  }

  Future<void> _saveHistory(List<NotificationHistoryItem> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map((e) => e.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('[LocalNotificationService] _saveHistory error: $e');
    }
  }

  Future<void> _seedWelcomeNotificationsIfEmpty() async {
    final history = await getHistory();
    if (history.isNotEmpty) return;

    final initialItems = [
      NotificationHistoryItem(
        id: 'seed_streak',
        title: 'Streak Reminder',
        body: 'Welcome to FitFuel AI! Log your first meal or workout today to begin your streak.',
        type: NotificationType.streak,
        timestamp: DateTime.now().subtract(const Duration(minutes: 30)),
        isRead: false,
      ),
      NotificationHistoryItem(
        id: 'seed_hydration',
        title: 'Hydration Alert',
        body: 'Time to drink water! Staying hydrated boosts your daily metabolic rate and energy.',
        type: NotificationType.hydration,
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        isRead: false,
      ),
      NotificationHistoryItem(
        id: 'seed_achievement',
        title: 'Welcome Badge Unlocked',
        body: 'You successfully set up your FitFuel AI account. Get ready to conquer your fitness goals!',
        type: NotificationType.achievement,
        timestamp: DateTime.now().subtract(const Duration(hours: 5)),
        isRead: true,
      ),
    ];

    await _saveHistory(initialItems);
  }
}
