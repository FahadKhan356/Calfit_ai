import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Severity levels for posture issues
enum FormSeverity {
  good,   // Green — optimal form
  low,    // Yellow — minor adjustment needed
  medium, // Orange — significant form break
  high,   // Red — injury risk!
}

/// Per-joint feedback item for the AI breakdown panel
class JointFeedback {
  final String joint;       // e.g. 'Left Knee', 'Spine', 'Hip'
  final String issue;       // e.g. 'Caving inward 14°'
  final double angle;       // Measured angle
  final double idealAngle;  // Target angle

  const JointFeedback({
    required this.joint,
    required this.issue,
    required this.angle,
    required this.idealAngle,
  });
}

class PostureResult {
  final bool isCorrect;
  final String feedback;
  final String? tip;         // Actionable coaching cue
  final double? primaryAngle;
  final PoseLandmarkType? primaryJoint; // Exact landmark for angle arc overlay
  final FormSeverity severity;
  final Set<PoseLandmarkType> problemJoints;
  final double? formScore;   // 0–100 overall form score for this frame
  final List<JointFeedback> jointBreakdown;
  final double phaseProgress; // 0.0 (start) -> 1.0 (peak target ROM)
  final String repPhaseLabel; // e.g., 'READY', 'LOWER DOWN', 'DRIVE UP', 'HOLD'
  final bool isAtPeak;        // True when user reaches the target peak/depth of the rep
  final bool isAtStart;       // True when user returns to starting/lockout position

  const PostureResult({
    required this.isCorrect,
    required this.feedback,
    this.tip,
    this.primaryAngle,
    this.primaryJoint,
    this.severity = FormSeverity.good,
    this.problemJoints = const {},
    this.formScore,
    this.jointBreakdown = const [],
    this.phaseProgress = 0.0,
    this.repPhaseLabel = 'READY',
    this.isAtPeak = false,
    this.isAtStart = false,
  });

  /// Convenience: a result with good form.
  factory PostureResult.good(
    String feedback, {
    double? angle,
    double? formScore,
    List<JointFeedback> joints = const [],
  }) =>
      PostureResult(
        isCorrect: true,
        feedback: feedback,
        primaryAngle: angle,
        formScore: formScore ?? 92,
        jointBreakdown: joints,
      );

  /// Convenience: an injury-risk result (voice + haptic alert upstream).
  factory PostureResult.injury(
    String feedback, {
    String? tip,
    double? angle,
    Set<PoseLandmarkType> problemJoints = const {},
    List<JointFeedback> joints = const [],
  }) =>
      PostureResult(
        isCorrect: false,
        feedback: feedback,
        tip: tip,
        primaryAngle: angle,
        severity: FormSeverity.high,
        problemJoints: problemJoints,
        formScore: 20,
        jointBreakdown: joints,
      );

  /// Color corresponding to current form severity
  Color get feedbackColor {
    switch (severity) {
      case FormSeverity.good:
        return const Color(0xFF34C759); // Apple green
      case FormSeverity.low:
        return const Color(0xFFFFCC00); // Warm yellow
      case FormSeverity.medium:
        return const Color(0xFFFFA040); // Amber orange
      case FormSeverity.high:
        return const Color(0xFFEF4444); // Danger red
    }
  }

  /// Human-readable severity label
  String get severityLabel {
    switch (severity) {
      case FormSeverity.good:
        return 'Great Form';
      case FormSeverity.low:
        return 'Minor Fix';
      case FormSeverity.medium:
        return 'Form Break';
      case FormSeverity.high:
        return '⚠️ Injury Risk';
    }
  }

  /// Letter grade from formScore (for rep summary cards)
  String get formGrade {
    final s = formScore ?? (isCorrect ? 92.0 : 55.0);
    if (s >= 90) return 'A+';
    if (s >= 80) return 'A';
    if (s >= 70) return 'B';
    if (s >= 58) return 'C';
    return 'D';
  }

  /// Color for a specific landmark based on whether it has an issue
  Color colorForLandmark(PoseLandmarkType type) {
    if (problemJoints.contains(type)) {
      return severity == FormSeverity.high
          ? const Color(0xFFEF4444)
          : const Color(0xFFFFA040);
    }
    return const Color(0xFF34C759);
  }

  /// Color for a bone segment connecting two landmarks
  Color colorForBone(PoseLandmarkType a, PoseLandmarkType b) {
    if (problemJoints.contains(a) || problemJoints.contains(b)) {
      if (severity == FormSeverity.high) return const Color(0xFFEF4444);
      if (severity == FormSeverity.medium) return const Color(0xFFFFA040);
      return const Color(0xFFFFCC00);
    }
    return const Color(0xFF34C759);
  }

  bool get isInjuryRisk => severity == FormSeverity.high;
}
