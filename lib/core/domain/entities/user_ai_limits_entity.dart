import 'package:equatable/equatable.dart';

import 'plan_limits.dart';

/// Entity representing daily AI quotas and usage consumption.
class UserAiLimitsEntity extends Equatable {
  const UserAiLimitsEntity({
    required this.userId,
    required this.planType,
    required this.dailyChatLimit,
    required this.dailyScanLimit,
    required this.chatsUsedToday,
    required this.scansUsedToday,
    required this.lastResetDate,
    this.dailyPostureLimit = 3,
    this.postureUsedToday = 0,
  });

  final String userId;
  final String planType; // 'free', 'monthly', 'annual', 'lifetime'
  final int dailyChatLimit;
  final int dailyScanLimit;
  final int chatsUsedToday;
  final int scansUsedToday;
  final DateTime lastResetDate;
  final int dailyPostureLimit;
  final int postureUsedToday;

  int get chatsRemaining => (dailyChatLimit - chatsUsedToday).clamp(0, dailyChatLimit);
  int get scansRemaining => (dailyScanLimit - scansUsedToday).clamp(0, dailyScanLimit);
  int get postureRemaining => (dailyPostureLimit - postureUsedToday).clamp(0, dailyPostureLimit);

  bool get isChatLimitReached => chatsUsedToday >= dailyChatLimit;
  bool get isScanLimitReached => scansUsedToday >= dailyScanLimit;
  bool get isPostureLimitReached => postureUsedToday >= dailyPostureLimit;

  /// True when the plan has no daily cap on AI food scans (Pro).
  bool get isScanUnlimited => dailyScanLimit >= kUnlimitedQuota;

  /// True when the plan has no daily cap on AI posture coach workouts (Pro).
  bool get isPostureUnlimited => dailyPostureLimit >= kUnlimitedQuota;

  bool get isPremium => PlanLimits.isPaid(planType);

  UserAiLimitsEntity copyWith({
    String? userId,
    String? planType,
    int? dailyChatLimit,
    int? dailyScanLimit,
    int? chatsUsedToday,
    int? scansUsedToday,
    DateTime? lastResetDate,
    int? dailyPostureLimit,
    int? postureUsedToday,
  }) {
    return UserAiLimitsEntity(
      userId: userId ?? this.userId,
      planType: planType ?? this.planType,
      dailyChatLimit: dailyChatLimit ?? this.dailyChatLimit,
      dailyScanLimit: dailyScanLimit ?? this.dailyScanLimit,
      chatsUsedToday: chatsUsedToday ?? this.chatsUsedToday,
      scansUsedToday: scansUsedToday ?? this.scansUsedToday,
      lastResetDate: lastResetDate ?? this.lastResetDate,
      dailyPostureLimit: dailyPostureLimit ?? this.dailyPostureLimit,
      postureUsedToday: postureUsedToday ?? this.postureUsedToday,
    );
  }

  factory UserAiLimitsEntity.freeDefault(String userId) => UserAiLimitsEntity(
        userId: userId,
        planType: 'free',
        dailyChatLimit: PlanLimits.free.dailyChats,
        dailyScanLimit: PlanLimits.free.dailyScans,
        dailyPostureLimit: PlanLimits.free.dailyPostureWorkouts,
        chatsUsedToday: 0,
        scansUsedToday: 0,
        postureUsedToday: 0,
        lastResetDate: DateTime.now(),
      );

  @override
  List<Object?> get props => [
        userId,
        planType,
        dailyChatLimit,
        dailyScanLimit,
        chatsUsedToday,
        scansUsedToday,
        lastResetDate,
        dailyPostureLimit,
        postureUsedToday,
      ];
}

/// Result of an atomic check-and-consume quota operation.
class QuotaCheckResult extends Equatable {
  const QuotaCheckResult({
    required this.allowed,
    required this.quotaType,
    required this.usedToday,
    required this.dailyLimit,
    required this.remaining,
    required this.planType,
  });

  final bool allowed;
  final String quotaType; // 'chat', 'scan', or 'posture'
  final int usedToday;
  final int dailyLimit;
  final int remaining;
  final String planType;

  @override
  List<Object?> get props => [
        allowed,
        quotaType,
        usedToday,
        dailyLimit,
        remaining,
        planType,
      ];
}
