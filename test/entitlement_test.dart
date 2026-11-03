import 'package:fitfuel_ai/core/data/models/subscription_model.dart';
import 'package:fitfuel_ai/core/domain/entities/plan_limits.dart';
import 'package:fitfuel_ai/core/domain/entities/user_ai_limits_entity.dart';
import 'package:fitfuel_ai/core/domain/repositories/ai_quota_repository.dart';
import 'package:fitfuel_ai/core/domain/repositories/subscription_repository.dart';
import 'package:fitfuel_ai/core/services/entitlement_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSubscriptions implements SubscriptionRepository {
  SubscriptionModel? current;
  bool failNext = false;

  @override
  Future<SubscriptionModel?> getUserSubscription(String userId) async {
    if (failNext) {
      throw StateError('offline');
    }
    return current;
  }

  @override
  Future<bool> isSubscribed(String userId) async => current?.isActive ?? false;

  @override
  Future<SubscriptionModel> purchasePackage(
          {required String userId, required String plan}) async =>
      throw UnimplementedError();

  @override
  Future<SubscriptionModel?> restorePurchases(String userId) async => null;

  @override
  Future<void> debugResetToFree(String userId) async {}
}

class _FakeQuota implements AiQuotaRepository {
  String? lastPlan;

  @override
  Future<UserAiLimitsEntity> getLimits(String userId) async =>
      UserAiLimitsEntity.freeDefault(userId);

  @override
  Future<QuotaCheckResult> checkAndConsumeQuota(
          {required String userId, required String quotaType}) async =>
      throw UnimplementedError();

  @override
  Future<void> syncPlanTier(
      {required String userId, required String planType}) async {
    lastPlan = planType;
  }
}

SubscriptionModel _sub(String plan,
        {String status = 'active', DateTime? expiresAt}) =>
    SubscriptionModel(
      id: 's1',
      userId: 'u1',
      plan: plan,
      status: status,
      expiresAt: expiresAt,
    );

void main() {
  late _FakeSubscriptions subs;
  late _FakeQuota quota;
  String? userId;

  EntitlementService build() => EntitlementService(
        subscriptions: subs,
        quota: quota,
        currentUserId: () => userId,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    subs = _FakeSubscriptions();
    quota = _FakeQuota();
    userId = 'u1';
  });

  group('PlanLimits', () {
    test('free vs pro numbers', () {
      expect(PlanLimits.free.dailyScans, 3);
      expect(PlanLimits.free.dailyChats, 3);
      expect(PlanLimits.free.hasUnlimitedScans, false);
      expect(PlanLimits.pro.hasUnlimitedScans, true);
      expect(PlanLimits.pro.dailyChats, 100);
    });

    test('every paid plan id is recognised, free and junk are not', () {
      for (final id in [
        'monthly',
        'premium_monthly',
        'annual',
        'yearly',
        'premium_yearly',
        'lifetime',
        'premium_lifetime',
        'PREMIUM_YEARLY',
      ]) {
        expect(PlanLimits.isPaid(id), true, reason: id);
      }
      expect(PlanLimits.isPaid('free'), false);
      expect(PlanLimits.isPaid(''), false);
      expect(PlanLimits.isPaid('gold'), false);
    });
  });

  group('EntitlementService', () {
    test('starts as free', () {
      final svc = build();
      expect(svc.isPro, false);
      expect(svc.plan, 'free');
      expect(svc.limits.dailyScans, 3);
    });

    test('active subscription -> Pro and quota tier synced', () async {
      subs.current = _sub('premium_yearly',
          expiresAt: DateTime.now().add(const Duration(days: 30)));
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, true);
      expect(svc.plan, 'premium_yearly');
      expect(svc.limits.hasUnlimitedScans, true);
      expect(quota.lastPlan, 'premium_yearly');
    });

    test('lifetime (no expiry) is Pro', () async {
      subs.current = _sub('premium_lifetime');
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, true);
    });

    test('expired or cancelled subscription -> Free and quota downgraded',
        () async {
      subs.current = _sub('premium_monthly',
          expiresAt: DateTime.now().subtract(const Duration(days: 1)));
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, false);
      expect(quota.lastPlan, 'free');

      subs.current = _sub('premium_monthly', status: 'canceled');
      await svc.refresh();
      expect(svc.isPro, false);
    });

    test('no subscription row -> Free', () async {
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, false);
      expect(quota.lastPlan, 'free');
    });

    test('offline refresh keeps the last known Pro status (cache)', () async {
      subs.current = _sub('premium_yearly',
          expiresAt: DateTime.now().add(const Duration(days: 30)));
      await build().refresh();

      // New app launch, no network.
      subs.failNext = true;
      final relaunched = build();
      await relaunched.refresh();
      expect(relaunched.isPro, true);
    });

    test('a cached subscription that has since expired is not Pro offline',
        () async {
      SharedPreferences.setMockInitialValues({
        'entitlement_u1':
            '{"plan":"premium_monthly","expires_at":"${DateTime.now().subtract(const Duration(hours: 1)).toIso8601String()}"}',
      });
      subs.failNext = true;
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, false);
    });

    test('applySubscription flips Pro on instantly and notifies listeners',
        () async {
      final svc = build();
      var notified = 0;
      svc.addListener(() => notified++);

      await svc.applySubscription(_sub('premium_monthly',
          expiresAt: DateTime.now().add(const Duration(days: 30))));
      expect(svc.isPro, true);
      expect(notified, greaterThan(0));

      await svc.applySubscription(null);
      expect(svc.isPro, false);
    });

    test('reset (sign-out) drops Pro so it never leaks to the next account',
        () async {
      subs.current = _sub('premium_yearly');
      final svc = build();
      await svc.refresh();
      expect(svc.isPro, true);

      svc.reset();
      expect(svc.isPro, false);

      // A different user signs in on the same device.
      userId = 'someone-else';
      subs.current = null;
      await svc.refresh();
      expect(svc.isPro, false);
    });
  });
}

