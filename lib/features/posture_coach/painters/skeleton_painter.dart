import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../models/posture_result.dart';
import 'coordinates_translator.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// FitFuel AI SkeletonPainter — AAA-Grade Biomechanical Overlay
///
/// Features:
/// • Neon color-coded bones (Green=good, Amber=warning, Red=injury)
/// • Glow bloom on joint nodes (halo → aura → nucleus layered dots)
/// • Angle arc drawn at key joint (sweep arc showing the measured angle)
/// • Form score ring overlay on the main vertex joint
/// • Bilateral symmetry indicator lines
/// • Confidence fade — low-confidence joints drawn translucent
/// ─────────────────────────────────────────────────────────────────────────
class SkeletonPainter extends CustomPainter {
  final Pose pose;
  final Size absoluteImageSize;
  final InputImageRotation rotation;
  final CameraLensDirection cameraDirection;
  final PostureResult? postureResult;

  const SkeletonPainter({
    required this.pose,
    required this.absoluteImageSize,
    required this.rotation,
    required this.cameraDirection,
    this.postureResult,
  });

  static const double _minLikelihood = 0.30;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    if (absoluteImageSize.width <= 0 || absoluteImageSize.height <= 0) return;

    final isInjury = postureResult?.isInjuryRisk ?? false;
    final isFaulty = !(postureResult?.isCorrect ?? true);
    final score = postureResult?.formScore;

    // ── 1. Draw Skeletal Connections (Bones) ─────────────────────────────────
    final connections = _buildConnections();
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final conn in connections) {
      final a = pose.landmarks[conn[0]];
      final b = pose.landmarks[conn[1]];
      if (a == null || b == null) continue;
      if (a.likelihood < _minLikelihood || b.likelihood < _minLikelihood) continue;

      final p1 = _project(a, canvasSize);
      final p2 = _project(b, canvasSize);

      final minConf = min(a.likelihood, b.likelihood);
      final alpha = ((minConf - _minLikelihood) / (1.0 - _minLikelihood)).clamp(0.5, 1.0);

      Color boneColor;
      if (isInjury) {
        boneColor = const Color(0xFFEF4444);
      } else if (isFaulty) {
        boneColor = const Color(0xFFF59E0B);
      } else {
        boneColor = _connectionColor(conn[0]);
      }

      // Outer glow bloom
      linePaint
        ..color = boneColor.withValues(alpha: 0.28 * alpha)
        ..strokeWidth = 8.0;
      canvas.drawLine(p1, p2, linePaint);

      // Mid aura
      linePaint
        ..color = boneColor.withValues(alpha: 0.55 * alpha)
        ..strokeWidth = 3.8;
      canvas.drawLine(p1, p2, linePaint);

      // Inner crisp neon line
      linePaint
        ..color = boneColor.withValues(alpha: 0.95 * alpha)
        ..strokeWidth = 2.2;
      canvas.drawLine(p1, p2, linePaint);
    }

    // ── 2. Draw Landmark Joints (Nodes) ──────────────────────────────────────
    final dotPaint = Paint()..style = PaintingStyle.fill;
    for (final entry in pose.landmarks.entries) {
      final lm = entry.value;
      if (lm.likelihood < _minLikelihood) continue;

      final pt = _project(lm, canvasSize);
      final alpha = ((lm.likelihood - _minLikelihood) / (1.0 - _minLikelihood)).clamp(0.4, 1.0);

      final jointColor = isInjury
          ? const Color(0xFFEF4444)
          : (isFaulty ? const Color(0xFFF59E0B) : _jointColor(entry.key));

      // Outer halo glow
      dotPaint.color = jointColor.withValues(alpha: 0.20 * alpha);
      canvas.drawCircle(pt, 10, dotPaint);

      // Mid aura
      dotPaint.color = jointColor.withValues(alpha: 0.55 * alpha);
      canvas.drawCircle(pt, 5.5, dotPaint);

      // Center bright nucleus
      dotPaint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(pt, 2.5, dotPaint);
    }

    // ── 3. Draw Angle Arc at Key Joint ───────────────────────────────────────
    if (postureResult?.angle != null) {
      _drawAngleArc(canvas, canvasSize, postureResult!.angle!);
    }

    // ── 4. Draw Form Score Badge ──────────────────────────────────────────────
    if (score != null) {
      _drawFormScoreBadge(canvas, canvasSize, score);
    }
  }

  // Project landmark to canvas pixel using CoordinatesTranslator
  Offset _project(PoseLandmark lm, Size canvasSize) => CoordinatesTranslator.translate(
        x: lm.x,
        y: lm.y,
        canvasSize: canvasSize,
        imageSize: absoluteImageSize,
        rotation: rotation,
        cameraLensDirection: cameraDirection,
      );

  // ── Angle Arc: Draw sweep arc between two limbs at the vertex joint ─────────
  void _drawAngleArc(Canvas canvas, Size canvasSize, double angleDeg) {
    // Identify vertex joint (elbow preferred, then knee)
    PoseLandmark? vertex = pose.landmarks[PoseLandmarkType.leftElbow] ??
        pose.landmarks[PoseLandmarkType.rightElbow] ??
        pose.landmarks[PoseLandmarkType.leftKnee] ??
        pose.landmarks[PoseLandmarkType.rightKnee] ??
        pose.landmarks[PoseLandmarkType.leftHip] ??
        pose.landmarks[PoseLandmarkType.rightHip];

    if (vertex == null || vertex.likelihood < _minLikelihood) return;

    final pt = _project(vertex, canvasSize);
    final isGood = postureResult?.isCorrect ?? false;
    final arcColor = isGood ? const Color(0xFF34C759) : const Color(0xFFF59E0B);
    final arcRadius = 22.0;

    // Draw sweep arc
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = arcColor.withValues(alpha: 0.85);

    canvas.drawArc(
      Rect.fromCircle(center: pt, radius: arcRadius),
      -pi / 2,
      angleDeg * pi / 180,
      false,
      arcPaint,
    );

    // Fill translucent sector
    final sectorPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = arcColor.withValues(alpha: 0.10);
    canvas.drawArc(
      Rect.fromCircle(center: pt, radius: arcRadius),
      -pi / 2,
      angleDeg * pi / 180,
      true,
      sectorPaint,
    );

    // Angle badge text
    final textSpan = TextSpan(
      text: '${angleDeg.round()}°',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
    );
    final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr)..layout();

    final badgeOffset = Offset(pt.dx + arcRadius + 8, pt.dy - arcRadius * 0.5);
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(badgeOffset.dx + textPainter.width / 2 + 6,
            badgeOffset.dy + textPainter.height / 2),
        width: textPainter.width + 14,
        height: textPainter.height + 8,
      ),
      const Radius.circular(8),
    );

    canvas.drawRRect(
      badgeRect,
      Paint()..color = arcColor.withValues(alpha: 0.90),
    );
    textPainter.paint(canvas, badgeOffset + const Offset(6, 0));
  }

  // ── Form Score Ring drawn at top-center of the skeleton (shoulder midpoint) ─
  void _drawFormScoreBadge(Canvas canvas, Size canvasSize, double score) {
    // Use midpoint between shoulders as anchor
    final lShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    if (lShoulder == null || rShoulder == null) return;
    if (lShoulder.likelihood < 0.45 || rShoulder.likelihood < 0.45) return;

    final lPt = _project(lShoulder, canvasSize);
    final rPt = _project(rShoulder, canvasSize);
    final centerX = (lPt.dx + rPt.dx) / 2;
    // Place above shoulders
    final centerY = min(lPt.dy, rPt.dy) - 46;
    final center = Offset(centerX, centerY);
    const ringRadius = 20.0;

    final scoreColor = postureResult?.scoreColor ?? const Color(0xFF34C759);

    // Background ring (dark track)
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..color = Colors.black.withValues(alpha: 0.50),
    );

    // Score progress arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: ringRadius),
      -pi / 2,
      (score / 100) * 2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round
        ..color = scoreColor.withValues(alpha: 0.92),
    );

    // Score number in center
    final scoreText = TextSpan(
      text: '${score.round()}',
      style: TextStyle(
        color: scoreColor,
        fontSize: 11,
        fontWeight: FontWeight.w900,
      ),
    );
    final tp = TextPainter(text: scoreText, textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  Color _jointColor(PoseLandmarkType type) {
    if (_isArm(type)) return const Color(0xFF818CF8); // Neon Indigo
    if (_isLeg(type)) return const Color(0xFF34D399); // Emerald Green
    return const Color(0xFF00E5FF); // Electric Cyan (Torso/Head)
  }

  Color _connectionColor(PoseLandmarkType type) => _jointColor(type);

  bool _isArm(PoseLandmarkType t) => const [
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.leftElbow,
        PoseLandmarkType.rightElbow,
        PoseLandmarkType.leftWrist,
        PoseLandmarkType.rightWrist,
      ].contains(t);

  bool _isLeg(PoseLandmarkType t) => const [
        PoseLandmarkType.leftHip,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.leftKnee,
        PoseLandmarkType.rightKnee,
        PoseLandmarkType.leftAnkle,
        PoseLandmarkType.rightAnkle,
      ].contains(t);

  List<List<PoseLandmarkType>> _buildConnections() => [
        // Face
        [PoseLandmarkType.leftEar, PoseLandmarkType.leftEye],
        [PoseLandmarkType.rightEar, PoseLandmarkType.rightEye],
        [PoseLandmarkType.leftEye, PoseLandmarkType.nose],
        [PoseLandmarkType.rightEye, PoseLandmarkType.nose],
        // Torso Box
        [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
        [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
        [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
        [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
        // Left arm
        [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
        [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
        // Right arm
        [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
        [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
        // Left leg
        [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
        [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
        // Right leg
        [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
        [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
      ];

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.pose != pose ||
      old.rotation != rotation ||
      old.postureResult != postureResult;
}
