import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models/subscription_model.dart';
import '../domain/entities/plan_limits.dart';
import '../domain/repositories/ai_quota_repository.dart';
import '../domain/repositories/subscription_repository.dart';

/// App-wide "is this user Pro?" answer.
///
/// Every gate in the UI (micronutrients, scan badge, paywall CTA…) reads
/// [isPro] from here instead of querying Supabase on its own, so there is one
/// place to change when the real store/webhook integration lands.
///
/// How it stays correct:
/// * On launch the last known entitlement is read from disk, so Pro users
///   never see a locked UI flash while the network call is in flight.
/// * Then the `subscriptions` row is fetched (the table RevenueCat's webhook
///   will write to) and the cache + daily-quota tier are re-synced. If that
///   fails (offline) the cached value is kept.
/// * A cached subscription with a past `expires_at` stops counting as Pro
///   immediately, even offline.
/// * Auth changes reset / reload it, so one account's Pro never leaks to the
///   next account on the same device.
class EntitlementService extends ChangeNotifier {
  EntitlementService({
    required SubscriptionRepository subscriptions,
    required AiQuotaRepository quota,
    String? Function()? currentUserId,
  })  : _subscriptions = subscriptions,
        _quota = quota,
        _currentUserId = currentUserId ?? _supabaseUserId;

  final SubscriptionRepository _subscriptions;
  final AiQuotaRepository _quota;
  final String? Function() _currentUserId;

  StreamSubscription<AuthState>? _authSub;
  String? _loadedForUser;
  String _plan = 'free';
  DateTime? _expiresAt;

  static String? _supabaseUserId() =>
      Supabase.instance.client.auth.currentUser?.id;

  /// True while the user holds an active, unexpired paid plan.
  bool get isPro =>
      PlanLimits.isPaid(_plan) &&
      (_expiresAt == null || _expiresAt!.isAfter(DateTime.now()));

  /// Active plan id (`free` when not Pro).
  String get plan => isPro ? _plan : 'free';

  /// Limits that apply to the current user.
  PlanLimits get limits => isPro ? PlanLimits.pro : PlanLimits.free;

  /// Begins following auth state. Call once after dependencies are ready.
  void start() {
    _authSub?.cancel();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final user = data.session?.user;
      if (user == null) {
        reset();
      } else if (user.id != _loadedForUser) {
        unawaited(refresh());
      }
    });
    if (_currentUserId() != null) {
      unawaited(refresh());
    }
  }

  /// Reloads the entitlement from cache, then from the `subscriptions` table.
  Future<void> refresh() async {
    final userId = _currentUserId();
    if (userId == null) {
      reset();
      return;
    }

    if (_loadedForUser != userId) {
      _loadedForUser = userId;
      _plan = 'free';
      _expiresAt = null;
      await _loadCache(userId);
      notifyListeners();
    }

    try {
      final subscription = await _subscriptions.getUserSubscription(userId);
      _apply(subscription);
      await _persist(userId);
      // Keeps the local/remote daily-limit row in step with the real plan,
      // including downgrading an expired subscriber back to Free.
      await _quota.syncPlanTier(userId: userId, planType: plan);
    } on Object catch (e) {
      debugPrint('EntitlementService: refresh failed, keeping cache ($e)');
    }
    notifyListeners();
  }

  /// Applies a subscription the app just obtained (purchase / restore / reset).
  Future<void> applySubscription(SubscriptionModel? subscription) async {
    final userId = _currentUserId() ?? subscription?.userId;
    _apply(subscription);
    if (userId != null) {
      _loadedForUser = userId;
      await _persist(userId);
    }
    notifyListeners();
  }

  /// Clears everything (sign-out).
  void reset() {
    _loadedForUser = null;
    _plan = 'free';
    _expiresAt = null;
    notifyListeners();
  }

  void _apply(SubscriptionModel? subscription) {
    if (subscription != null && subscription.isActive) {
      _plan = subscription.plan;
      _expiresAt = subscription.expiresAt;
    } else {
      _plan = 'free';
      _expiresAt = null;
    }
  }

  String _cacheKey(String userId) => 'entitlement_$userId';

  Future<void> _loadCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(userId));
      if (raw == null) {
        return;
      }
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _plan = map['plan'] as String? ?? 'free';
      final expires = map['expires_at'] as String?;
      _expiresAt = expires == null ? null : DateTime.tryParse(expires);
    } on Object catch (_) {}
  }

  Future<void> _persist(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey(userId),
        jsonEncode({
          'plan': _plan,
          'expires_at': _expiresAt?.toIso8601String(),
        }),
      );
    } on Object catch (_) {}
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

