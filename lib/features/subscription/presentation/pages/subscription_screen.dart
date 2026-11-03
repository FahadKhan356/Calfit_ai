import 'package:fitfuel_ai/core/constants/app_colors.dart';
import 'package:fitfuel_ai/core/domain/entities/plan_limits.dart';
import 'package:fitfuel_ai/features/subscription/presentation/bloc/subscription_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../shared/theme/app_theme.dart';

// Subscription screen
const _purple = Color(AppColors.authPurple);
const _borderStrong = Color(0xFF5B4EE8);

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
      final message =
          state.message.replaceFirst('Bad state: ', '').replaceFirst('Exception: ', '');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ));
    } else if (state is SubscriptionStatusLoaded) {
      _actionInFlight = false;
      if (state.isPremium) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
            content: Text('You are Pro now. Enjoy unlimited AI scans!'),
            behavior: SnackBarBehavior.floating,
          ));
        Navigator.of(context).maybePop();
      } else if (_actionLabel == 'restore') {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
            content: Text('No active subscription found to restore.'),
            behavior: SnackBarBehavior.floating,
          ));
      }
    }
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? AppDarkColors.background : const Color(0xFFF7F6FB);
  Color get _purpleSoft =>
      _isDark ? AppDarkColors.surfaceAlt : const Color(0xFFEDEBFB);
  Color get _textPrimary =>
      _isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
  Color get _textSecondary =>
      _isDark ? AppDarkColors.textSecondary : const Color(0xFF6F6C7B);

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..forward();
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
    double offsetY = 24,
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
    final subscriptionState = context.watch<SubscriptionBloc>().state;
    return BlocListener<SubscriptionBloc, SubscriptionState>(
      listener: _onSubscriptionState,
      child: Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _staggered(
                      start: 0,
                      end: 0.18,
                      offsetY: 12,
                      child: Row(
                        children: [
                          _IconButton(
                            icon: Icons.arrow_back_ios_new_rounded,
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Upgrade to Pro',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: _textPrimary,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    _staggered(
                      start: 0.1,
                      end: 0.28,
                      offsetY: 18,
                      child: Column(
                        children: [
                          Center(
                            child: Container(
                              width: 78,
                              height: 78,
                              decoration: const BoxDecoration(
                                color: _purple,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.workspace_premium_outlined,
                                size: 40,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Master Your Nutrition',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  fontSize: 31,
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimary,
                                  height: 1.05,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Unlock the full power of AI-driven\nwellness and reach your goals 2x faster.',
                            textAlign: TextAlign.center,
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      fontSize: 16,
                                      height: 1.35,
                                      fontWeight: FontWeight.w500,
                                      color: _textSecondary,
                                    ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    _staggered(
                      start: 0.22,
                      end: 0.36,
                      offsetY: 20,
                      child: Row(
                        children: [
                          Text(
                            'Premium Benefits',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimary,
                                ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: _purpleSoft,
                              borderRadius: BorderRadius.circular(999),
                              border:
                                  Border.all(color: const Color(0xFFD7D0F7)),
                            ),
                            child: Text(
                              'ALL FEATURES UNLOCKED',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: _purple,
                                    letterSpacing: 0.4,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _staggered(
                      start: 0.30,
                      end: 0.46,
                      offsetY: 24,
                      child: Row(
                        children: [
                          Expanded(
                            child: _BenefitCard(
                              icon: Icons.bolt_rounded,
                              title: 'Unlimited AI Scans',
                              subtitle:
                                  'Free plan: ${PlanLimits.free.dailyScans} meal scans a day',
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: _BenefitCard(
                              icon: Icons.auto_awesome_rounded,
                              title: 'Pro AI Coach',
                              subtitle:
                                  'Up to ${PlanLimits.pro.dailyChats} coach chats a day',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _staggered(
                      start: 0.34,
                      end: 0.50,
                      offsetY: 24,
                      child: const _PlanComparisonCard(),
                    ),
                    const SizedBox(height: 30),
                    _staggered(
                      start: 0.42,
                      end: 0.56,
                      offsetY: 18,
                      child: Text(
                        'Choose Your Plan',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _staggered(
                      start: 0.46,
                      end: 0.62,
                      offsetY: 20,
                      child: _PlanCard(
                        title: 'Monthly Access',
                        price: r'$9.99',
                        period: '/mo',
                        selected: _selectedPlan == 'premium_monthly',
                        onTap: () =>
                            setState(() => _selectedPlan = 'premium_monthly'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _staggered(
                      start: 0.50,
                      end: 0.66,
                      offsetY: 20,
                      child: _PlanCard(
                        title: 'Annual Premium',
                        price: r'$4.99',
                        period: '/mo',
                        selected: _selectedPlan == 'premium_yearly',
                        tag: 'BEST VALUE',
                        subline: 'SAVE 50%',
                        onTap: () =>
                            setState(() => _selectedPlan = 'premium_yearly'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _staggered(
                      start: 0.54,
                      end: 0.70,
                      offsetY: 20,
                      child: _PlanCard(
                        title: 'Lifetime Legend',
                        price: r'$99.99',
                        period: 'once',
                        selected: _selectedPlan == 'premium_lifetime',
                        subline: 'ONE TIME',
                        onTap: () =>
                            setState(() => _selectedPlan = 'premium_lifetime'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _staggered(
                      start: 0.62,
                      end: 0.76,
                      offsetY: 22,
                      child: const _SocialProofCard(),
                    ),
                    const SizedBox(height: 96),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: _staggered(
                start: 0.72,
                end: 0.92,
                offsetY: 20,
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: subscriptionState is SubscriptionLoading ||
                                (subscriptionState
                                        is SubscriptionStatusLoaded &&
                                    subscriptionState.isPremium)
                            ? null
                            : () {
                                final userId = Supabase
                                    .instance.client.auth.currentUser?.id;
                                if (userId == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Please sign in before starting a trial.')));
                                  return;
                                }
                                _actionInFlight = true;
                                _actionLabel = 'purchase';
                                context.read<SubscriptionBloc>().add(
                                    PurchasePlanRequested(
                                        userId: userId, plan: _selectedPlan));
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _purple,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(58),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              subscriptionState is SubscriptionLoading
                                  ? 'Activating Premium...'
                                  : subscriptionState
                                              is SubscriptionStatusLoaded &&
                                          subscriptionState.isPremium
                                      ? 'Premium Active'
                                      : _selectedPlan == 'premium_yearly'
                                          ? 'Start 7-Day Free Trial'
                                          : 'Continue',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(
                                subscriptionState is SubscriptionStatusLoaded &&
                                        subscriptionState.isPremium
                                    ? Icons.check_circle_rounded
                                    : Icons.arrow_forward_rounded,
                                size: 22),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: subscriptionState is SubscriptionLoading
                            ? null
                            : () {
                                final userId = Supabase
                                    .instance.client.auth.currentUser?.id;
                                if (userId == null) return;
                                _actionInFlight = true;
                                _actionLabel = 'restore';
                                context
                                    .read<SubscriptionBloc>()
                                    .add(RestorePurchasesRequested(userId));
                              },
                        child: const Text('Restore purchases'),
                      ),
                      if (kDebugMode &&
                          subscriptionState is SubscriptionStatusLoaded &&
                          subscriptionState.isPremium)
                        TextButton(
                          onPressed: () {
                            final userId =
                                Supabase.instance.client.auth.currentUser?.id;
                            if (userId == null) return;
                            context
                                .read<SubscriptionBloc>()
                                .add(DebugResetToFreeRequested(userId));
                          },
                          child: const Text('DEBUG: switch back to Free'),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Payment is charged to your App Store / Google Play account. Subscriptions renew automatically unless cancelled at least 24 hours before the current period ends. Manage or cancel anytime in your store account settings.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.3,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
    return Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 20,
            color: textPrimary,
          ),
        ),
      ),
    );
  }
}

class _BenefitCard extends StatelessWidget {
  const _BenefitCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppDarkColors.surface : Colors.white;
    final purpleSoft =
        isDark ? AppDarkColors.surfaceAlt : const Color(0xFFEDEBFB);
    final border = isDark ? AppDarkColors.border : const Color(0xFFE7E3EF);
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
    final textSecondary =
        isDark ? AppDarkColors.textSecondary : const Color(0xFF6F6C7B);
    return Container(
      height: 190,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: purpleSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: _purple,
              size: 28,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: textPrimary,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textSecondary,
              height: 1.25,
            ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppDarkColors.surface : Colors.white;
    final border = isDark ? AppDarkColors.border : const Color(0xFFE7E3EF);
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
    final textSecondary =
        isDark ? AppDarkColors.textSecondary : const Color(0xFF6F6C7B);

    final borderColor = selected ? _borderStrong : border;
    final backgroundColor = selected
        ? (isDark ? AppDarkColors.surfaceHighlight : const Color(0xFFFDFCFF))
        : surface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: selected ? 2 : 1),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? const Color(0xFF5B4EE8).withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? _purple : Colors.transparent,
                      border: Border.all(
                        color: selected
                            ? _purple
                            : (isDark
                                ? AppDarkColors.border
                                : const Color(0xFFC8C4D6)),
                        width: 2,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, size: 18, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        if (subline != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subline!,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: textSecondary,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: price,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        TextSpan(
                          text: period == 'once' ? ' once' : period,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (tag != null)
              Positioned(
                right: 0,
                top: -1,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: const BoxDecoration(
                    color: _purple,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(14),
                      bottomLeft: Radius.circular(14),
                    ),
                  ),
                  child: Text(
                    tag!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppDarkColors.surface : Colors.white;
    final border = isDark ? AppDarkColors.border : const Color(0xFFE7E3EF);
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
    final textSecondary =
        isDark ? AppDarkColors.textSecondary : const Color(0xFF6F6C7B);

    Widget row(String feature, String free, String pro, {bool last = false}) {
      Widget cell(String value, {required bool highlight}) {
        if (value == '✓' || value == '✕') {
          final ok = value == '✓';
          return Icon(
            ok ? Icons.check_circle_rounded : Icons.remove_circle_outline,
            size: 20,
            color: ok
                ? (highlight ? _purple : const Color(0xFF10B981))
                : textSecondary.withValues(alpha: 0.6),
          );
        }
        return Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
            color: highlight ? _purple : textSecondary,
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: border)),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                feature,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ),
            Expanded(flex: 3, child: Center(child: cell(free, highlight: false))),
            Expanded(flex: 3, child: Center(child: cell(pro, highlight: true))),
          ],
        ),
      );
    }

    Widget header(String text, {bool highlight = false}) => Expanded(
          flex: 3,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: highlight ? _purple : textSecondary,
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(flex: 5, child: SizedBox.shrink()),
              header('FREE'),
              header('PRO', highlight: true),
            ],
          ),
          const SizedBox(height: 6),
          row('AI food scans', '${PlanLimits.free.dailyScans}/day', 'Unlimited'),
          row('AI coach chats', '${PlanLimits.free.dailyChats}/day',
              '${PlanLimits.pro.dailyChats}/day'),
          row('Calories, protein, carbs & fat', '✓', '✓'),
          row('Micronutrients & minerals', '✕', '✓'),
          row('Food search & barcode', '✓', '✓'),
          row('AI posture coach', '✓', '✓', last: true),
        ],
      ),
    );
  }
}

class _SocialProofCard extends StatelessWidget {
  const _SocialProofCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppDarkColors.surface : Colors.white;
    final border = isDark ? AppDarkColors.border : const Color(0xFFE7E3EF);
    final textSecondary =
        isDark ? AppDarkColors.textSecondary : const Color(0xFF6F6C7B);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _AvatarChip(
                color: Color(0xFFF4D0C8),
                initials: 'A',
              ),
              const SizedBox(width: 6),
              const _AvatarChip(
                color: Color(0xFFD4C6FF),
                initials: 'M',
              ),
              const SizedBox(width: 6),
              const _AvatarChip(
                color: Color(0xFFC7E6F3),
                initials: 'K',
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Joined by 50k+ healthy users',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (index) => const Padding(
                    padding: EdgeInsets.only(left: 1),
                    child: Icon(
                      Icons.star_rounded,
                      size: 13,
                      color: Color(0xFFD8D8DF),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_outlined, size: 18, color: _purple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Secure checkout. Cancel anytime in your App Store settings. 7-day free trial applies to the Yearly plan.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarChip extends StatelessWidget {
  const _AvatarChip({
    required this.color,
    required this.initials,
  });

  final Color color;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1D2A);
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark ? AppDarkColors.surface : Colors.white,
          width: 1.6,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
      ),
    );
  }
}
