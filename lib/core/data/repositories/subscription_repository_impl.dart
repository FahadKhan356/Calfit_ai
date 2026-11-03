import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../constants/app_constants.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../datasources/supabase_remote_datasource.dart';
import '../models/subscription_model.dart';

class SubscriptionRepositoryImpl implements SubscriptionRepository {

  SubscriptionRepositoryImpl(this._dataSource);
  final SupabaseRemoteDataSource _dataSource;
  bool _revenueCatConfigured = false;

  /// A real store (RevenueCat) is wired up: key present and dev mode off.
  bool get _storeConfigured =>
      !AppConstants.subscriptionDevelopmentMode &&
      AppConstants.revenueCatApiKey.trim().isNotEmpty;

  /// Free "pretend" purchases are DEBUG-ONLY. A release build without a
  /// RevenueCat key must never hand out Pro for free.
  bool get _useMockPurchases => kDebugMode && !_storeConfigured;

  void _ensurePurchasesAvailable() {
    if (!_useMockPurchases && !_storeConfigured) {
      throw StateError(
          'Subscriptions are not available yet. Please try again later.');
    }
  }

  /// Configures RevenueCat only when a production API key is available.
  Future<void> initialize({required String userId}) async {
    if (!_storeConfigured || _revenueCatConfigured) return;
    await Purchases.configure(
        PurchasesConfiguration(AppConstants.revenueCatApiKey)
          ..appUserID = userId);
    _revenueCatConfigured = true;
  }

  @override
  Future<SubscriptionModel?> getUserSubscription(String userId) =>
      _dataSource.getSubscription(userId);

  @override
  Future<bool> isSubscribed(String userId) async =>
      (await getUserSubscription(userId))?.isActive ?? false;

  @override
  Future<SubscriptionModel> purchasePackage(
      {required String userId, required String plan}) async {
    _ensurePurchasesAvailable();
    if (_useMockPurchases) {
      return _activateMockPremium(userId: userId, plan: plan);
    }
    await initialize(userId: userId);
    final packages =
        (await Purchases.getOfferings()).current?.availablePackages ??
            const <Package>[];
    Package? selectedPackage;
    for (final package in packages) {
      if (package.identifier == plan) {
        selectedPackage = package;
        break;
      }
    }
    selectedPackage ??= packages.isNotEmpty ? packages.first : null;
    if (selectedPackage == null) {
      throw StateError('No RevenueCat package is configured for $plan.');
    }
    await Purchases.purchasePackage(selectedPackage);
    return _saveActiveSubscription(userId: userId, plan: plan);
  }

  @override
  Future<SubscriptionModel?> restorePurchases(String userId) async {
    _ensurePurchasesAvailable();
    if (_useMockPurchases) {
      // Debug mock: "restoring" only succeeds if a subscription already exists
      // for this user, instead of silently granting Pro.
      final existing = await getUserSubscription(userId);
      return (existing?.isActive ?? false) ? existing : null;
    }
    await initialize(userId: userId);
    final customerInfo = await Purchases.restorePurchases();
    if (customerInfo.entitlements.active.isEmpty) return null;
    return _saveActiveSubscription(userId: userId, plan: 'premium_yearly');
  }

  @override
  Future<void> debugResetToFree(String userId) async {
    if (!kDebugMode) {
      throw StateError('debugResetToFree is only available in debug builds.');
    }
    await _dataSource.saveSubscription({
      'user_id': userId,
      'plan': 'free',
      'status': 'expired',
    });
  }

  /// Local-development fallback: writes the same Supabase record without a store transaction.
  /// Only reachable in debug builds (see [_useMockPurchases]).
  Future<SubscriptionModel> _activateMockPremium(
          {required String userId, required String plan}) =>
      _saveActiveSubscription(userId: userId, plan: plan);

  Future<SubscriptionModel> _saveActiveSubscription(
      {required String userId, required String plan}) async {
    final now = DateTime.now().toUtc();
    final expiresAt = plan == 'premium_lifetime'
        ? null
        : now.add(plan == 'premium_monthly'
            ? const Duration(days: 30)
            : const Duration(days: 365));
    await _dataSource.saveSubscription({
      'user_id': userId,
      'plan': plan,
      'status': 'active',
      'started_at': now.toIso8601String(),
      if (expiresAt != null) 'expires_at': expiresAt.toIso8601String()
    });
    return (await getUserSubscription(userId)) ??
        SubscriptionModel(
            id: userId,
            userId: userId,
            plan: plan,
            status: 'active',
            startedAt: now,
            expiresAt: expiresAt);
  }
}
