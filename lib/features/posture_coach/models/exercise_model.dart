enum ExerciseType {
  squat,
  pushUp,
  lunge,
  plank,
  bicepCurl,
  shoulderPress,
  deadlift,
  pullUp,
  lateralRaise,
  sitUp,
}

class Exercise {
  final ExerciseType type;
  final String name;
  final String emoji;
  final String targetMuscles;
  final String description;
  final bool hasReps; // false for time-based holds like Plank
  final int targetReps;
  final int targetSets;
  final int targetHoldSeconds; // Used when hasReps == false (e.g. Plank 30s)
  final int defaultRestSeconds;

  const Exercise({
    required this.type,
    required this.name,
    required this.emoji,
    required this.targetMuscles,
    required this.description,
    this.hasReps = true,
    this.targetReps = 10,
    this.targetSets = 3,
    this.targetHoldSeconds = 30,
    this.defaultRestSeconds = 30,
  });

  Exercise copyWith({
    int? targetReps,
    int? targetSets,
    int? targetHoldSeconds,
    int? defaultRestSeconds,
  }) {
    return Exercise(
      type: type,
      name: name,
      emoji: emoji,
      targetMuscles: targetMuscles,
      description: description,
      hasReps: hasReps,
      targetReps: targetReps ?? this.targetReps,
      targetSets: targetSets ?? this.targetSets,
      targetHoldSeconds: targetHoldSeconds ?? this.targetHoldSeconds,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
    );
  }
}

const List<Exercise> kExercises = [
  Exercise(
    type: ExerciseType.squat,
    name: 'Squat',
    emoji: '🏋️',
    targetMuscles: 'Quads • Glutes • Core',
    description: 'Stand with feet shoulder-width apart, lower hips to parallel',
    targetReps: 12,
    targetSets: 3,
    defaultRestSeconds: 45,
  ),
  Exercise(
    type: ExerciseType.pushUp,
    name: 'Push-up',
    emoji: '💪',
    targetMuscles: 'Chest • Triceps • Shoulders',
    description: 'Keep body in a straight plank line, lower chest to floor',
    targetReps: 10,
    targetSets: 3,
    defaultRestSeconds: 40,
  ),
  Exercise(
    type: ExerciseType.lunge,
    name: 'Lunge',
    emoji: '🦵',
    targetMuscles: 'Quads • Hamstrings • Glutes',
    description: 'Step forward and lower both knees to 90 degrees',
    targetReps: 10,
    targetSets: 3,
    defaultRestSeconds: 40,
  ),
  Exercise(
    type: ExerciseType.plank,
    name: 'Plank',
    emoji: '🧘',
    targetMuscles: 'Core • Shoulders • Glutes',
    description: 'Hold a straight body line from shoulders to ankles',
    hasReps: false,
    targetReps: 1,
    targetSets: 3,
    targetHoldSeconds: 30,
    defaultRestSeconds: 30,
  ),
  Exercise(
    type: ExerciseType.bicepCurl,
    name: 'Bicep Curl',
    emoji: '💪',
    targetMuscles: 'Biceps • Forearms',
    description: 'Keep elbows pinned at your sides and curl up smoothly',
    targetReps: 12,
    targetSets: 3,
    defaultRestSeconds: 30,
  ),
  Exercise(
    type: ExerciseType.shoulderPress,
    name: 'Shoulder Press',
    emoji: '🙌',
    targetMuscles: 'Deltoids • Triceps • Core',
    description: 'Press overhead to full extension without arching your back',
    targetReps: 10,
    targetSets: 3,
    defaultRestSeconds: 40,
  ),
  Exercise(
    type: ExerciseType.deadlift,
    name: 'Deadlift',
    emoji: '🏋️‍♂️',
    targetMuscles: 'Hamstrings • Back • Glutes',
    description: 'Hinge at the hips with a flat spine and drive hips forward',
    targetReps: 8,
    targetSets: 4,
    defaultRestSeconds: 60,
  ),
  Exercise(
    type: ExerciseType.pullUp,
    name: 'Pull-up',
    emoji: '🧗',
    targetMuscles: 'Lats • Biceps • Upper Back',
    description: 'Pull chest to bar and extend arms fully on the way down',
    targetReps: 8,
    targetSets: 3,
    defaultRestSeconds: 60,
  ),
  Exercise(
    type: ExerciseType.lateralRaise,
    name: 'Lateral Raise',
    emoji: '🦅',
    targetMuscles: 'Side Delts • Traps',
    description: 'Raise arms out to the sides up to shoulder height',
    targetReps: 12,
    targetSets: 3,
    defaultRestSeconds: 30,
  ),
  Exercise(
    type: ExerciseType.sitUp,
    name: 'Sit-up',
    emoji: '🔥',
    targetMuscles: 'Abs • Hip Flexors',
    description: 'Curl upper body smoothly toward knees with core engaged',
    targetReps: 15,
    targetSets: 3,
    defaultRestSeconds: 30,
  ),
];
