import 'dart:math';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// Velocity-Adaptive Exponential Moving Average Joint Smoother
///
/// Key improvements over plain EMA:
/// 1. Velocity-adaptive alpha — fast movement = higher alpha (more responsive)
///    slow/still joints = lower alpha (more smoothing)
/// 2. Outlier rejection — drops frames where joint jumps > 15% screen in 1 frame
/// 3. Confidence-weighted blending — low-confidence frames pull toward history
/// 4. Per-landmark alpha tuning — extremities (wrist/ankle) are noisier → lower base alpha
/// ─────────────────────────────────────────────────────────────────────────
class PoseSmoother {
  final Map<PoseLandmarkType, _JointHistory> _history = {};

  // Base alpha per joint group
  static const double _alphaCore = 0.60; // Hips/shoulders — stable
  static const double _alphaLimbs = 0.55; // Knee/elbow
  static const double _alphaExtremity = 0.48; // Wrist/ankle — noisiest

  // Max plausible velocity (normalized coords / frame) before outlier rejection
  static const double _maxVelocity = 0.12;

  Pose smooth(Pose raw) {
    final smoothed = <PoseLandmarkType, PoseLandmark>{};

    for (final entry in raw.landmarks.entries) {
      final type = entry.key;
      final lm = entry.value;

      final prev = _history[type];

      // First frame or very low confidence: accept raw and seed history
      if (prev == null || lm.likelihood < 0.30) {
        _history[type] = _JointHistory(lm.x, lm.y, lm.z);
        smoothed[type] = lm;
        continue;
      }

      // Outlier rejection: skip frames with physically impossible jumps
      final dx = (lm.x - prev.x).abs();
      final dy = (lm.y - prev.y).abs();
      if (dx > _maxVelocity || dy > _maxVelocity) {
        // Use previous position with degraded confidence
        smoothed[type] = PoseLandmark(
          type: type,
          x: prev.x,
          y: prev.y,
          z: prev.z,
          likelihood: lm.likelihood * 0.5,
        );
        continue;
      }

      // Velocity magnitude (how fast the joint is moving this frame)
      final velocity = sqrt(dx * dx + dy * dy);

      // Base alpha for this landmark type
      final baseAlpha = _baseAlpha(type);

      // Adaptive alpha: more movement → higher alpha (track faster)
      // Still joints stay more smoothed (lower alpha)
      final velocityBoost = (velocity / _maxVelocity).clamp(0.0, 1.0) * 0.20;
      final confidenceWeight = lm.likelihood.clamp(0.3, 1.0);

      // Final alpha: base + velocity adaptation, modulated by confidence
      final alpha = ((baseAlpha + velocityBoost) * confidenceWeight).clamp(0.25, 0.90);

      final sx = alpha * lm.x + (1 - alpha) * prev.x;
      final sy = alpha * lm.y + (1 - alpha) * prev.y;
      final sz = alpha * lm.z + (1 - alpha) * prev.z;

      _history[type] = _JointHistory(sx, sy, sz);

      smoothed[type] = PoseLandmark(
        type: type,
        x: sx,
        y: sy,
        z: sz,
        likelihood: lm.likelihood,
      );
    }

    return Pose(landmarks: smoothed);
  }

  /// Computes mean joint velocity across all visible landmarks in this frame
  /// Useful for detecting still vs active movement phases
  double meanVelocity(Pose raw) {
    double total = 0;
    int count = 0;
    for (final entry in raw.landmarks.entries) {
      final prev = _history[entry.key];
      if (prev == null) continue;
      final lm = entry.value;
      if (lm.likelihood < 0.45) continue;
      final v = sqrt(pow(lm.x - prev.x, 2) + pow(lm.y - prev.y, 2));
      total += v;
      count++;
    }
    return count > 0 ? total / count : 0.0;
  }

  void reset() => _history.clear();

  static double _baseAlpha(PoseLandmarkType type) {
    const extremities = [
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
      PoseLandmarkType.leftIndex,
      PoseLandmarkType.rightIndex,
      PoseLandmarkType.leftPinky,
      PoseLandmarkType.rightPinky,
      PoseLandmarkType.leftThumb,
      PoseLandmarkType.rightThumb,
    ];
    const limbs = [
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftHeel,
      PoseLandmarkType.rightHeel,
    ];
    if (extremities.contains(type)) return _alphaExtremity;
    if (limbs.contains(type)) return _alphaLimbs;
    return _alphaCore;
  }
}

class _JointHistory {
  final double x;
  final double y;
  final double z;

  const _JointHistory(this.x, this.y, this.z);
}
