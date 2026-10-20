import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Accurate coordinate translator mapping ML Kit BlazePose coordinates
/// to Flutter canvas space, handling sensor rotation and front-camera mirror.
class CoordinatesTranslator {
  static Offset translate({
    required double x,
    required double y,
    required Size canvasSize,
    required Size imageSize,
    required InputImageRotation rotation,
    required CameraLensDirection cameraLensDirection,
  }) {
    if (imageSize.width <= 0 || imageSize.height <= 0) return Offset.zero;

    double mappedX;
    double mappedY;

    switch (rotation) {
      case InputImageRotation.rotation90deg:
        mappedX = x *
            canvasSize.width /
            (Platform.isIOS ? imageSize.width : imageSize.height);
        mappedY = y *
            canvasSize.height /
            (Platform.isIOS ? imageSize.height : imageSize.width);
        break;
      case InputImageRotation.rotation270deg:
        mappedX = canvasSize.width -
            x *
                canvasSize.width /
                (Platform.isIOS ? imageSize.width : imageSize.height);
        mappedY = y *
            canvasSize.height /
            (Platform.isIOS ? imageSize.height : imageSize.width);
        break;
      default:
        mappedX = x * canvasSize.width / imageSize.width;
        mappedY = y * canvasSize.height / imageSize.height;
        break;
    }

    // Mirror horizontally for front-facing camera preview
    if (cameraLensDirection == CameraLensDirection.front) {
      mappedX = canvasSize.width - mappedX;
    }

    return Offset(
      mappedX.clamp(0.0, canvasSize.width),
      mappedY.clamp(0.0, canvasSize.height),
    );
  }
}
