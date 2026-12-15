import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';
import '../models/exercise_model.dart';

class ExerciseCard extends StatelessWidget {
  final Exercise exercise;
  final VoidCallback onTap;

  const ExerciseCard({
    super.key,
    required this.exercise,
    required this.onTap,
  });

  static IconData iconForType(ExerciseType type) {
    switch (type) {
      case ExerciseType.squat:
        return Icons.fitness_center_rounded;
      case ExerciseType.pushUp:
        return Icons.sports_gymnastics_rounded;
      case ExerciseType.lunge:
        return Icons.directions_run_rounded;
      case ExerciseType.plank:
        return Icons.timer_rounded;
      case ExerciseType.bicepCurl:
        return Icons.sports_martial_arts_rounded;
      case ExerciseType.shoulderPress:
        return Icons.accessibility_new_rounded;
      case ExerciseType.deadlift:
        return Icons.hardware_rounded;
      case ExerciseType.pullUp:
        return Icons.height_rounded;
      case ExerciseType.lateralRaise:
        return Icons.open_with_rounded;
      case ExerciseType.sitUp:
        return Icons.local_fire_department_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final badgeColor = exercise.hasReps ? c.accentText : CF.warning;

    return CFCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CFIconBadge(
            icon: iconForType(exercise.type),
            color: badgeColor,
            size: 50,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  exercise.name.toUpperCase(),
                  style: CFType.display(20, color: c.text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  exercise.targetMuscles,
                  style: CFType.body(12, color: c.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.borderSubtle),
                  ),
                  child: Text(
                    exercise.hasReps
                        ? '${exercise.targetSets} SETS × ${exercise.targetReps} REPS'
                        : '${exercise.targetSets} SETS × ${exercise.targetHoldSeconds}S HOLD',
                    style: CFType.label(
                      color: exercise.hasReps ? c.accentText : CF.warning,
                      size: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: CF.volt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: CF.onVolt,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}
