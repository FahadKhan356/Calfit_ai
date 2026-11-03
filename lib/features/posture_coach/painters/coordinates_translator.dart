import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Translates ML Kit PoseLandmark pixel coordinates into Flutter Canvas coordinates.
///
/// ML Kit returns landmark (x, y) in the upright (rotated) image space:
/// • On iOS (bgra8888) or 0°/180° rotation, upright width = imageSize.width,
///   upright height = imageSize.height.
/// • On Android (nv21 with 90°/270° sensor rotation), upright width = imageSize.height,
///   upright height = imageSize.width.
/// • Front-facing cameras are horizontally mirrored once to match CameraPreview.
double translateX(
  double x,
  Size canvasSize,
  Size imageSize,
  InputImageRotation rotation,
  CameraLensDirection cameraLensDirection,
) {
  if (imageSize.width == 0 || imageSize.height == 0) return x;

  final bool isSwapped = !Platform.isIOS &&
      (rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg);

  final double uprightWidth = isSwapped ? imageSize.height : imageSize.width;
  final double mappedX = x * canvasSize.width / uprightWidth;

  if (cameraLensDirection == CameraLensDirection.front) {
    return canvasSize.width - mappedX;
  }
  return mappedX;
}

double translateY(
  double y,
  Size canvasSize,
  Size imageSize,
  InputImageRotation rotation,
  CameraLensDirection cameraLensDirection,
) {
  if (imageSize.width == 0 || imageSize.height == 0) return y;

  final bool isSwapped = !Platform.isIOS &&
      (rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg);

  final double uprightHeight = isSwapped ? imageSize.width : imageSize.height;
  return y * canvasSize.height / uprightHeight;
}
