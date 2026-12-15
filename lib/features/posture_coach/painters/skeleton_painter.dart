import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/theme/cf_tokens.dart';
import '../models/posture_result.dart';
import 'coordinates_translator.dart';

class SkeletonPainter extends CustomPainter {
  final Pose pose;
  final Size absoluteImageSize;
  final InputImageRotation rotation;
  final CameraLensDirection cameraDirection;
  final PostureResult postureResult;

  const SkeletonPainter({
    required this.pose,
    required this.absoluteImageSize,
    required this.rotation,
    required this.cameraDirection,
    required this.postureResult,
  });

  static const double _minLikelihood = 0.25;

  static const List<(PoseLandmarkType, PoseLandmarkType)> _bones = [
    // Torso
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
    (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),

    // Left Arm
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
    (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),

    // Right Arm
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
    (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),

    // Left Leg
    (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
    (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),

    // Right Leg
    (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
    (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
  ];

  static const Set<PoseLandmarkType> _majorJoints = {
    PoseLandmarkType.leftShoulder,
    PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftElbow,
    PoseLandmarkType.rightElbow,
    PoseLandmarkType.leftWrist,
    PoseLandmarkType.rightWrist,
    PoseLandmarkType.leftHip,
    PoseLandmarkType.rightHip,
    PoseLandmarkType.leftKnee,
    PoseLandmarkType.rightKnee,
    PoseLandmarkType.leftAnkle,
    PoseLandmarkType.rightAnkle,
  };

  Offset _toCanvas(PoseLandmark lm, Size size) {
    return Offset(
      translateX(lm.x, size, absoluteImageSize, rotation, cameraDirection),
      translateY(lm.y, size, absoluteImageSize, rotation, cameraDirection),
    );
  }

  Color _boneColor(PoseLandmarkType a, PoseLandmarkType b) {
    if (postureResult.problemJoints.contains(a) ||
        postureResult.problemJoints.contains(b)) {
      if (postureResult.severity == FormSeverity.high) return CF.error;
      return CF.warning;
    }
    return CF.volt;
  }

  Color _jointColor(PoseLandmarkType type) {
    if (postureResult.problemJoints.contains(type)) {
      return postureResult.severity == FormSeverity.high
          ? CF.error
          : CF.warning;
    }
    return CF.volt;
  }

  Color _arcColor() {
    switch (postureResult.severity) {
      case FormSeverity.good:
        return CF.volt;
      case FormSeverity.low:
      case FormSeverity.medium:
        return CF.warning;
      case FormSeverity.high:
        return CF.error;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (absoluteImageSize == Size.zero) return;

    // ── 1. Draw Bone Segments with Glow ───────────────────────────
    for (final (typeA, typeB) in _bones) {
      final a = pose.landmarks[typeA];
      final b = pose.landmarks[typeB];
      if (a == null || b == null) continue;
      if (a.likelihood < _minLikelihood || b.likelihood < _minLikelihood) {
        continue;
      }

      final p1 = _toCanvas(a, size);
      final p2 = _toCanvas(b, size);
      final boneColor = _boneColor(typeA, typeB);

      // Soft outer glow
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = boneColor.withValues(alpha: 0.30)
          ..strokeWidth = 10.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );

      // Crisp inner bone line
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = boneColor.withValues(alpha: 0.95)
          ..strokeWidth = 3.8
          ..strokeCap = StrokeCap.round,
      );
    }

    // ── 2. Draw Joint Nodes ──────────────────────────────────────
    for (final entry in pose.landmarks.entries) {
      if (!_majorJoints.contains(entry.key)) continue;
      final lm = entry.value;
      if (lm.likelihood < _minLikelihood) continue;

      final pt = _toCanvas(lm, size);
      final isProblem = postureResult.problemJoints.contains(entry.key);
      final isPrimary = postureResult.primaryJoint == entry.key;
      final jointColor = _jointColor(entry.key);
      final radius = isProblem ? 9.0 : (isPrimary ? 8.5 : 6.5);

      // Pulse ring on primary or problem joint
      if (isProblem || isPrimary) {
        canvas.drawCircle(
          pt,
          radius + 6,
          Paint()
            ..color = jointColor.withValues(alpha: 0.24)
            ..style = PaintingStyle.fill,
        );
      }

      // Outer colored ring
      canvas.drawCircle(
        pt,
        radius,
        Paint()
          ..color = jointColor
          ..style = PaintingStyle.fill,
      );

      // Crisp dark contrast stroke
      canvas.drawCircle(
        pt,
        radius,
        Paint()
          ..color = CF.ink
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke,
      );

      // Inner high-contrast dot
      canvas.drawCircle(
        pt,
        isProblem ? 3.5 : 2.5,
        Paint()
          ..color = isProblem ? Colors.white : CF.ink
          ..style = PaintingStyle.fill,
      );
    }

    // ── 3. Draw Live Angle Arc & Badge on Primary Active Joint ────
    if (postureResult.primaryAngle != null) {
      _drawAngleArc(canvas, size, postureResult.primaryAngle!);
    }
  }

  void _drawAngleArc(Canvas canvas, Size size, double angleVal) {
    PoseLandmark? vertex;
    if (postureResult.primaryJoint != null) {
      vertex = pose.landmarks[postureResult.primaryJoint!];
    }
    vertex ??= pose.landmarks[PoseLandmarkType.leftKnee] ??
        pose.landmarks[PoseLandmarkType.rightKnee] ??
        pose.landmarks[PoseLandmarkType.leftElbow] ??
        pose.landmarks[PoseLandmarkType.rightElbow] ??
        pose.landmarks[PoseLandmarkType.leftHip];

    if (vertex == null || vertex.likelihood < _minLikelihood) return;

    final center = _toCanvas(vertex, size);
    final arcColor = _arcColor();

    // Partial arc representing angle magnitude
    const arcRadius = 24.0;
    final sweepRadians = (angleVal.clamp(0.0, 180.0) / 180.0) * pi;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: arcRadius),
      -pi / 2,
      sweepRadians,
      false,
      Paint()
        ..color = arcColor.withValues(alpha: 0.80)
        ..strokeWidth = 3.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Floating angle pill next to the active joint
    final text = '${angleVal.round()}°';
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: arcColor,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    // Keep badge inside canvas bounds
    final double rawX = center.dx + 16;
    final double rawY = center.dy - 24;
    final double badgeX = rawX.clamp(12.0, max(12.0, size.width - tp.width - 24));
    final double badgeY = rawY.clamp(12.0, max(12.0, size.height - tp.height - 20));
    final badgeCenter = Offset(badgeX + tp.width / 2, badgeY + tp.height / 2);

    final bgRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: badgeCenter,
        width: tp.width + 14,
        height: tp.height + 8,
      ),
      const Radius.circular(8),
    );

    canvas.drawRRect(
      bgRect,
      Paint()..color = CF.ink.withValues(alpha: 0.88),
    );
    canvas.drawRRect(
      bgRect,
      Paint()
        ..color = arcColor.withValues(alpha: 0.90)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );

    tp.paint(canvas, Offset(badgeX, badgeY));
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.pose != pose || old.postureResult != postureResult;
}
