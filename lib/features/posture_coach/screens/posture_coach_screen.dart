import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/exercise_model.dart';
import '../widgets/exercise_card.dart';
import 'live_posture_screen.dart';

class PostureCoachScreen extends StatelessWidget {
  const PostureCoachScreen({super.key});

  void _openExerciseSetupSheet(BuildContext context, Exercise exercise) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    int selectedSets = exercise.targetSets;
    int selectedRepsOrHold =
        exercise.hasReps ? exercise.targetReps : exercise.targetHoldSeconds;
    int selectedRest = exercise.defaultRestSeconds;

    showModalBottomSheet(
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
                                HapticFeedback.selectionClick();
                                setSheetState(() => selectedSets--);
                              }
                            : null,
                        onPlus: selectedSets < 10
                            ? () {
                                HapticFeedback.selectionClick();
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
                                HapticFeedback.selectionClick();
                                setSheetState(() => selectedRepsOrHold -=
                                    exercise.hasReps ? 1 : 5);
                              }
                            : null,
                        onPlus: selectedRepsOrHold <
                                (exercise.hasReps ? 50 : 180)
                            ? () {
                                HapticFeedback.selectionClick();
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
                          HapticFeedback.selectionClick();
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
                    onPressed: () {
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
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              LivePostureScreen(exercise: configuredExercise),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.videocam_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    label: const Text(
                      'Start AI Posture Coach',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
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
                margin: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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

            // Exercise Grid
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.96,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final ex = kExercises[index];
                    return ExerciseCard(
                      exercise: ex,
                      onTap: () => _openExerciseSetupSheet(context, ex),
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
  final String title;
  final String value;
  final String unit;
  final bool isDark;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  const _SetupCounterCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.isDark,
    this.onMinus,
    this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF222236) : const Color(0xFFF6F5FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE5E3F3),
        ),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Color(0xFF8A8A9A),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: onMinus,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.remove_rounded,
                    size: 18,
                    color: onMinus != null
                        ? const Color(0xFF5B4EE8)
                        : Colors.grey.withValues(alpha: 0.4),
                  ),
                ),
              ),
              Column(
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF14142B),
                      height: 1.0,
                    ),
                  ),
                  Text(
                    unit,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF8A8A9A),
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: onPlus,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: onPlus != null
                        ? const Color(0xFF5B4EE8)
                        : Colors.grey.withValues(alpha: 0.4),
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
