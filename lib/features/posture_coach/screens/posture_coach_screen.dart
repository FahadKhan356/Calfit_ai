import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/routes.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/domain/entities/user_ai_limits_entity.dart';
import '../../../core/domain/repositories/ai_quota_repository.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
          return Container(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF181826) : Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : const Color(0xFFE2E0F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Exercise Header
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF28283E)
                            : const Color(0xFFEDEBFB),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        exercise.emoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exercise.name,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF14142B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            exercise.targetMuscles,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF5B4EE8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  exercise.description,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: isDark ? Colors.white70 : const Color(0xFF6E7191),
                  ),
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
                        isDark: isDark,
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
                        isDark: isDark,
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

                const SizedBox(height: 12),

                // Rest Timer Selector Chips
                Row(
                  children: [
                    Text(
                      'Rest Between Sets:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color:
                            isDark ? Colors.white70 : const Color(0xFF4E4B66),
                      ),
                    ),
                    const Spacer(),
                    ...[15, 30, 45, 60].map((sec) {
                      final isSelected = selectedRest == sec;
                      return GestureDetector(
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          setSheetState(() => selectedRest = sec);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF5B4EE8)
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : const Color(0xFFF3F2FA)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${sec}s',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                      ? Colors.white70
                                      : const Color(0xFF4E4B66)),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),

                const SizedBox(height: 22),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
                      final quotaRepo = sl<AiQuotaRepository>();
                      final currentLimits = _limits ?? await quotaRepo.getLimits(userId);

                      // Check daily quota limit for free tier
                      if (currentLimits.isPostureLimitReached && !currentLimits.isPostureUnlimited) {
                        Navigator.pop(ctx);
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
                        Navigator.pop(ctx);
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
                      Navigator.pop(ctx);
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
                    icon: const Icon(
                      Icons.videocam_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    label: const Text(
                      'Start AI Posture Coach',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5B4EE8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                  ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final limits = _limits;
    final isUnlimited = limits?.isPostureUnlimited == true || limits?.isPremium == true;
    final remaining = limits?.postureRemaining ?? 3;
    final dailyLimit = limits?.dailyPostureLimit ?? 3;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF12121C) : const Color(0xFFF5F5FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF181826) : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isDark ? Colors.white : const Color(0xFF14142B),
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'AI Posture Coach',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF14142B),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Top Feature Header Banner
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF5B4EE8), Color(0xFF7B6FF0)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5B4EE8).withValues(alpha: 0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'REAL-TIME VISION AI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            '🤖 Pro Form & Rep Coach',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Smooth 30fps joint tracking, automatic rep & set counting, rest timer, and live voice form coaching.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '🏋️',
                        style: TextStyle(fontSize: 30),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Daily Quota Status Banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: isUnlimited
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF5B4EE8).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF5B4EE8).withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.workspace_premium_rounded,
                              color: Color(0xFF5B4EE8),
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Pro Plan: Unlimited AI Posture Tracking & Rep Counting',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5B4EE8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFE2E0F0),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF5B4EE8)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.fitness_center_rounded,
                                color: Color(0xFF5B4EE8),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Free Plan: $remaining of $dailyLimit workouts left today',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF14142B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Upgrade for unlimited camera rep tracking & voice coaching',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark
                                          ? Colors.white60
                                          : const Color(0xFF6E7191),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  context.push(AppRoutes.subscription),
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFF5B4EE8),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Upgrade',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),

            // Section Title
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Text(
                      'SELECT EXERCISE',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF8A8A9A),
                        letterSpacing: 1.4,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${kExercises.length} Movements',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5B4EE8),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 12),
            ),

            // Exercise List
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final exercise = kExercises[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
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
              child: SizedBox(height: 24),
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
    required this.isDark,
    this.onMinus,
    this.onPlus,
  });

  final String title;
  final String value;
  final String unit;
  final bool isDark;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF28283E) : const Color(0xFFF7F7FD),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2E0F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white54 : const Color(0xFF8A8A9A),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF14142B),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white54 : const Color(0xFF6E7191),
                ),
              ),
              const Spacer(),
              _RoundIconButton(
                icon: Icons.remove,
                onTap: onMinus,
                isDark: isDark,
              ),
              const SizedBox(width: 6),
              _RoundIconButton(
                icon: Icons.add,
                onTap: onPlus,
                isDark: isDark,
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
    required this.isDark,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: enabled
              ? const Color(0xFF5B4EE8)
              : (isDark ? Colors.white10 : const Color(0xFFE2E0F0)),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: enabled
              ? Colors.white
              : (isDark ? Colors.white24 : Colors.black26),
        ),
      ),
    );
  }
}
