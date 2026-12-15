import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/routes.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/domain/entities/user_ai_limits_entity.dart';
import '../../../core/domain/repositories/ai_quota_repository.dart';
import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';
import '../../coach/widgets/ai_quota_exceeded_dialog.dart';
import '../models/exercise_model.dart';
import '../widgets/exercise_card.dart';
import 'live_posture_screen.dart';

class PostureCoachScreen extends StatefulWidget {
  const PostureCoachScreen({super.key});

  @override
  State<PostureCoachScreen> createState() => _PostureCoachScreenState();
}

class _PostureCoachScreenState extends State<PostureCoachScreen> {
  UserAiLimitsEntity? _limits;

  @override
  void initState() {
    super.initState();
    _loadLimits();
  }

  Future<void> _loadLimits() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
      final repo = sl<AiQuotaRepository>();
      final limits = await repo.getLimits(userId);
      if (mounted) {
        setState(() => _limits = limits);
      }
    } on Exception catch (_) {}
  }

  void _openExerciseSetupSheet(BuildContext context, Exercise exercise) {
    var selectedSets = exercise.targetSets;
    var selectedRepsOrHold =
        exercise.hasReps ? exercise.targetReps : exercise.targetHoldSeconds;
    var selectedRest = exercise.defaultRestSeconds;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final c = ctx.cf;
          return Container(
            padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 32),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CFSheetHandle(),
                const SizedBox(height: 6),

                // Exercise Header
                Row(
                  children: [
                    CFIconBadge(
                      icon: ExerciseCard.iconForType(exercise.type),
                      color: exercise.hasReps ? c.accentText : CF.warning,
                      size: 52,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exercise.name.toUpperCase(),
                            style: CFType.display(24, color: c.text),
                          ),
                          const SizedBox(height: 2),
                          CFLabel(
                            exercise.targetMuscles,
                            color: c.accentText,
                            size: 10.5,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  exercise.description,
                  style: CFType.body(13, color: c.textMuted),
                ),

                const SizedBox(height: 18),

                // Sets & Reps / Hold Steppers
                Row(
                  children: [
                    Expanded(
                      child: _SetupCounterCard(
                        title: 'SETS',
                        value: '$selectedSets',
                        unit: 'sets',
                        onMinus: selectedSets > 1
                            ? () {
                                unawaited(HapticFeedback.selectionClick());
                                setSheetState(() => selectedSets--);
                              }
                            : null,
                        onPlus: selectedSets < 10
                            ? () {
                                unawaited(HapticFeedback.selectionClick());
                                setSheetState(() => selectedSets++);
                              }
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SetupCounterCard(
                        title: exercise.hasReps ? 'REPS / SET' : 'HOLD / SET',
                        value: '$selectedRepsOrHold',
                        unit: exercise.hasReps ? 'reps' : 'sec',
                        onMinus: selectedRepsOrHold >
                                (exercise.hasReps ? 3 : 10)
                            ? () {
                                unawaited(HapticFeedback.selectionClick());
                                setSheetState(() => selectedRepsOrHold -=
                                    exercise.hasReps ? 1 : 5);
                              }
                            : null,
                        onPlus: selectedRepsOrHold <
                                (exercise.hasReps ? 50 : 180)
                            ? () {
                                unawaited(HapticFeedback.selectionClick());
                                setSheetState(() => selectedRepsOrHold +=
                                    exercise.hasReps ? 1 : 5);
                              }
                            : null,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Rest Timer Selector Chips
                Row(
                  children: [
                    CFLabel('REST BETWEEN SETS', color: c.textMuted),
                    const Spacer(),
                    ...[15, 30, 45, 60].map((sec) {
                      final isSelected = selectedRest == sec;
                      return GestureDetector(
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          setSheetState(() => selectedRest = sec);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? CF.volt : c.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? CF.volt : c.border,
                            ),
                          ),
                          child: Text(
                            '${sec}s',
                            style: CFType.label(
                              color: isSelected ? CF.onVolt : c.textMuted,
                              size: 11,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),

                const SizedBox(height: 22),

                CFButton(
                  label: 'Start AI Posture Coach',
                  icon: Icons.videocam_rounded,
                  onPressed: () async {
                    final userId =
                        Supabase.instance.client.auth.currentUser?.id ??
                            'guest';
                    final quotaRepo = sl<AiQuotaRepository>();
                    final currentLimits =
                        _limits ?? await quotaRepo.getLimits(userId);

                    // Check daily quota limit for free tier
                    if (currentLimits.isPostureLimitReached &&
                        !currentLimits.isPostureUnlimited) {
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!context.mounted) return;
                      await AiQuotaExceededDialog.show(
                        context,
                        quotaType: 'posture',
                        usedToday: currentLimits.postureUsedToday,
                        dailyLimit: currentLimits.dailyPostureLimit,
                        planType: currentLimits.planType,
                      );
                      return;
                    }

                    // Consume 1 posture session atomically / locally
                    final quotaResult = await quotaRepo.checkAndConsumeQuota(
                      userId: userId,
                      quotaType: 'posture',
                    );

                    if (!quotaResult.allowed) {
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!context.mounted) return;
                      await AiQuotaExceededDialog.show(
                        context,
                        quotaType: 'posture',
                        usedToday: quotaResult.usedToday,
                        dailyLimit: quotaResult.dailyLimit,
                        planType: quotaResult.planType,
                      );
                      return;
                    }

                    if (mounted) {
                      setState(() {
                        _limits = currentLimits.copyWith(
                          postureUsedToday: quotaResult.usedToday,
                          dailyPostureLimit: quotaResult.dailyLimit,
                          planType: quotaResult.planType,
                        );
                      });
                    }

                    final configuredExercise = exercise.copyWith(
                      targetSets: selectedSets,
                      targetReps: exercise.hasReps
                          ? selectedRepsOrHold
                          : exercise.targetReps,
                      targetHoldSeconds: exercise.hasReps
                          ? exercise.targetHoldSeconds
                          : selectedRepsOrHold,
                      defaultRestSeconds: selectedRest,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!context.mounted) return;
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            LivePostureScreen(exercise: configuredExercise),
                      ),
                    );
                    _loadLimits();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final limits = _limits;
    final isUnlimited =
        limits?.isPostureUnlimited == true || limits?.isPremium == true;
    final remaining = limits?.postureRemaining ?? 3;
    final dailyLimit = limits?.dailyPostureLimit ?? 3;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Screen Header
            SliverToBoxAdapter(
              child: CFScreenHeader(
                title: 'POSTURE COACH',
                subtitle: 'AI FORM TRACKING',
                onBack: () => Navigator.pop(context),
              ),
            ),

            // Top Athletic Hero Banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CF.pagePad,
                  4,
                  CF.pagePad,
                  CF.gap,
                ),
                child: CFCard(
                  color: c.isDark ? c.surface : CF.ink,
                  borderColor: c.isDark ? c.border : CF.ink,
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CFTag('REAL-TIME VISION AI'),
                            const SizedBox(height: 12),
                            Text(
                              'PRO FORM & REP COACH',
                              style: CFType.display(26, color: Colors.white),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '30fps joint tracking, automatic rep & set counting, rest timer, and live voice form cues.',
                              style: CFType.body(
                                12.5,
                                color: CF.dark.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      const CFIconBadge(
                        icon: Icons.videocam_rounded,
                        color: CF.volt,
                        size: 54,
                        solid: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Daily Quota Status Banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CF.pagePad,
                  0,
                  CF.pagePad,
                  24,
                ),
                child: isUnlimited
                    ? CFCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        borderColor: c.accentText.withValues(alpha: 0.45),
                        child: Row(
                          children: [
                            CFIconBadge(
                              icon: Icons.workspace_premium_rounded,
                              color: c.accentText,
                              size: 38,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CFLabel(
                                    'PRO PLAN • UNLIMITED',
                                    color: c.accentText,
                                    size: 10.5,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Unlimited AI posture tracking & rep counting',
                                    style: CFType.body(12.5, color: c.text),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : CFCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            CFIconBadge(
                              icon: Icons.bolt_rounded,
                              color: c.accentText,
                              size: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$remaining of $dailyLimit sessions left today',
                                    style: CFType.title(13.5, color: c.text),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Upgrade for unlimited camera rep tracking',
                                    style: CFType.body(11.5, color: c.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            CFButton(
                              label: 'Upgrade',
                              onPressed: () =>
                                  context.push(AppRoutes.subscription),
                              expanded: false,
                              height: 36,
                            ),
                          ],
                        ),
                      ),
              ),
            ),

            // Section Title
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
                child: CFSectionHeader(
                  'SELECT EXERCISE',
                  action: '${kExercises.length} MOVEMENTS',
                ),
              ),
            ),

            // Exercise List
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final exercise = kExercises[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: CF.gap),
                      child: ExerciseCard(
                        exercise: exercise,
                        onTap: () =>
                            _openExerciseSetupSheet(context, exercise),
                      ),
                    );
                  },
                  childCount: kExercises.length,
                ),
              ),
            ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 28),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupCounterCard extends StatelessWidget {
  const _SetupCounterCard({
    required this.title,
    required this.value,
    required this.unit,
    this.onMinus,
    this.onPlus,
  });

  final String title;
  final String value;
  final String unit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CFLabel(title, color: c.textMuted, size: 10),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                value,
                style: CFType.number(30, color: c.text),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: CFType.body(12, color: c.textMuted),
              ),
              const Spacer(),
              _RoundIconButton(
                icon: Icons.remove_rounded,
                onTap: onMinus,
              ),
              const SizedBox(width: 6),
              _RoundIconButton(
                icon: Icons.add_rounded,
                onTap: onPlus,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled ? CF.volt : c.surfaceHigh,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 17,
          color: enabled ? CF.onVolt : c.textFaint,
        ),
      ),
    );
  }
}
