import 'dart:math';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../models/exercise_model.dart';
import '../models/posture_result.dart';

class PoseAnalyzer {
  static const double _minLikelihood = 0.30;

  /// Compute 2D interior angle (0°..180°) at vertex [b] formed by ray b->a and ray b->c
  static double angle(PoseLandmark a, PoseLandmark b, PoseLandmark c) {
    final radians =
        atan2(c.y - b.y, c.x - b.x) - atan2(a.y - b.y, a.x - b.x);
    double deg = (radians * 180.0 / pi).abs();
    if (deg > 180.0) deg = 360.0 - deg;
    return deg;
  }

  /// Compute 2D Euclidean distance in pixel space
  static double dist(PoseLandmark a, PoseLandmark b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return sqrt(dx * dx + dy * dy);
  }

  static bool _reliable(
    PoseLandmark? lm, [
    double minConf = _minLikelihood,
  ]) =>
      lm != null && lm.likelihood >= minConf;

  /// Compare average confidence of Left vs Right landmark chains and return true if Left is better
  static bool _preferLeftSide(
    Map<PoseLandmarkType, PoseLandmark> lm,
    List<PoseLandmarkType> leftTypes,
    List<PoseLandmarkType> rightTypes,
  ) {
    double leftSum = 0;
    for (final t in leftTypes) {
      leftSum += lm[t]?.likelihood ?? 0.0;
    }
    double rightSum = 0;
    for (final t in rightTypes) {
      rightSum += lm[t]?.likelihood ?? 0.0;
    }
    return leftSum >= rightSum;
  }

  static double _scoreFromIssues(
    List<JointFeedback> issues,
    FormSeverity maxSev,
  ) {
    if (issues.isEmpty) return 96.0;
    double penalty = 0;
    for (final j in issues) {
      final dev = (j.angle - j.idealAngle).abs();
      penalty += (dev * 0.75).clamp(5.0, 28.0);
    }
    final base = (100.0 - penalty).clamp(25.0, 95.0);
    if (maxSev == FormSeverity.high) return base.clamp(25.0, 54.0);
    if (maxSev == FormSeverity.medium) return base.clamp(45.0, 74.0);
    return base.clamp(65.0, 88.0);
  }

  static PostureResult analyze(ExerciseType type, Pose pose) {
    final lm = pose.landmarks;
    switch (type) {
      case ExerciseType.squat:
        return _squat(lm);
      case ExerciseType.pushUp:
        return _pushUp(lm);
      case ExerciseType.lunge:
        return _lunge(lm);
      case ExerciseType.plank:
        return _plank(lm);
      case ExerciseType.bicepCurl:
        return _bicepCurl(lm);
      case ExerciseType.shoulderPress:
        return _shoulderPress(lm);
      case ExerciseType.deadlift:
        return _deadlift(lm);
      case ExerciseType.pullUp:
        return _pullUp(lm);
      case ExerciseType.lateralRaise:
        return _lateralRaise(lm);
      case ExerciseType.sitUp:
        return _sitUp(lm);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. SQUAT — Knee depth + torso lean + hip symmetry (scale-invariant)
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _squat(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftHip,
        PoseLandmarkType.leftKnee,
        PoseLandmarkType.leftAnkle,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.rightKnee,
        PoseLandmarkType.rightAnkle,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;
    final ankleType =
        useLeft ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle;

    final sh = lm[shType];
    final hip = lm[hipType];
    final knee = lm[kneeType];
    final ankle = lm[ankleType];

    if (!_reliable(hip) || !_reliable(knee) || !_reliable(ankle)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Step back so hips, knees & ankles are visible',
        tip: 'Place phone at waist height, about 6 feet away',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final kneeAngle = angle(hip!, knee!, ankle!);
    final hipAngle = _reliable(sh) ? angle(sh!, hip, knee) : 105.0;
    final torsoLen = _reliable(sh) ? dist(sh!, hip).clamp(40.0, 1000.0) : 180.0;

    // Normalize ROM progress: 165° (standing) -> 95° (parallel squat)
    final progress = ((165.0 - kneeAngle) / (165.0 - 95.0)).clamp(0.0, 1.0);
    final isAtPeak = kneeAngle <= 112.0;
    final isAtStart = kneeAngle >= 152.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSeverity = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    // 1. Check excessive torso forward lean / back rounding during descent
    if (kneeAngle < 140 && hipAngle < 55) {
      maxSeverity = FormSeverity.high;
      problemJoints.addAll([shType, hipType]);
      issues.add(JointFeedback(
        joint: 'Spine / Torso',
        issue: 'Excessive forward lean (${hipAngle.round()}°)',
        angle: hipAngle,
        idealAngle: 85,
      ));
      primaryFeedback = '⚠️ Keep Chest Up! Spine Leaning Too Far';
      primaryTip = 'Brace your core and drive your upper back tall';
    }

    // 2. Check hip symmetry ONLY when user faces camera (both hips confident & horizontally separated)
    final lHip = lm[PoseLandmarkType.leftHip];
    final rHip = lm[PoseLandmarkType.rightHip];
    if (_reliable(lHip, 0.55) && _reliable(rHip, 0.55)) {
      final hipSpanX = (lHip!.x - rHip!.x).abs();
      final hipDiffY = (lHip.y - rHip.y).abs();
      if (hipSpanX > torsoLen * 0.35 && hipDiffY > torsoLen * 0.16) {
        if (maxSeverity.index < FormSeverity.medium.index) {
          maxSeverity = FormSeverity.medium;
        }
        problemJoints.addAll([PoseLandmarkType.leftHip, PoseLandmarkType.rightHip]);
        issues.add(JointFeedback(
          joint: 'Hip Level',
          issue: 'Uneven hip shift detected',
          angle: kneeAngle,
          idealAngle: 90,
        ));
        if (primaryFeedback.isEmpty) {
          primaryFeedback = 'Even Out Weight Across Both Feet';
          primaryTip = 'Push the floor evenly with left and right heels';
        }
      }
    }

    // 3. Determine phase label & depth coaching
    String phaseLabel;
    if (isAtStart) {
      phaseLabel = 'READY • DESCEND';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Stand Tall — Lower Into Squat';
        primaryTip = 'Push hips back and bend knees to 90°';
      }
    } else if (isAtPeak) {
      phaseLabel = 'DEPTH REACHED • DRIVE UP!';
      if (primaryFeedback.isEmpty) {
        if (kneeAngle < 78) {
          primaryFeedback = 'Deep Squat (${kneeAngle.round()}°) — Drive Up!';
          primaryTip = 'Exhale and push hard through your heels';
        } else {
          primaryFeedback = 'Perfect Parallel (${kneeAngle.round()}°) — Drive Up!';
          primaryTip = 'Great depth! Stand all the way up to lock out';
        }
      }
    } else {
      phaseLabel = 'LOWERING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Go Slightly Deeper (${kneeAngle.round()}° → 100°)';
        primaryTip = 'Lower hips until thighs are parallel to the floor';
      }
    }

    return PostureResult(
      isCorrect: maxSeverity == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: kneeAngle,
      primaryJoint: kneeType,
      severity: maxSeverity,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSeverity),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. PUSH-UP — Elbow flexion + plank spine alignment
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _pushUp(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftElbow,
        PoseLandmarkType.leftWrist,
        PoseLandmarkType.leftHip,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightElbow,
        PoseLandmarkType.rightWrist,
        PoseLandmarkType.rightHip,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final elType =
        useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow;
    final wrType =
        useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final ankleType =
        useLeft ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle;

    final sh = lm[shType];
    final el = lm[elType];
    final wr = lm[wrType];
    final hip = lm[hipType];
    final ankle = lm[ankleType];

    if (!_reliable(sh) || !_reliable(el) || !_reliable(wr)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Position camera so arms & torso are visible',
        tip: 'Side or 45° angle view works best for push-ups',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final elbowAngle = angle(sh!, el!, wr!);
    final bodyAngle =
        (_reliable(hip) && _reliable(ankle)) ? angle(sh, hip!, ankle!) : 172.0;

    final progress = ((162.0 - elbowAngle) / (162.0 - 92.0)).clamp(0.0, 1.0);
    final isAtPeak = elbowAngle <= 105.0;
    final isAtStart = elbowAngle >= 148.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    if (bodyAngle < 145) {
      maxSev = FormSeverity.high;
      problemJoints.addAll([shType, hipType, ankleType]);
      issues.add(JointFeedback(
        joint: 'Core / Hip Line',
        issue: 'Hips sagging or piking (${bodyAngle.round()}°)',
        angle: bodyAngle,
        idealAngle: 175,
      ));
      primaryFeedback = '⚠️ Brace Core! Keep Hips In Straight Line';
      primaryTip = 'Squeeze glutes and abs so your hips do not sag';
    }

    String phaseLabel;
    if (isAtStart) {
      phaseLabel = 'PLANK LOCKOUT • LOWER DOWN';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Strong Plank — Lower Chest Toward Floor';
        primaryTip = 'Keep elbows at a 45° angle to your torso';
      }
    } else if (isAtPeak) {
      phaseLabel = 'BOTTOM REACHED • PRESS UP!';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Great Depth (${elbowAngle.round()}°) — Press Up!';
        primaryTip = 'Push the floor away to full arm lockout';
      }
    } else {
      phaseLabel = 'LOWERING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Lower Chest Slightly More (${elbowAngle.round()}°)';
        primaryTip = 'Bend elbows until they reach ~95°';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: elbowAngle,
      primaryJoint: elType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. LUNGE — Active knee flexion + upright torso
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _lunge(Map<PoseLandmarkType, PoseLandmark> lm) {
    final lHip = lm[PoseLandmarkType.leftHip];
    final lKnee = lm[PoseLandmarkType.leftKnee];
    final lAnkle = lm[PoseLandmarkType.leftAnkle];

    final rHip = lm[PoseLandmarkType.rightHip];
    final rKnee = lm[PoseLandmarkType.rightKnee];
    final rAnkle = lm[PoseLandmarkType.rightAnkle];

    final hasLeft = _reliable(lHip) && _reliable(lKnee) && _reliable(lAnkle);
    final hasRight = _reliable(rHip) && _reliable(rKnee) && _reliable(rAnkle);

    if (!hasLeft && !hasRight) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Step back so full legs are visible',
        tip: 'Side view shows front and back knee angles clearly',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final lAngle = hasLeft ? angle(lHip!, lKnee!, lAnkle!) : 180.0;
    final rAngle = hasRight ? angle(rHip!, rKnee!, rAnkle!) : 180.0;

    // Pick whichever leg is bending deeper
    final useLeft = lAngle <= rAngle;
    final kneeAngle = useLeft ? lAngle : rAngle;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;

    final sh = lm[shType];
    final hip = lm[hipType];
    final knee = lm[kneeType];

    final progress = ((165.0 - kneeAngle) / (165.0 - 95.0)).clamp(0.0, 1.0);
    final isAtPeak = kneeAngle <= 112.0;
    final isAtStart = kneeAngle >= 150.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    if (_reliable(sh) && _reliable(hip) && _reliable(knee)) {
      final torsoAngle = angle(sh!, hip!, knee!);
      if (kneeAngle < 135 && torsoAngle < 65) {
        maxSev = FormSeverity.medium;
        problemJoints.addAll([shType, hipType]);
        issues.add(JointFeedback(
          joint: 'Torso Posture',
          issue: 'Leaning forward (${torsoAngle.round()}°)',
          angle: torsoAngle,
          idealAngle: 95,
        ));
        primaryFeedback = 'Keep Torso Upright — Do Not Lean on Front Leg';
        primaryTip = 'Look straight ahead and keep shoulders above hips';
      }
    }

    String phaseLabel;
    if (isAtStart) {
      phaseLabel = 'READY • STEP & LUNGE';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Stand Tall — Drop Hips Into Lunge';
        primaryTip = 'Lower until front knee reaches ~90°';
      }
    } else if (isAtPeak) {
      phaseLabel = '90° LUNGE • DRIVE UP!';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Great Lunge (${kneeAngle.round()}°) — Push Back Up!';
        primaryTip = 'Drive through your front heel to stand tall';
      }
    } else {
      phaseLabel = 'LUNGING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Lower Back Knee Slightly More (${kneeAngle.round()}°)';
        primaryTip = 'Aim for a 90° bend in your front knee';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: kneeAngle,
      primaryJoint: kneeType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. PLANK — Straight body line (shoulder–hip–ankle) isometric hold
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _plank(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftHip,
        PoseLandmarkType.leftAnkle,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.rightAnkle,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;
    final ankleType =
        useLeft ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle;

    final sh = lm[shType];
    final hip = lm[hipType];
    final ankle = lm[ankleType] ?? lm[kneeType];

    if (!_reliable(sh) || !_reliable(hip) || !_reliable(ankle)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Position phone at floor level to your side',
        tip: 'Keep shoulders, hips, and legs in camera view',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final bodyAngle = angle(sh!, hip!, ankle!);
    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '🔥 Solid Plank (${bodyAngle.round()}°) — Keep Holding!';
    String? primaryTip = 'Breathe steadily while bracing your core and glutes';

    if (bodyAngle < 148) {
      maxSev = FormSeverity.high;
      problemJoints.addAll([shType, hipType]);
      final isPiking = hip.y < (sh.y + ankle.y) / 2;
      issues.add(JointFeedback(
        joint: 'Hip Alignment',
        issue: isPiking
            ? 'Hips piking too high (${bodyAngle.round()}°)'
            : 'Hips sagging toward floor (${bodyAngle.round()}°)',
        angle: bodyAngle,
        idealAngle: 175,
      ));
      primaryFeedback = isPiking
          ? '⚠️ Lower Hips Slightly Into Straight Line'
          : '⚠️ Lift Hips! Protect Your Lower Back';
      primaryTip = 'Align shoulders, hips, and ankles in one straight line';
    } else if (bodyAngle < 160) {
      maxSev = FormSeverity.low;
      problemJoints.add(hipType);
      issues.add(JointFeedback(
        joint: 'Hip Alignment',
        issue: 'Slight hip bend (${bodyAngle.round()}°)',
        angle: bodyAngle,
        idealAngle: 175,
      ));
      primaryFeedback = 'Straighten Hip Line Slightly (${bodyAngle.round()}°)';
      primaryTip = 'Tuck pelvis slightly to lock in a 175° plank line';
    }

    final isHoldingWell = bodyAngle >= 152;
    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: bodyAngle,
      primaryJoint: hipType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: isHoldingWell ? 1.0 : 0.4,
      repPhaseLabel: isHoldingWell ? 'HOLDING STRONG' : 'FIX ALIGNMENT',
      isAtPeak: isHoldingWell,
      isAtStart: !isHoldingWell,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. BICEP CURL — Bilateral active arm detection + elbow stability
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _bicepCurl(Map<PoseLandmarkType, PoseLandmark> lm) {
    final lSh = lm[PoseLandmarkType.leftShoulder];
    final lEl = lm[PoseLandmarkType.leftElbow];
    final lWr = lm[PoseLandmarkType.leftWrist];
    final lHip = lm[PoseLandmarkType.leftHip];

    final rSh = lm[PoseLandmarkType.rightShoulder];
    final rEl = lm[PoseLandmarkType.rightElbow];
    final rWr = lm[PoseLandmarkType.rightWrist];
    final rHip = lm[PoseLandmarkType.rightHip];

    final hasLeft =
        _reliable(lSh, 0.25) && _reliable(lEl, 0.25) && _reliable(lWr, 0.25);
    final hasRight =
        _reliable(rSh, 0.25) && _reliable(rEl, 0.25) && _reliable(rWr, 0.25);

    if (!hasLeft && !hasRight) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Keep your upper body & arms in frame',
        tip: 'Stand facing or 45° to the camera so elbows & wrists are visible',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final lAngle = hasLeft ? angle(lSh!, lEl!, lWr!) : 180.0;
    final rAngle = hasRight ? angle(rSh!, rEl!, rWr!) : 180.0;

    // Pick the actively curling arm (smaller elbow angle, or higher confidence if both extended)
    final bool useLeft;
    if (hasLeft && hasRight) {
      if ((lAngle - rAngle).abs() > 12) {
        useLeft = lAngle < rAngle;
      } else {
        useLeft = (lEl!.likelihood + lWr!.likelihood) >=
            (rEl!.likelihood + rWr!.likelihood);
      }
    } else {
      useLeft = hasLeft;
    }

    final sh = useLeft ? lSh! : rSh!;
    final el = useLeft ? lEl! : rEl!;
    final hip = useLeft ? lHip : rHip;
    final elType =
        useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow;
    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final elbowAngle = useLeft ? lAngle : rAngle;
    final sideLabel = useLeft ? 'Left' : 'Right';

    // ROM progress: 155° (arm extended down) -> 65° (full curl contraction)
    final progress = ((155.0 - elbowAngle) / (155.0 - 65.0)).clamp(0.0, 1.0);
    final isAtPeak = elbowAngle <= 82.0;
    final isAtStart = elbowAngle >= 132.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    // Check elbow forward/upward swing relative to upper arm length
    final upperArmLen = dist(sh, el).clamp(30.0, 600.0);
    if (_reliable(hip, 0.25)) {
      final shoulderAngle = angle(hip!, sh, el);
      if (shoulderAngle > 42) {
        maxSev = FormSeverity.medium;
        problemJoints.addAll([shType, elType]);
        issues.add(JointFeedback(
          joint: '$sideLabel Elbow',
          issue: 'Elbow swinging forward (${shoulderAngle.round()}°)',
          angle: shoulderAngle,
          idealAngle: 15,
        ));
        primaryFeedback = 'Pin $sideLabel Elbow to Your Side!';
        primaryTip = 'Move only your forearm — keep upper arm stationary';
      }
    } else if ((el.x - sh.x).abs() > upperArmLen * 0.65) {
      maxSev = FormSeverity.low;
      problemJoints.add(elType);
      issues.add(JointFeedback(
        joint: '$sideLabel Elbow',
        issue: 'Elbow drifting away from ribs',
        angle: elbowAngle,
        idealAngle: 55,
      ));
      primaryFeedback = 'Keep $sideLabel Elbow Tucked Near Ribs';
      primaryTip = 'Avoid swinging your shoulder to lift the weight';
    }

    String phaseLabel;
    if (isAtPeak) {
      phaseLabel = 'PEAK SQUEEZE • LOWER SLOWLY';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = '🔥 Peak Contraction (${elbowAngle.round()}°) — Lower Smoothly';
        primaryTip = 'Control the eccentric lowering all the way down';
      }
    } else if (isAtStart) {
      phaseLabel = 'EXTENDED • CURL UP';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Full Extension (${elbowAngle.round()}°) — Curl Up!';
        primaryTip = 'Exhale and curl hand toward shoulder';
      }
    } else {
      phaseLabel = 'CURLING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Keep Curling Up (${elbowAngle.round()}° → 75°)';
        primaryTip = 'Squeeze biceps at the top of the movement';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: elbowAngle,
      primaryJoint: elType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 6. SHOULDER PRESS — Overhead lockout (wrist above shoulder) + core brace
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _shoulderPress(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftElbow,
        PoseLandmarkType.leftWrist,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightElbow,
        PoseLandmarkType.rightWrist,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final elType =
        useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow;
    final wrType =
        useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;

    final sh = lm[shType];
    final el = lm[elType];
    final wr = lm[wrType];
    final hip = lm[hipType];
    final knee = lm[kneeType];

    if (!_reliable(sh) || !_reliable(el) || !_reliable(wr)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Face camera with upper body & overhead reach in frame',
        tip: 'Step back slightly so your hands stay visible overhead',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final elbowAngle = angle(sh!, el!, wr!);
    // In pixel coordinates, smaller Y means higher up on screen
    final wristAboveShoulder = wr.y < sh.y;

    // Progress: 0.0 at shoulder rack (elbow ~80°), 1.0 at overhead lockout (elbow > 150° & wrist above shoulder)
    final double progress = wristAboveShoulder
        ? ((elbowAngle - 75.0) / (155.0 - 75.0)).clamp(0.0, 1.0)
        : 0.1;

    // For Shoulder Press: Start is hands near shoulders (elbow < 105°), Peak is overhead lockout (elbow > 142° & wrist above shoulder)
    final isAtStart = elbowAngle <= 105.0;
    final isAtPeak = wristAboveShoulder && elbowAngle >= 142.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    if (_reliable(hip) && _reliable(knee)) {
      final spineAngle = angle(sh, hip!, knee!);
      if (spineAngle < 155) {
        maxSev = FormSeverity.high;
        problemJoints.add(hipType);
        issues.add(JointFeedback(
          joint: 'Lower Back',
          issue: 'Over-arching spine (${spineAngle.round()}°)',
          angle: spineAngle,
          idealAngle: 175,
        ));
        primaryFeedback = '⚠️ Brace Core! Do Not Arch Lower Back';
        primaryTip = 'Tuck ribs down and squeeze glutes while pressing';
      }
    }

    String phaseLabel;
    if (isAtPeak) {
      phaseLabel = 'OVERHEAD LOCKOUT • LOWER TO SHOULDERS';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = '🔥 Full Overhead Lockout (${elbowAngle.round()}°)!';
        primaryTip = 'Lower weights under control back to ear/shoulder level';
      }
    } else if (isAtStart) {
      phaseLabel = 'RACK POSITION • PRESS UP!';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Ready at Shoulders (${elbowAngle.round()}°) — Press Up!';
        primaryTip = 'Drive hands straight overhead to full lockout';
      }
    } else {
      phaseLabel = 'PRESSING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = wristAboveShoulder
            ? 'Extend Arms Fully Overhead (${elbowAngle.round()}°)'
            : 'Bring Hands to Shoulder Height to Start Press';
        primaryTip = 'Finish with biceps next to ears at the top';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: elbowAngle,
      primaryJoint: elType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 7. DEADLIFT — Hip hinge + neutral spine protection
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _deadlift(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftHip,
        PoseLandmarkType.leftKnee,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.rightKnee,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;
    final ankleType =
        useLeft ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle;

    final sh = lm[shType];
    final hip = lm[hipType];
    final knee = lm[kneeType];
    final ankle = lm[ankleType];

    if (!_reliable(sh) || !_reliable(hip) || !_reliable(knee)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Stand sideways so shoulders, hips & knees are visible',
        tip: 'Side profile allows accurate hip-hinge & spine tracking',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final hipAngle = angle(sh!, hip!, knee!);
    final kneeAngle = _reliable(ankle) ? angle(hip, knee, ankle!) : 145.0;

    final progress = ((168.0 - hipAngle) / (168.0 - 95.0)).clamp(0.0, 1.0);
    final isAtPeak = hipAngle <= 122.0;
    final isAtStart = hipAngle >= 158.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    if (hipAngle < 62) {
      maxSev = FormSeverity.high;
      problemJoints.addAll([shType, hipType]);
      issues.add(JointFeedback(
        joint: 'Lumbar Spine',
        issue: 'Excessive torso fold (${hipAngle.round()}°)',
        angle: hipAngle,
        idealAngle: 95,
      ));
      primaryFeedback = '⚠️ Flat Back! Do Not Round Your Spine';
      primaryTip = 'Engage lats, lift chest, and hinge with your hips';
    } else if (hipAngle < 130 && kneeAngle < 95) {
      maxSev = FormSeverity.low;
      problemJoints.add(kneeType);
      issues.add(JointFeedback(
        joint: 'Knee Bend',
        issue: 'Squatting the deadlift (${kneeAngle.round()}°)',
        angle: kneeAngle,
        idealAngle: 130,
      ));
      primaryFeedback = 'Hinge Hips Back — Less Knee Bend';
      primaryTip = 'Keep shins more vertical and push hips backward';
    }

    String phaseLabel;
    if (isAtStart) {
      phaseLabel = 'LOCKOUT • HINGE HIPS BACK';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Standing Lockout (${hipAngle.round()}°) — Hinge Down';
        primaryTip = 'Slide hands down thighs while keeping spine flat';
      }
    } else if (isAtPeak) {
      phaseLabel = 'BOTTOM HINGE • DRIVE HIPS FORWARD!';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Strong Hip Hinge (${hipAngle.round()}°) — Drive Up!';
        primaryTip = 'Squeeze glutes and push the floor away to stand tall';
      }
    } else {
      phaseLabel = 'HINGING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Keep Spine Neutral (${hipAngle.round()}°)';
        primaryTip = 'Push hips back until hamstrings are loaded';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: hipAngle,
      primaryJoint: hipType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 8. PULL-UP — Full elbow flexion at top + dead-hang extension at bottom
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _pullUp(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftElbow,
        PoseLandmarkType.leftWrist,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightElbow,
        PoseLandmarkType.rightWrist,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final elType =
        useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow;
    final wrType =
        useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist;

    final sh = lm[shType];
    final el = lm[elType];
    final wr = lm[wrType];

    if (!_reliable(sh) || !_reliable(el) || !_reliable(wr)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Keep upper body & arms in camera view',
        tip: 'Prop phone so both arms and bar are clearly visible',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final elbowAngle = angle(sh!, el!, wr!);
    final progress = ((160.0 - elbowAngle) / (160.0 - 75.0)).clamp(0.0, 1.0);
    final isAtPeak = elbowAngle <= 92.0;
    final isAtStart = elbowAngle >= 142.0;

    String phaseLabel;
    String primaryFeedback;
    String primaryTip;

    if (isAtPeak) {
      phaseLabel = 'CHIN OVER BAR • LOWER SLOWLY';
      primaryFeedback = '🔥 Top Contraction (${elbowAngle.round()}°) — Lower with Control';
      primaryTip = 'Extend arms all the way down to a full hang';
    } else if (isAtStart) {
      phaseLabel = 'FULL HANG • PULL UP!';
      primaryFeedback = 'Full Dead Hang (${elbowAngle.round()}°) — Pull Up!';
      primaryTip = 'Drive elbows down toward your ribs to engage lats';
    } else {
      phaseLabel = 'PULLING (${(progress * 100).round()}%)';
      primaryFeedback = 'Pull Higher Until Chin Clears Bar (${elbowAngle.round()}°)';
      primaryTip = 'Squeeze shoulder blades together and down';
    }

    return PostureResult(
      isCorrect: true,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: elbowAngle,
      primaryJoint: elType,
      severity: FormSeverity.good,
      formScore: 93.0,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 9. LATERAL RAISE — Shoulder Abduction (Hip–Shoulder–Elbow angle!)
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _lateralRaise(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftHip,
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftElbow,
      ],
      const [
        PoseLandmarkType.rightHip,
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightElbow,
      ],
    );

    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final elType =
        useLeft ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow;
    final wrType =
        useLeft ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist;

    final hip = lm[hipType];
    final sh = lm[shType];
    final el = lm[elType];
    final wr = lm[wrType];

    if (!_reliable(hip) || !_reliable(sh) || !_reliable(el)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Face the camera with torso and arms visible',
        tip: 'Keep hips, shoulders, and elbows inside the frame',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    // Shoulder abduction angle: 15° (arms by side) -> 85° (arms at shoulder height)
    final abductionAngle = angle(hip!, sh!, el!);
    final elbowAngle = _reliable(wr) ? angle(sh, el, wr!) : 155.0;

    final progress = ((abductionAngle - 22.0) / (82.0 - 22.0)).clamp(0.0, 1.0);
    final isAtPeak = abductionAngle >= 68.0;
    final isAtStart = abductionAngle <= 38.0;

    final issues = <JointFeedback>[];
    final problemJoints = <PoseLandmarkType>{};
    FormSeverity maxSev = FormSeverity.good;
    String primaryFeedback = '';
    String? primaryTip;

    if (abductionAngle > 108) {
      maxSev = FormSeverity.medium;
      problemJoints.add(shType);
      issues.add(JointFeedback(
        joint: 'Shoulder Elevation',
        issue: 'Raising arms too high above shoulders (${abductionAngle.round()}°)',
        angle: abductionAngle,
        idealAngle: 85,
      ));
      primaryFeedback = 'Stop at Shoulder Height (~85°) to Isolate Delts';
      primaryTip = 'Lifting above 95° shifts tension onto upper traps';
    } else if (elbowAngle < 115 && abductionAngle > 45) {
      maxSev = FormSeverity.low;
      problemJoints.add(elType);
      issues.add(JointFeedback(
        joint: 'Elbow Bend',
        issue: 'Elbows bent too much (${elbowAngle.round()}°)',
        angle: elbowAngle,
        idealAngle: 155,
      ));
      primaryFeedback = 'Keep Arms Longer — Only a Slight Bend in Elbows';
      primaryTip = 'Lead the raise with your elbows, not your wrists';
    }

    String phaseLabel;
    if (isAtPeak) {
      phaseLabel = 'SHOULDER HEIGHT • LOWER SLOWLY';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = '🔥 Great Lateral Raise (${abductionAngle.round()}°) — Lower Smoothly';
        primaryTip = 'Control the weight down to your sides';
      }
    } else if (isAtStart) {
      phaseLabel = 'READY • RAISE ARMS OUT';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Arms Set (${abductionAngle.round()}°) — Raise to Shoulder Level';
        primaryTip = 'Sweep arms out to a T-shape with shoulders relaxed';
      }
    } else {
      phaseLabel = 'RAISING (${(progress * 100).round()}%)';
      if (primaryFeedback.isEmpty) {
        primaryFeedback = 'Raise Slightly Higher to 80° (${abductionAngle.round()}°)';
        primaryTip = 'Keep traps relaxed and lead with your elbows';
      }
    }

    return PostureResult(
      isCorrect: maxSev == FormSeverity.good,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: abductionAngle,
      primaryJoint: shType,
      severity: maxSev,
      problemJoints: problemJoints,
      formScore: _scoreFromIssues(issues, maxSev),
      jointBreakdown: issues,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 10. SIT-UP — Abdominal crunch/flexion (Shoulder–Hip–Knee angle)
  // ═══════════════════════════════════════════════════════════════════════════
  static PostureResult _sitUp(Map<PoseLandmarkType, PoseLandmark> lm) {
    final useLeft = _preferLeftSide(
      lm,
      const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.leftHip,
        PoseLandmarkType.leftKnee,
      ],
      const [
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.rightKnee,
      ],
    );

    final shType =
        useLeft ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder;
    final hipType =
        useLeft ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip;
    final kneeType =
        useLeft ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee;

    final sh = lm[shType];
    final hip = lm[hipType];
    final knee = lm[kneeType];

    if (!_reliable(sh) || !_reliable(hip) || !_reliable(knee)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Place phone to your side at floor level',
        tip: 'Keep shoulders, hips, and bent knees in camera view',
        severity: FormSeverity.low,
        repPhaseLabel: 'STEP IN FRAME',
      );
    }

    final hipAngle = angle(sh!, hip!, knee!);
    final progress = ((135.0 - hipAngle) / (135.0 - 72.0)).clamp(0.0, 1.0);
    final isAtPeak = hipAngle <= 85.0;
    final isAtStart = hipAngle >= 118.0;

    String phaseLabel;
    String primaryFeedback;
    String primaryTip;

    if (isAtPeak) {
      phaseLabel = 'TOP CRUNCH • LOWER WITH CONTROL';
      primaryFeedback = '🔥 Full Crunch (${hipAngle.round()}°) — Lower Back Down';
      primaryTip = 'Unroll your spine smoothly to the mat';
    } else if (isAtStart) {
      phaseLabel = 'READY • CURL UP';
      primaryFeedback = 'Engage Core — Curl Torso Up Toward Knees';
      primaryTip = 'Exhale as you lift your shoulder blades off the floor';
    } else {
      phaseLabel = 'CRUNCHING (${(progress * 100).round()}%)';
      primaryFeedback = 'Curl Up Slightly More (${hipAngle.round()}° → 80°)';
      primaryTip = 'Keep chin neutral — avoid pulling on your neck';
    }

    return PostureResult(
      isCorrect: true,
      feedback: primaryFeedback,
      tip: primaryTip,
      primaryAngle: hipAngle,
      primaryJoint: hipType,
      severity: FormSeverity.good,
      formScore: 93.0,
      phaseProgress: progress,
      repPhaseLabel: phaseLabel,
      isAtPeak: isAtPeak,
      isAtStart: isAtStart,
    );
  }
}
