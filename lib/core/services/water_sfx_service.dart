import 'package:flutter/services.dart';

/// Plays crisp water-fill, undo, and goal-complete sound effects via the
/// native `calfit/sfx` channel (AVAudioPlayer on iOS, MediaPlayer on Android)
/// with a safe fallback to system click sound.
class WaterSfxService {
  WaterSfxService._();

  static final WaterSfxService instance = WaterSfxService._();

  static const MethodChannel _channel = MethodChannel('calfit/sfx');

  Future<void> playFill() => _play('assets/sounds/water_fill.wav');

  Future<void> playRemove() => _play('assets/sounds/water_remove.wav');

  Future<void> playGoal() => _play('assets/sounds/water_goal.wav');

  Future<void> _play(String assetPath) async {
    try {
      await _channel.invokeMethod<bool>('playAsset', {'asset': assetPath});
    } on Object catch (_) {
      await SystemSound.play(SystemSoundType.click);
    }
  }
}
