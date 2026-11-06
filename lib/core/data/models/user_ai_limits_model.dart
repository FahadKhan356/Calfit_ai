import '../../domain/entities/plan_limits.dart';
import '../../domain/entities/user_ai_limits_entity.dart';

class UserAiLimitsModel extends UserAiLimitsEntity {
  const UserAiLimitsModel({
    required super.userId,
    required super.planType,
    required super.dailyChatLimit,
    required super.dailyScanLimit,
    required super.chatsUsedToday,
    required super.scansUsedToday,
    required super.lastResetDate,
    super.dailyPostureLimit = 3,
    super.postureUsedToday = 0,
  });

  factory UserAiLimitsModel.fromJson(Map<String, dynamic> json) {
    int toInt(dynamic val, int fallback) {
      if (val is num) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      return fallback;
    }

    DateTime toDate(dynamic val) {
      if (val is String) {
        return DateTime.tryParse(val) ?? DateTime.now();
      }
      return DateTime.now();
    }

    return UserAiLimitsModel(
      userId: json['user_id']?.toString() ?? '',
      planType: json['plan_type']?.toString() ?? 'free',
      dailyChatLimit:
          toInt(json['daily_chat_limit'], PlanLimits.free.dailyChats),
      dailyScanLimit:
          toInt(json['daily_scan_limit'], PlanLimits.free.dailyScans),
      chatsUsedToday: toInt(json['chats_used_today'], 0),
      scansUsedToday: toInt(json['scans_used_today'], 0),
      dailyPostureLimit:
          toInt(json['daily_posture_limit'], PlanLimits.free.dailyPostureWorkouts),
      postureUsedToday: toInt(json['posture_used_today'], 0),
      lastResetDate: toDate(json['last_reset_date']),
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'plan_type': planType,
        'daily_chat_limit': dailyChatLimit,
        'daily_scan_limit': dailyScanLimit,
        'chats_used_today': chatsUsedToday,
        'scans_used_today': scansUsedToday,
        'daily_posture_limit': dailyPostureLimit,
        'posture_used_today': postureUsedToday,
        'last_reset_date': lastResetDate.toIso8601String().split('T').first,
      };
}
