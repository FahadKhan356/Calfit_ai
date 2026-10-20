import 'package:flutter/material.dart';

enum FormSeverity {
  good, // green — correct form
  low, // yellow — minor issue
  medium, // orange — fix this
  high, // red — INJURY RISK — voice + haptic alert
}

/// Feedback for a single joint issue in a rep
class JointFeedback {
  final String joint; // e.g. "Left Knee"
  final String issue; // e.g. "Caving inward"
  final double angle; // measured angle
  final double idealAngle; // target ideal angle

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
  final String? tip; // optional coaching tip
  final FormSeverity severity;
  final double? angle; // primary joint angle for display
  final bool isInjuryRisk; // triggers voice + vibration

  /// Form quality score 0–100. null = not enough data yet.
  final double? formScore;

  /// Detailed per-joint breakdown for AI feedback panel
  final List<JointFeedback> jointBreakdown;

  const PostureResult({
    required this.isCorrect,
    required this.feedback,
    this.tip,
    this.severity = FormSeverity.low,
    this.angle,
    this.isInjuryRisk = false,
    this.formScore,
    this.jointBreakdown = const [],
  });

  // Factory: Good form
  factory PostureResult.good(
    String feedback, {
    double? angle,
    double? formScore,
    List<JointFeedback> joints = const [],
  }) =>
      PostureResult(
        isCorrect: true,
        feedback: feedback,
        severity: FormSeverity.good,
        angle: angle,
        formScore: formScore ?? 92,
        jointBreakdown: joints,
      );

  // Factory: Injury risk
  factory PostureResult.injury(
    String feedback, {
    String? tip,
    double? angle,
    List<JointFeedback> joints = const [],
  }) =>
      PostureResult(
        isCorrect: false,
        feedback: feedback,
        tip: tip,
        severity: FormSeverity.high,
        isInjuryRisk: true,
        angle: angle,
        formScore: 20,
        jointBreakdown: joints,
      );

  Color get feedbackColor {
    switch (severity) {
      case FormSeverity.good:
        return const Color(0xFF34C759);
      case FormSeverity.low:
        return const Color(0xFFFFCC00);
      case FormSeverity.medium:
        return const Color(0xFFFFA040);
      case FormSeverity.high:
        return const Color(0xFFE53935);
    }
  }

  /// Color for formScore ring
  Color get scoreColor {
    final s = formScore ?? 0;
    if (s >= 85) return const Color(0xFF34C759); // Green
    if (s >= 65) return const Color(0xFFFFCC00); // Yellow
    if (s >= 45) return const Color(0xFFFFA040); // Orange
    return const Color(0xFFEF4444); // Red
  }

  String get severityLabel {
    switch (severity) {
      case FormSeverity.good:
        return '✓ Good Form';
      case FormSeverity.low:
        return '⚠️ Form Tip';
      case FormSeverity.medium:
        return '⚠️ Fix Form';
      case FormSeverity.high:
        return '🚨 INJURY RISK';
    }
  }

  /// Letter grade for rep quality
  String get repGrade {
    final s = formScore ?? 0;
    if (s >= 90) return 'A+';
    if (s >= 85) return 'A';
    if (s >= 80) return 'B+';
    if (s >= 75) return 'B';
    if (s >= 65) return 'C';
    if (s >= 50) return 'D';
    return 'F';
  }
}
