import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/repositories/ai_quota_repository.dart';
import '../../../../core/domain/repositories/subscription_repository.dart';
import '../../../../core/services/entitlement_service.dart';
import '../../../../core/utils/app_error_formatter.dart';

// ── Events ──
abstract class SubscriptionEvent extends Equatable {
  const SubscriptionEvent();
  @override
  List<Object?> get props => [];
}

class CheckSubscriptionStatus extends SubscriptionEvent {
  const CheckSubscriptionStatus(this.userId);
  final String userId;
  @override
  List<Object?> get props => [userId];
}

class PurchasePlanRequested extends SubscriptionEvent {
  const PurchasePlanRequested({required this.userId, required this.plan});
  final String userId;
  final String plan;
  @override
  List<Object?> get props => [userId, plan];
}

class RestorePurchasesRequested extends SubscriptionEvent {
  const RestorePurchasesRequested(this.userId);
  final String userId;
  @override
  List<Object?> get props => [userId];
}

/// Debug builds only: expire the mock subscription to test the Free tier.
class DebugResetToFreeRequested extends SubscriptionEvent {
  const DebugResetToFreeRequested(this.userId);
  final String userId;
  @override
  List<Object?> get props => [userId];
}

// ── States ──
abstract class SubscriptionState extends Equatable {
  const SubscriptionState();
  @override
  List<Object?> get props => [];
}

class SubscriptionInitial extends SubscriptionState {}

class SubscriptionLoading extends SubscriptionState {}

class SubscriptionStatusLoaded extends SubscriptionState {
  const SubscriptionStatusLoaded(this.isPremium, {this.plan});
  final bool isPremium;
  final String? plan;
  @override
  List<Object?> get props => [isPremium, plan];
}

class SubscriptionError extends SubscriptionState {
  const SubscriptionError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

// ── BLoC ──
class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  SubscriptionBloc({
    required SubscriptionRepository subscriptionRepository,
    AiQuotaRepository? aiQuotaRepository,
    EntitlementService? entitlementService,
  })  : _subscriptionRepository = subscriptionRepository,
        _aiQuotaRepository = aiQuotaRepository,
        _entitlementService = entitlementService,
        super(SubscriptionInitial()) {
    on<CheckSubscriptionStatus>(_onCheckSubscriptionStatus);
    on<PurchasePlanRequested>(_onPurchasePlanRequested);
    on<RestorePurchasesRequested>(_onRestorePurchasesRequested);
    on<DebugResetToFreeRequested>(_onDebugResetToFreeRequested);
  }

  final SubscriptionRepository _subscriptionRepository;
  final AiQuotaRepository? _aiQuotaRepository;
  final EntitlementService? _entitlementService;

  Future<void> _onCheckSubscriptionStatus(
      CheckSubscriptionStatus event, Emitter<SubscriptionState> emit) async {
    emit(SubscriptionLoading());
    try {
      final subscription =
          await _subscriptionRepository.getUserSubscription(event.userId);
      final isPremium = subscription?.isActive ?? false;
      await _entitlementService?.applySubscription(subscription);
      emit(SubscriptionStatusLoaded(isPremium,
          plan: isPremium ? subscription?.plan : null));
    } catch (e) {
      emit(SubscriptionError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onPurchasePlanRequested(
      PurchasePlanRequested event, Emitter<SubscriptionState> emit) async {
    emit(SubscriptionLoading());
    try {
      final subscription = await _subscriptionRepository.purchasePackage(
          userId: event.userId, plan: event.plan);
      await _entitlementService?.applySubscription(subscription);
      final quotaRepo = _aiQuotaRepository;
      if (subscription.isActive && quotaRepo != null) {
        try {
          await quotaRepo.syncPlanTier(
            userId: event.userId,
            planType: subscription.plan,
          );
        } catch (_) {}
      }
      emit(SubscriptionStatusLoaded(subscription.isActive,
          plan: subscription.plan));
    } catch (e) {
      emit(SubscriptionError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onRestorePurchasesRequested(
      RestorePurchasesRequested event, Emitter<SubscriptionState> emit) async {
    emit(SubscriptionLoading());
    try {
      final subscription =
          await _subscriptionRepository.restorePurchases(event.userId);
      if (subscription != null) {
        await _entitlementService?.applySubscription(subscription);
      }
      final quotaRepo = _aiQuotaRepository;
      if ((subscription?.isActive ?? false) && quotaRepo != null) {
        try {
          await quotaRepo.syncPlanTier(
            userId: event.userId,
            planType: subscription!.plan,
          );
        } catch (_) {}
      }
      emit(SubscriptionStatusLoaded(subscription?.isActive ?? false,
          plan: subscription?.plan));
    } catch (e) {
      emit(SubscriptionError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onDebugResetToFreeRequested(DebugResetToFreeRequested event,
      Emitter<SubscriptionState> emit) async {
    emit(SubscriptionLoading());
    try {
      await _subscriptionRepository.debugResetToFree(event.userId);
      await _entitlementService?.applySubscription(null);
      final quotaRepo = _aiQuotaRepository;
      if (quotaRepo != null) {
        try {
          await quotaRepo.syncPlanTier(userId: event.userId, planType: 'free');
        } catch (_) {}
      }
      emit(const SubscriptionStatusLoaded(false));
    } catch (e) {
      emit(SubscriptionError(AppErrorFormatter.format(e)));
    }
  }
}
