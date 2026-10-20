import 'dart:math';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../models/exercise_model.dart';
import '../models/posture_result.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// FitFuel AI PoseAnalyzer — Next-Gen Form Analysis Engine
///
/// Key upgrades:
/// • Per-exercise formScore (0–100) using angle deviation penalty model
/// • JointFeedback breakdown per rep for AI coaching panel
/// • Bilateral symmetry checks (left vs right balance)
/// • Multi-joint composite scoring
/// • Depth quality scoring for squats/lunges
/// ─────────────────────────────────────────────────────────────────────────
class PoseAnalyzer {
  // ── Angle between 3 joints (b = vertex/middle joint) ─────────────
  static double angle(PoseLandmark a, PoseLandmark b, PoseLandmark c) {
    final radians =
        atan2(c.y - b.y, c.x - b.x) - atan2(a.y - b.y, a.x - b.x);
    double deg = radians.abs() * 180 / pi;
    if (deg > 180) deg = 360 - deg;
    return deg;
  }

  // ── Landmark reliability check (>= 50% confidence) ───────────────
  static bool _reliable(PoseLandmark? lm) =>
      lm != null && lm.likelihood >= 0.35;

  /// Compute a penalty score given actual vs ideal angle.
  /// penalty increases quadratically from ideal — small deviations are OK.
  static double _anglePenalty(double actual, double ideal, {double maxPenalty = 40.0}) {
    final deviation = (actual - ideal).abs();
    // Quadratic penalty: deviations up to 5° are nearly free, then steep
    final normalized = min(deviation / 45.0, 1.0);
    return maxPenalty * normalized * normalized;
  }

  // ── Main analyze method ───────────────────────────────────────────
  static PostureResult analyze(ExerciseType type, Pose pose) {
    switch (type) {
      case ExerciseType.squat:
        return _squat(pose);
      case ExerciseType.pushUp:
        return _pushUp(pose);
      case ExerciseType.lunge:
        return _lunge(pose);
      case ExerciseType.plank:
        return _plank(pose);
      case ExerciseType.bicepCurl:
        return _bicepCurl(pose);
      case ExerciseType.shoulderPress:
        return _shoulderPress(pose);
      case ExerciseType.deadlift:
        return _deadlift(pose);
      case ExerciseType.pullUp:
        return _pullUp(pose);
      case ExerciseType.lateralRaise:
        return _lateralRaise(pose);
      case ExerciseType.sitUp:
        return _sitUp(pose);
    }
  }

  // ════════════════════════════════════════════════
  //  SQUAT — Precision biomechanical analysis
  // ════════════════════════════════════════════════
  static PostureResult _squat(Pose pose) {
    final lm = pose.landmarks;
    final lHip = lm[PoseLandmarkType.leftHip];
    final rHip = lm[PoseLandmarkType.rightHip];
    final lKnee = lm[PoseLandmarkType.leftKnee];
    final rKnee = lm[PoseLandmarkType.rightKnee];
    final lAnkle = lm[PoseLandmarkType.leftAnkle];
    final rAnkle = lm[PoseLandmarkType.rightAnkle];
    final lShoulder = lm[PoseLandmarkType.leftShoulder];
    final rShoulder = lm[PoseLandmarkType.rightShoulder];

    final hip = lHip ?? rHip;
    final knee = lKnee ?? rKnee;
    final ankle = lAnkle ?? rAnkle;
    final shoulder = lShoulder ?? rShoulder;

    if (!_reliable(hip) || !_reliable(knee) || !_reliable(ankle)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Step back — full lower body must be in view',
        severity: FormSeverity.low,
      );
    }

    final kneeAngle = angle(hip!, knee!, ankle!);
    final backAngle =
        shoulder != null ? angle(shoulder, hip, knee) : 180.0;

    final joints = <JointFeedback>[];
    double score = 100.0;

    // ── Back rounding (HIGHEST INJURY RISK) ──
    if (backAngle < 155) {
      final penalty = (155 - backAngle) * 2.5;
      score -= min(penalty, 70);
      joints.add(JointFeedback(
        joint: 'Lower Back',
        issue: 'Rounding forward',
        angle: backAngle,
        idealAngle: 170,
      ));
      if (backAngle < 150) {
        return PostureResult.injury(
          '🚨 STOP — kamar round ho rahi hai',
          tip: 'Chest high, arch spine neutrally to avoid lumbar injury',
          angle: backAngle,
          joints: joints,
        );
      }
    }

    // ── Knee valgus (knees caving in) ──
    if (lKnee != null && rKnee != null && lAnkle != null && rAnkle != null) {
      if (lKnee.likelihood >= 0.5 && rKnee.likelihood >= 0.5) {
        final kneeWidth = (lKnee.x - rKnee.x).abs();
        final ankleWidth = (lAnkle.x - rAnkle.x).abs();
        if (kneeWidth < ankleWidth * 0.70) {
          score -= 35;
          joints.add(JointFeedback(
            joint: 'Knees',
            issue: 'Caving inward (valgus)',
            angle: kneeWidth / ankleWidth * 100,
            idealAngle: 100,
          ));
          return PostureResult(
            isCorrect: false,
            feedback: 'Knees caving in — push knees out over toes',
            severity: FormSeverity.high,
            isInjuryRisk: true,
            formScore: score.clamp(0, 100),
            jointBreakdown: joints,
          );
        }
      }
    }

    // ── Bilateral symmetry: check if hips are level ──
    if (lHip != null && rHip != null && lHip.likelihood > 0.5 && rHip.likelihood > 0.5) {
      final hipLevelDiff = (lHip.y - rHip.y).abs();
      if (hipLevelDiff > 0.04) {
        score -= 12;
        joints.add(JointFeedback(
          joint: 'Hips',
          issue: 'Uneven — tilting to one side',
          angle: hipLevelDiff * 1000,
          idealAngle: 0,
        ));
      }
    }

    // ── Depth quality ──
    if (kneeAngle > 140) {
      score -= _anglePenalty(kneeAngle, 95, maxPenalty: 30);
      joints.add(JointFeedback(
        joint: 'Knee',
        issue: 'Not deep enough',
        angle: kneeAngle,
        idealAngle: 95,
      ));
      return PostureResult(
        isCorrect: false,
        feedback: 'Aur neeche jao — squat lower (${kneeAngle.round()}°)',
        severity: FormSeverity.low,
        angle: kneeAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    if (kneeAngle < 65) {
      score -= _anglePenalty(kneeAngle, 90, maxPenalty: 20);
      joints.add(JointFeedback(
        joint: 'Knee',
        issue: 'Too deep — going past 90°',
        angle: kneeAngle,
        idealAngle: 90,
      ));
      return PostureResult(
        isCorrect: false,
        feedback: 'Thora upar aao — too deep (${kneeAngle.round()}°)',
        severity: FormSeverity.medium,
        angle: kneeAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    // Ideal depth bonus
    if (kneeAngle >= 85 && kneeAngle <= 105) {
      score += 5; // Bonus for perfect depth
    }
    score -= _anglePenalty(kneeAngle, 95, maxPenalty: 10);
    score = score.clamp(0, 100);

    final label = kneeAngle >= 85 && kneeAngle <= 105
        ? 'Perfect squat depth ✓ (${kneeAngle.round()}°)'
        : 'Good squat position (${kneeAngle.round()}°)';

    return PostureResult.good(label, angle: kneeAngle, formScore: score, joints: joints);
  }

  // ════════════════════════════════════════════════
  //  BICEP CURL — Elbow stability & range of motion
  // ════════════════════════════════════════════════
  static PostureResult _bicepCurl(Pose pose) {
    final lm = pose.landmarks;
    final lShoulder = lm[PoseLandmarkType.leftShoulder];
    final lElbow = lm[PoseLandmarkType.leftElbow];
    final lWrist = lm[PoseLandmarkType.leftWrist];
    final rShoulder = lm[PoseLandmarkType.rightShoulder];
    final rElbow = lm[PoseLandmarkType.rightElbow];
    final rWrist = lm[PoseLandmarkType.rightWrist];

    // Check availability of both right and left arm chains
    final hasRight = rShoulder != null && rElbow != null && rWrist != null &&
        rShoulder.likelihood >= 0.28 && rElbow.likelihood >= 0.28 && rWrist.likelihood >= 0.28;
    final hasLeft = lShoulder != null && lElbow != null && lWrist != null &&
        lShoulder.likelihood >= 0.28 && lElbow.likelihood >= 0.28 && lWrist.likelihood >= 0.28;

    if (!hasRight && !hasLeft) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Position arm in camera view to start curling',
        severity: FormSeverity.low,
      );
    }

    final double? rAngle = hasRight ? angle(rShoulder, rElbow, rWrist) : null;
    final double? lAngle = hasLeft ? angle(lShoulder, lElbow, lWrist) : null;

    // Pick the actively curling arm (whichever arm is flexing / lower angle)
    final bool useRight = (rAngle != null && lAngle != null)
        ? (rAngle <= lAngle)
        : (rAngle != null);

    final shoulder = (useRight ? rShoulder : lShoulder)!;
    final elbow = (useRight ? rElbow : lElbow)!;
    final double elbowAngle = (useRight ? rAngle : lAngle)!;

    final joints = <JointFeedback>[];
    double score = 100.0;

    // Elbow forward swing cheat check (excessive forward drift)
    final verticalUpperArm = (elbow.y - shoulder.y).abs();
    final horizontalDrift = (elbow.x - shoulder.x).abs();
    if (verticalUpperArm > 50 && horizontalDrift > verticalUpperArm * 0.70) {
      score -= 20;
      joints.add(JointFeedback(
        joint: 'Elbow',
        issue: 'Swinging forward',
        angle: horizontalDrift,
        idealAngle: 0,
      ));
    }

    // Range of motion scoring & coaching feedback
    if (elbowAngle > 140) {
      return PostureResult.good(
        'Arm extended ✓ Now curl up!',
        angle: elbowAngle,
        formScore: score.clamp(0, 100),
        joints: joints,
      );
    }
    if (elbowAngle < 80) {
      score += 5; // Peak contraction bonus
      return PostureResult.good(
        'Peak curl squeeze ✓ Now lower slowly',
        angle: elbowAngle,
        formScore: score.clamp(0, 100),
        joints: joints,
      );
    }

    score -= _anglePenalty(elbowAngle, 90, maxPenalty: 8);
    return PostureResult.good(
      'Curling... (${elbowAngle.round()}°)',
      angle: elbowAngle,
      formScore: score.clamp(0, 100),
      joints: joints,
    );
  }

  // ════════════════════════════════════════════════
  //  PUSH-UP — Body alignment + depth
  // ════════════════════════════════════════════════
  static PostureResult _pushUp(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final elbow = lm[PoseLandmarkType.leftElbow] ?? lm[PoseLandmarkType.rightElbow];
    final wrist = lm[PoseLandmarkType.leftWrist] ?? lm[PoseLandmarkType.rightWrist];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final ankle = lm[PoseLandmarkType.leftAnkle] ?? lm[PoseLandmarkType.rightAnkle];

    if (!_reliable(shoulder) || !_reliable(elbow) || !_reliable(wrist)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Arms not clearly visible — adjust camera angle',
        severity: FormSeverity.low,
      );
    }

    final elbowAngle = angle(shoulder!, elbow!, wrist!);
    final bodyAngle = (hip != null && ankle != null) ? angle(shoulder, hip, ankle) : 180.0;
    final joints = <JointFeedback>[];
    double score = 100.0;

    // Body alignment checks
    if (bodyAngle < 155) {
      score -= (155 - bodyAngle) * 2;
      joints.add(JointFeedback(joint: 'Hips', issue: 'Sagging down', angle: bodyAngle, idealAngle: 175));
      return PostureResult.injury(
        '🚨 Hips sagging — tighten core NOW',
        tip: 'Sagging hips put intense pressure on lower vertebrae',
        angle: bodyAngle,
        joints: joints,
      );
    }

    if (bodyAngle > 195) {
      score -= 20;
      joints.add(JointFeedback(joint: 'Hips', issue: 'Too high (piked)', angle: bodyAngle, idealAngle: 175));
      return PostureResult(
        isCorrect: false,
        feedback: 'Hips too high — straighten body like a plank',
        severity: FormSeverity.medium,
        angle: bodyAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    // Body alignment score
    score -= _anglePenalty(bodyAngle, 175, maxPenalty: 15);

    if (elbowAngle < 90) {
      score += 5;
      return PostureResult.good('Great depth ✓ Push back up!',
          angle: elbowAngle, formScore: score.clamp(0, 100), joints: joints);
    }
    if (elbowAngle > 155) {
      return PostureResult.good('Top position ✓ Lower down slowly',
          angle: elbowAngle, formScore: score.clamp(0, 100), joints: joints);
    }

    score -= _anglePenalty(elbowAngle, 90, maxPenalty: 10);
    return PostureResult.good('Good push-up form ✓ (${elbowAngle.round()}°)',
        angle: elbowAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  DEADLIFT — Spinal neutrality is everything
  // ════════════════════════════════════════════════
  static PostureResult _deadlift(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final knee = lm[PoseLandmarkType.leftKnee] ?? lm[PoseLandmarkType.rightKnee];

    if (!_reliable(shoulder) || !_reliable(hip) || !_reliable(knee)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Step back — full body side view required',
        severity: FormSeverity.low,
      );
    }

    final backAngle = angle(shoulder!, hip!, knee!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (backAngle < 155) {
      score -= (155 - backAngle) * 2.5;
      joints.add(JointFeedback(joint: 'Spine', issue: 'Rounding', angle: backAngle, idealAngle: 175));
      return PostureResult.injury(
        '🚨 STOP — kamar round ho rahi hai',
        tip: 'Rounded spine during pull can cause disc herniation. Chest up!',
        angle: backAngle,
        joints: joints,
      );
    }

    if (backAngle < 170) {
      score -= 30;
      joints.add(JointFeedback(joint: 'Spine', issue: 'Slightly rounded', angle: backAngle, idealAngle: 175));
      return PostureResult(
        isCorrect: false,
        feedback: 'Back slightly rounded — pull shoulder blades back',
        severity: FormSeverity.high,
        isInjuryRisk: true,
        angle: backAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    score -= _anglePenalty(backAngle, 178, maxPenalty: 12);
    final label = backAngle > 175 ? 'Lockout position ✓' : 'Good flat back ✓';
    return PostureResult.good(label, angle: backAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  SHOULDER PRESS — Overhead mechanics
  // ════════════════════════════════════════════════
  static PostureResult _shoulderPress(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final elbow = lm[PoseLandmarkType.leftElbow] ?? lm[PoseLandmarkType.rightElbow];
    final wrist = lm[PoseLandmarkType.leftWrist] ?? lm[PoseLandmarkType.rightWrist];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final knee = lm[PoseLandmarkType.leftKnee] ?? lm[PoseLandmarkType.rightKnee];

    if (!_reliable(shoulder) || !_reliable(elbow)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Stand facing camera with full upper body visible',
        severity: FormSeverity.low,
      );
    }

    final pressAngle = angle(shoulder!, elbow!, wrist ?? elbow);
    final joints = <JointFeedback>[];
    double score = 100.0;

    // Lower back arch check
    if (hip != null && knee != null) {
      final leanBack = angle(shoulder, hip, knee);
      if (leanBack < 155) {
        score -= 35;
        joints.add(JointFeedback(joint: 'Lower Back', issue: 'Arching backward', angle: leanBack, idealAngle: 170));
        return PostureResult.injury(
          '🚨 Lower back arching — brace core',
          tip: 'Arching backwards shifts load from shoulders to spine',
          angle: leanBack,
          joints: joints,
        );
      }
      score -= _anglePenalty(leanBack, 170, maxPenalty: 15);
    }

    if (pressAngle > 155) {
      return PostureResult.good('Overhead lockout ✓ Lower with control',
          angle: pressAngle, formScore: score.clamp(0, 100), joints: joints);
    }
    if (pressAngle < 80) {
      return PostureResult.good('Bottom press position ✓ Drive straight up!',
          angle: pressAngle, formScore: score.clamp(0, 100), joints: joints);
    }

    score -= _anglePenalty(pressAngle, 90, maxPenalty: 10);
    return PostureResult.good('Good overhead form ✓ (${pressAngle.round()}°)',
        angle: pressAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  PLANK — Static hold analysis
  // ════════════════════════════════════════════════
  static PostureResult _plank(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final ankle = lm[PoseLandmarkType.leftAnkle] ?? lm[PoseLandmarkType.rightAnkle];

    if (!_reliable(shoulder) || !_reliable(hip) || !_reliable(ankle)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Position phone at floor level to your side',
        severity: FormSeverity.low,
      );
    }

    final bodyAngle = angle(shoulder!, hip!, ankle!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (bodyAngle < 155) {
      score -= (155 - bodyAngle) * 3;
      joints.add(JointFeedback(joint: 'Hips', issue: 'Sagging', angle: bodyAngle, idealAngle: 175));
      return PostureResult.injury(
        '🚨 Hips sagging — squeeze glutes and abs',
        tip: 'Sagging hips overload lower back muscles',
        angle: bodyAngle,
        joints: joints,
      );
    }
    if (bodyAngle > 195) {
      score -= 20;
      joints.add(JointFeedback(joint: 'Hips', issue: 'Too high (piked)', angle: bodyAngle, idealAngle: 175));
      return PostureResult(
        isCorrect: false,
        feedback: 'Hips too high — bring hips down in line with shoulders',
        severity: FormSeverity.medium,
        angle: bodyAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    score -= _anglePenalty(bodyAngle, 175, maxPenalty: 12);
    return PostureResult.good('Solid plank hold ✓ Keep breathing',
        angle: bodyAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  LUNGE — Hip-knee-ankle chain
  // ════════════════════════════════════════════════
  static PostureResult _lunge(Pose pose) {
    final lm = pose.landmarks;
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final knee = lm[PoseLandmarkType.leftKnee] ?? lm[PoseLandmarkType.rightKnee];
    final ankle = lm[PoseLandmarkType.leftAnkle] ?? lm[PoseLandmarkType.rightAnkle];

    if (!_reliable(hip) || !_reliable(knee) || !_reliable(ankle)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Full lower body must be visible from side',
        severity: FormSeverity.low,
      );
    }

    final kneeAngle = angle(hip!, knee!, ankle!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (kneeAngle > 135) {
      score -= _anglePenalty(kneeAngle, 90, maxPenalty: 25);
      joints.add(JointFeedback(joint: 'Front Knee', issue: 'Not deep enough', angle: kneeAngle, idealAngle: 90));
      return PostureResult(
        isCorrect: false,
        feedback: 'Step forward and lower deeper into lunge',
        severity: FormSeverity.low,
        angle: kneeAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }
    if (kneeAngle < 75) {
      score -= _anglePenalty(kneeAngle, 90, maxPenalty: 20);
      joints.add(JointFeedback(joint: 'Front Knee', issue: 'Knee past toes', angle: kneeAngle, idealAngle: 90));
      return PostureResult(
        isCorrect: false,
        feedback: 'Front knee overshooting toes — step farther',
        severity: FormSeverity.medium,
        angle: kneeAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }

    score -= _anglePenalty(kneeAngle, 90, maxPenalty: 8);
    return PostureResult.good('Ideal 90° lunge angle ✓',
        angle: kneeAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  LATERAL RAISE — Scapular stability
  // ════════════════════════════════════════════════
  static PostureResult _lateralRaise(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final elbow = lm[PoseLandmarkType.leftElbow] ?? lm[PoseLandmarkType.rightElbow];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];

    if (!_reliable(shoulder) || !_reliable(elbow) || !_reliable(hip)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Stand facing camera with arms in frame',
        severity: FormSeverity.low,
      );
    }

    final raiseAngle = angle(hip!, shoulder!, elbow!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (raiseAngle > 105) {
      score -= _anglePenalty(raiseAngle, 90, maxPenalty: 20);
      joints.add(JointFeedback(joint: 'Shoulder', issue: 'Raising too high', angle: raiseAngle, idealAngle: 90));
      return PostureResult(
        isCorrect: false,
        feedback: 'Raising too high — stop at shoulder level',
        severity: FormSeverity.medium,
        angle: raiseAngle,
        formScore: score.clamp(0, 100),
        jointBreakdown: joints,
      );
    }
    if (raiseAngle >= 80 && raiseAngle <= 100) {
      return PostureResult.good('Parallel to floor ✓ Perfect raise',
          angle: raiseAngle, formScore: 97, joints: joints);
    }

    score -= _anglePenalty(raiseAngle, 90, maxPenalty: 10);
    return PostureResult.good('Good tempo, control the descent',
        angle: raiseAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  SIT-UP — Trunk flexion
  // ════════════════════════════════════════════════
  static PostureResult _sitUp(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final hip = lm[PoseLandmarkType.leftHip] ?? lm[PoseLandmarkType.rightHip];
    final knee = lm[PoseLandmarkType.leftKnee] ?? lm[PoseLandmarkType.rightKnee];

    if (!_reliable(shoulder) || !_reliable(hip) || !_reliable(knee)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Side floor view needed for sit-up tracking',
        severity: FormSeverity.low,
      );
    }

    final sitAngle = angle(shoulder!, hip!, knee!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (sitAngle < 75) {
      score += 3;
      return PostureResult.good('Top crunch position ✓ Lower slowly',
          angle: sitAngle, formScore: score.clamp(0, 100), joints: joints);
    }
    if (sitAngle > 140) {
      return PostureResult.good('Bottom position ✓ Contract abs up!',
          angle: sitAngle, formScore: score.clamp(0, 100), joints: joints);
    }

    score -= _anglePenalty(sitAngle, 90, maxPenalty: 8);
    return PostureResult.good('Keep core engaged (${sitAngle.round()}°)',
        angle: sitAngle, formScore: score.clamp(0, 100), joints: joints);
  }

  // ════════════════════════════════════════════════
  //  PULL-UP — Lat engagement + ROM
  // ════════════════════════════════════════════════
  static PostureResult _pullUp(Pose pose) {
    final lm = pose.landmarks;
    final shoulder = lm[PoseLandmarkType.leftShoulder] ?? lm[PoseLandmarkType.rightShoulder];
    final elbow = lm[PoseLandmarkType.leftElbow] ?? lm[PoseLandmarkType.rightElbow];
    final wrist = lm[PoseLandmarkType.leftWrist] ?? lm[PoseLandmarkType.rightWrist];

    if (!_reliable(shoulder) || !_reliable(elbow) || !_reliable(wrist)) {
      return const PostureResult(
        isCorrect: false,
        feedback: 'Full upper body must be visible on pull-up bar',
        severity: FormSeverity.low,
      );
    }

    final pullAngle = angle(shoulder!, elbow!, wrist!);
    final joints = <JointFeedback>[];
    double score = 100.0;

    if (pullAngle < 70) {
      score += 5;
      return PostureResult.good('Chin over bar ✓ Lower with control',
          angle: pullAngle, formScore: score.clamp(0, 100), joints: joints);
    }
    if (pullAngle > 155) {
      return PostureResult.good('Dead hang ✓ Engage lats and pull up!',
          angle: pullAngle, formScore: score.clamp(0, 100), joints: joints);
    }

    score -= _anglePenalty(pullAngle, 90, maxPenalty: 10);
    return PostureResult.good('Strong pull form ✓ (${pullAngle.round()}°)',
        angle: pullAngle, formScore: score.clamp(0, 100), joints: joints);
  }
}
