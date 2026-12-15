import 'dart:async';

import 'package:fitfuel_ai/core/domain/entities/plan_limits.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/utils/app_error_formatter.dart';
import 'package:fitfuel_ai/features/subscription/presentation/bloc/subscription_bloc.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  String _selectedPlan = 'premium_yearly';

  /// True only after the user pressed Buy / Restore, so merely opening the
  /// screen as an existing Pro user does not trigger the "welcome" flow.
  bool _actionInFlight = false;
  String _actionLabel = 'purchase';

  void _onSubscriptionState(BuildContext context, SubscriptionState state) {
    if (!_actionInFlight) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    if (state is SubscriptionError) {
      _actionInFlight = false;
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: state.message,
      );
    } else if (state is SubscriptionStatusLoaded) {
      _actionInFlight = false;
      if (state.isPremium) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'You are Pro now. Enjoy unlimited AI scans!',
                style: CFType.title(
                  13,
                  color: CF.onVolt,
                  weight: FontWeight.w700,
                ),
              ),
              backgroundColor: CF.volt,
              behavior: SnackBarBehavior.floating,
            ),
          );
        unawaited(Navigator.of(context).maybePop());
      } else if (_actionLabel == 'restore') {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('No active subscription found to restore.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    unawaited(_animController.forward());
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      context.read<SubscriptionBloc>().add(CheckSubscriptionStatus(userId));
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Widget _staggered({
    required Widget child,
    required double start,
    required double end,
    double offsetY = 16,
  }) {
    final animation = CurvedAnimation(
      parent: _animController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        return Transform.translate(
          offset: Offset(0, offsetY * (1 - t)),
          child: Opacity(opacity: t, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final subscriptionState = context.watch<SubscriptionBloc>().state;
    final isLoading = subscriptionState is SubscriptionLoading;
    final isPremium = subscriptionState is SubscriptionStatusLoaded &&
        subscriptionState.isPremium;

    return BlocListener<SubscriptionBloc, SubscriptionState>(
      listener: _onSubscriptionState,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(
            children: [
              CFScreenHeader(
                title: 'UPGRADE',
                subtitle: 'CALFIT MEMBERSHIP',
                onBack: () => Navigator.of(context).maybePop(),
                actions: const [CFTag('PRO')],
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    CF.pagePad,
                    8,
                    CF.pagePad,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Hero Banner ──
                      _staggered(
                        start: 0,
                        end: 0.25,
                        child: _HeroCard(isPremium: isPremium),
                      ),

                      const SizedBox(height: 24),

                      // ── Feature Highlights ──
                      _staggered(
                        start: 0.14,
                        end: 0.40,
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CFSectionHeader('PRO PERFORMANCE'),
                            _FeatureChecklistCard(),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ── Free vs Pro Comparison ──
                      _staggered(
                        start: 0.24,
                        end: 0.52,
                        child: const _PlanComparisonCard(),
                      ),

                      const SizedBox(height: 28),

                      // ── Plan Selection ──
                      _staggered(
                        start: 0.34,
                        end: 0.62,
                        child: const CFSectionHeader('CHOOSE YOUR PLAN'),
                      ),
                      _staggered(
                        start: 0.38,
                        end: 0.68,
                        child: _PlanCard(
                          title: 'Annual Premium',
                          price: r'$4.99',
                          period: '/mo',
                          selected: _selectedPlan == 'premium_yearly',
                          tag: 'BEST VALUE',
                          subline: 'SAVE 50% · 7-DAY FREE TRIAL',
                          onTap: () =>
                              setState(() => _selectedPlan = 'premium_yearly'),
                        ),
                      ),
                      const SizedBox(height: CF.gap),
                      _staggered(
                        start: 0.44,
                        end: 0.74,
                        child: _PlanCard(
                          title: 'Monthly Access',
                          price: r'$9.99',
                          period: '/mo',
                          selected: _selectedPlan == 'premium_monthly',
                          subline: 'FLEXIBLE BILLING',
                          onTap: () =>
                              setState(() => _selectedPlan = 'premium_monthly'),
                        ),
                      ),
                      const SizedBox(height: CF.gap),
                      _staggered(
                        start: 0.50,
                        end: 0.80,
                        child: _PlanCard(
                          title: 'Lifetime Legend',
                          price: r'$99.99',
                          period: 'once',
                          selected: _selectedPlan == 'premium_lifetime',
                          subline: 'ONE TIME · PAY ONCE FOREVER',
                          onTap: () => setState(
                            () => _selectedPlan = 'premium_lifetime',
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── Trust Card ──
                      _staggered(
                        start: 0.58,
                        end: 0.86,
                        child: const _TrustBadgeCard(),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Sticky CTA Footer ──
              Container(
                padding: const EdgeInsets.fromLTRB(CF.pagePad, 12, CF.pagePad, 12),
                decoration: BoxDecoration(
                  color: c.bg,
                  border: Border(top: BorderSide(color: c.borderSubtle)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CFButton(
                      label: isLoading
                          ? 'Activating Premium...'
                          : isPremium
                              ? 'Premium Active'
                              : _selectedPlan == 'premium_yearly'
                                  ? 'Start 7-Day Free Trial'
                                  : 'Continue',
                      icon: isPremium
                          ? Icons.check_circle_rounded
                          : Icons.arrow_forward_rounded,
                      loading: isLoading,
                      onPressed: isLoading || isPremium
                          ? null
                          : () {
                              final userId =
                                  Supabase.instance.client.auth.currentUser?.id;
                              if (userId == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please sign in before starting a trial.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              _actionInFlight = true;
                              _actionLabel = 'purchase';
                              context.read<SubscriptionBloc>().add(
                                    PurchasePlanRequested(
                                      userId: userId,
                                      plan: _selectedPlan,
                                    ),
                                  );
                            },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: isLoading
                              ? null
                              : () {
                                  final userId = Supabase
                                      .instance.client.auth.currentUser?.id;
                                  if (userId == null) {
                                    return;
                                  }
                                  _actionInFlight = true;
                                  _actionLabel = 'restore';
                                  context
                                      .read<SubscriptionBloc>()
                                      .add(RestorePurchasesRequested(userId));
                                },
                          style: TextButton.styleFrom(
                            foregroundColor: c.textMuted,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'RESTORE PURCHASES',
                            style: CFType.label(
                              color: c.textMuted,
                              size: 11,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (kDebugMode && isPremium) ...[
                          Text('·', style: CFType.label(color: c.textFaint)),
                          TextButton(
                            onPressed: () {
                              final userId =
                                  Supabase.instance.client.auth.currentUser?.id;
                              if (userId == null) {
                                return;
                              }
                              context
                                  .read<SubscriptionBloc>()
                                  .add(DebugResetToFreeRequested(userId));
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: CF.warning,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'DEBUG: FREE',
                              style: CFType.label(
                                color: CF.warning,
                                size: 11,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Payment is charged to your App Store / Google Play account. Subscriptions renew automatically unless cancelled at least 24 hours before the current period ends. Manage or cancel anytime in your store account settings.',
                      textAlign: TextAlign.center,
                      style: CFType.body(
                        10.5,
                        color: c.textFaint,
                        weight: FontWeight.w400,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.isPremium});

  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(22),
      color: c.isDark ? c.surface : CF.ink,
      borderColor: CF.volt.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CFTag('PRO'),
              const SizedBox(width: 8),
              CFLabel(
                isPremium ? 'ACTIVE MEMBER' : 'ALL FEATURES UNLOCKED',
                color: CF.volt,
                size: 10,
              ),
              const Spacer(),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: CF.volt,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: CF.onVolt,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'UNLOCK PRO\nPERFORMANCE',
            style: CFType.display(
              40,
              color: CF.chalk,
              weight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Unlimited AI meal scans, live posture form checks, and your personal AI coach to hit your goals 2x faster.',
            style: CFType.body(
              14,
              color: CF.dark.textMuted,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureChecklistCard extends StatelessWidget {
  const _FeatureChecklistCard();

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    Widget item({
      required IconData icon,
      required String title,
      required String subtitle,
      bool last = false,
    }) =>
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: last ? null : Border(bottom: BorderSide(color: c.borderSubtle)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(top: 1),
                decoration: const BoxDecoration(
                  color: CF.volt,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: CF.onVolt,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: c.accentText),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            style: CFType.title(15, color: c.text),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: CFType.body(12.5, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    return CFCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          item(
            icon: Icons.bolt_rounded,
            title: 'Unlimited AI Scans',
            subtitle:
                'Free plan: ${PlanLimits.free.dailyScans} meal scans a day · Pro: Unlimited',
          ),
          item(
            icon: Icons.auto_awesome_rounded,
            title: 'Pro AI Coach',
            subtitle: 'Up to ${PlanLimits.pro.dailyChats} coach chats a day',
          ),
          item(
            icon: Icons.fitness_center_rounded,
            title: 'Unlimited AI Posture Coach',
            subtitle:
                'Free plan: ${PlanLimits.free.dailyPostureWorkouts} workouts/day · Pro: Unlimited rep counts & live form checks',
            last: true,
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.period,
    required this.selected,
    required this.onTap,
    this.tag,
    this.subline,
  });

  final String title;
  final String price;
  final String period;
  final bool selected;
  final VoidCallback onTap;
  final String? tag;
  final String? subline;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final borderColor = selected ? CF.volt : c.border;
    final bgColor = selected
        ? (c.isDark
            ? CF.volt.withValues(alpha: 0.08)
            : CF.volt.withValues(alpha: 0.16))
        : c.surface;

    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(CF.rCard),
          border: Border.all(
            color: borderColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? CF.volt : Colors.transparent,
                border: Border.all(
                  color: selected ? CF.volt : c.border,
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: CF.onVolt,
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: CFType.title(16, color: c.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (tag != null) ...[
                        const SizedBox(width: 8),
                        CFTag(tag!),
                      ],
                    ],
                  ),
                  if (subline != null) ...[
                    const SizedBox(height: 4),
                    CFLabel(
                      subline!,
                      color: selected ? c.accentText : c.textMuted,
                      size: 10,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  price,
                  style: CFType.number(30, color: c.text),
                ),
                Text(
                  period == 'once' ? ' once' : period,
                  style: CFType.title(
                    12,
                    color: c.textMuted,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanComparisonCard extends StatelessWidget {
  const _PlanComparisonCard();

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    Widget row(String feature, String free, String pro, {bool last = false}) {
      Widget cell(String value, {required bool highlight}) {
        if (value == '✓' || value == '✕') {
          final ok = value == '✓';
          return Icon(
            ok ? Icons.check_circle_rounded : Icons.remove_rounded,
            size: 19,
            color: ok
                ? (highlight ? c.accentText : CF.success)
                : c.textFaint,
          );
        }
        return Text(
          value,
          textAlign: TextAlign.center,
          style: CFType.title(
            12.5,
            color: highlight ? c.accentText : c.textMuted,
            weight: highlight ? FontWeight.w800 : FontWeight.w600,
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border:
              last ? null : Border(bottom: BorderSide(color: c.borderSubtle)),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                feature,
                style: CFType.title(13.5, color: c.text, weight: FontWeight.w600),
              ),
            ),
            Expanded(
              flex: 3,
              child: Center(child: cell(free, highlight: false)),
            ),
            Expanded(
              flex: 3,
              child: Center(child: cell(pro, highlight: true)),
            ),
          ],
        ),
      );
    }

    return CFCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                flex: 5,
                child: CFLabel('COMPARE PLANS', size: 10),
              ),
              Expanded(
                flex: 3,
                child: Center(
                  child: CFLabel('FREE', color: c.textMuted, size: 10),
                ),
              ),
              const Expanded(
                flex: 3,
                child: Center(child: CFTag('PRO')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          row(
            'AI food scans',
            '${PlanLimits.free.dailyScans}/day',
            'Unlimited',
          ),
          row(
            'AI coach chats',
            '${PlanLimits.free.dailyChats}/day',
            '${PlanLimits.pro.dailyChats}/day',
          ),
          row(
            'AI posture coach',
            '${PlanLimits.free.dailyPostureWorkouts}/day',
            'Unlimited',
          ),
          row('Calories, protein, carbs & fat', '✓', '✓'),
          row('Micronutrients & minerals', '✕', '✓'),
          row('Food search & barcode', '✓', '✓', last: true),
        ],
      ),
    );
  }
}

class _TrustBadgeCard extends StatelessWidget {
  const _TrustBadgeCard();

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      color: c.surfaceAlt,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CFIconBadge(
            icon: Icons.verified_user_rounded,
            size: 36,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Secure checkout. Cancel anytime in your store account settings. 7-day free trial applies to the Yearly plan.',
              style: CFType.body(12.5, color: c.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
