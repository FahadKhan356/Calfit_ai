import 'dart:math';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// Velocity-Adaptive EMA Joint Smoother (Pixel-Space Calibrated)
///
/// Why this matters:
/// • Google ML Kit PoseLandmark (x, y, z) coordinates are in image PIXEL space
///   (e.g., 720×1280), NOT normalized 0..1 space.
/// • Low-confidence landmarks (< 0.20) are blended gently with the previous
///   known position rather than freezing forever.
/// • Fast movements (> 26 px/frame) raise alpha toward 0.78 for zero-lag
///   rep tracking during fast concentric/eccentric phases.
/// • Stationary/slow joints (< 6 px/frame) lower alpha toward 0.30 to eliminate
///   skeleton jitter while holding positions (e.g., Plank, Squat bottom).
/// • Extreme single-frame spikes (> 220 px/frame) are soft-clamped so a noisy
///   frame never teleports the skeleton AND never locks up future frames.
/// ─────────────────────────────────────────────────────────────────────────────
class PoseSmoother {
  // Base smoothing factor (0 = frozen, 1 = raw)
  static const double _minAlpha = 0.30;
  static const double _baseAlpha = 0.52;
  static const double _fastAlpha = 0.80;

  // Pixel-space velocity thresholds (calibrated for 480p–720p camera streams)
  static const double _stillThresholdPx = 5.0;
  static const double _fastThresholdPx = 26.0;
  static const double _maxStepPx = 220.0;

  // Minimum landmark confidence to trust raw measurement fully
  static const double _minConfidence = 0.20;

  final Map<PoseLandmarkType, _SmoothedLandmark> _history = {};

  /// Smooth all landmarks in a detected [Pose] and return a new [Pose]
  /// with stabilized joint coordinates.
  Pose smooth(Pose rawPose) {
    final Map<PoseLandmarkType, PoseLandmark> smoothed = {};

    for (final entry in rawPose.landmarks.entries) {
      final type = entry.key;
      final lm = entry.value;
      final prev = _history[type];

      if (prev == null) {
        // First time seeing this landmark — seed history directly
        _history[type] = _SmoothedLandmark(
          x: lm.x,
          y: lm.y,
          z: lm.z,
          likelihood: lm.likelihood,
        );
        smoothed[type] = lm;
        continue;
      }

      // Compute 2D displacement in pixels from previous smoothed position
      final double dx = lm.x - prev.x;
      final double dy = lm.y - prev.y;
      final double distPx = sqrt(dx * dx + dy * dy);

      // If landmark has very low confidence, blend heavily toward previous
      // known good position so occluded joints don't jump wildly.
      if (lm.likelihood < _minConfidence) {
        const double lowConfAlpha = 0.15;
        final double nx = prev.x + dx * lowConfAlpha;
        final double ny = prev.y + dy * lowConfAlpha;
        final double nz = prev.z + (lm.z - prev.z) * lowConfAlpha;
        final double nLike = prev.likelihood * 0.7 + lm.likelihood * 0.3;

        _history[type] = _SmoothedLandmark(
          x: nx,
          y: ny,
          z: nz,
          likelihood: nLike,
        );
        smoothed[type] = PoseLandmark(
          type: type,
          x: nx,
          y: ny,
          z: nz,
          likelihood: nLike,
        );
        continue;
      }

      // Soft-clamp extreme single-frame spikes (> _maxStepPx) so a single
      // glitch frame doesn't teleport a limb, while still advancing history
      // so the skeleton NEVER freezes.
      double targetX = lm.x;
      double targetY = lm.y;
      if (distPx > _maxStepPx && distPx > 0) {
        final double scale = _maxStepPx / distPx;
        targetX = prev.x + dx * scale;
        targetY = prev.y + dy * scale;
      }

      // Velocity-adaptive alpha:
      // - < 5 px/frame: _minAlpha (0.30) -> rock-solid still posture
      // - 5..26 px/frame: smoothly interpolates _baseAlpha -> _fastAlpha
      // - > 26 px/frame: _fastAlpha (0.80) -> responsive during fast reps
      final double effectiveAlpha;
      if (distPx <= _stillThresholdPx) {
        effectiveAlpha = _minAlpha;
      } else if (distPx >= _fastThresholdPx) {
        effectiveAlpha = _fastAlpha;
      } else {
        final double t = (distPx - _stillThresholdPx) /
            (_fastThresholdPx - _stillThresholdPx);
        effectiveAlpha = _baseAlpha + t * (_fastAlpha - _baseAlpha);
      }

      // Confidence weighting: higher confidence -> closer to effectiveAlpha
      final double confFactor = lm.likelihood.clamp(0.4, 1.0);
      final double alpha = (effectiveAlpha * confFactor).clamp(_minAlpha, _fastAlpha);

      final double sx = prev.x + (targetX - prev.x) * alpha;
      final double sy = prev.y + (targetY - prev.y) * alpha;
      final double sz = prev.z + (lm.z - prev.z) * alpha;
      final double sLike = prev.likelihood * 0.35 + lm.likelihood * 0.65;

      _history[type] = _SmoothedLandmark(
        x: sx,
        y: sy,
        z: sz,
        likelihood: sLike,
      );

      smoothed[type] = PoseLandmark(
        type: type,
        x: sx,
        y: sy,
        z: sz,
        likelihood: sLike,
      );
    }

    return Pose(landmarks: smoothed);
  }

  /// Clear history when switching exercises, cameras, or losing subject
  void reset() => _history.clear();
}

class _SmoothedLandmark {
  final double x;
  final double y;
  final double z;
  final double likelihood;

  const _SmoothedLandmark({
    required this.x,
    required this.y,
    required this.z,
    required this.likelihood,
  });
}
