import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Availability status returned before starting a microphone voice session.
enum VoiceAvailability {
  ready,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
}

/// Interface for AI Coach speech-to-text and text-to-speech operations.
abstract class CoachVoiceService {
  bool get isListening;
  bool get isSpeaking;

  Future<VoiceAvailability> ensurePermissions();

  Future<bool> startListening({
    required ValueChanged<String> onPartialResult,
    required ValueChanged<String> onFinalResult,
    ValueChanged<double>? onSoundLevel,
    ValueChanged<String>? onError,
    VoidCallback? onListeningStopped,
  });

  Future<void> stopListening();
  Future<void> cancelListening();

  Future<void> speak(String text, {VoidCallback? onDone});
  Future<void> stopSpeaking();
  Future<void> dispose();
}

/// Default device implementation backed by [SpeechToText] and [FlutterTts].
class DefaultCoachVoiceService implements CoachVoiceService {
  DefaultCoachVoiceService({
    SpeechToText? speech,
    FlutterTts? tts,
  })  : _speech = speech ?? SpeechToText(),
        _tts = tts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _cancelled = false;
  bool _finalDelivered = false;
  String _latestTranscript = '';

  ValueChanged<String>? _onFinalResult;
  ValueChanged<String>? _onError;
  VoidCallback? _onListeningStopped;
  VoidCallback? _pendingSpeakDone;

  @override
  bool get isListening => _isListening;

  @override
  bool get isSpeaking => _isSpeaking;

  @override
  Future<VoiceAvailability> ensurePermissions() async {
    try {
      final micStatus = await Permission.microphone.request();
      if (micStatus.isPermanentlyDenied) {
        return VoiceAvailability.permissionPermanentlyDenied;
      }
      if (!micStatus.isGranted) {
        return VoiceAvailability.permissionDenied;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final speechStatus = await Permission.speech.request();
        if (speechStatus.isPermanentlyDenied) {
          return VoiceAvailability.permissionPermanentlyDenied;
        }
        if (!speechStatus.isGranted) {
          return VoiceAvailability.permissionDenied;
        }
      }

      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: _handleSpeechStatus,
          onError: _handleSpeechError,
          finalTimeout: const Duration(milliseconds: 1200),
        );
      }

      if (!_speechInitialized) {
        final hasPerm = await _speech.hasPermission;
        return hasPerm
            ? VoiceAvailability.unavailable
            : VoiceAvailability.permissionDenied;
      }

      return VoiceAvailability.ready;
    } on Exception catch (_) {
      return VoiceAvailability.unavailable;
    }
  }

  @override
  Future<bool> startListening({
    required ValueChanged<String> onPartialResult,
    required ValueChanged<String> onFinalResult,
    ValueChanged<double>? onSoundLevel,
    ValueChanged<String>? onError,
    VoidCallback? onListeningStopped,
  }) async {
    await stopSpeaking();

    final availability = await ensurePermissions();
    if (availability != VoiceAvailability.ready) {
      return false;
    }

    _cancelled = false;
    _finalDelivered = false;
    _latestTranscript = '';
    _onFinalResult = onFinalResult;
    _onError = onError;
    _onListeningStopped = onListeningStopped;
    _isListening = true;

    try {
      await _speech.listen(
        onResult: (result) {
          if (_cancelled) {
            return;
          }
          final words = result.recognizedWords.trim();
          _latestTranscript = words;
          onPartialResult(words);

          if (result.finalResult && !_finalDelivered) {
            _finalDelivered = true;
            _isListening = false;
            _onFinalResult?.call(words);
          }
        },
        onSoundLevelChange: onSoundLevel,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
        ),
      );
      return true;
    } on Exception catch (e) {
      _isListening = false;
      onError?.call(e.toString());
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    if (!_isListening) {
      return;
    }
    _isListening = false;
    try {
      await _speech.stop();
    } on Exception catch (_) {}

    if (!_cancelled && !_finalDelivered) {
      _finalDelivered = true;
      if (_latestTranscript.isNotEmpty) {
        _onFinalResult?.call(_latestTranscript);
      } else {
        _onListeningStopped?.call();
      }
    }
  }

  @override
  Future<void> cancelListening() async {
    _cancelled = true;
    _isListening = false;
    _latestTranscript = '';
    try {
      await _speech.cancel();
    } on Exception catch (_) {}
    _onListeningStopped?.call();
  }

  Future<void> _initTts() async {
    if (_ttsInitialized) {
      return;
    }
    _tts
      ..setCompletionHandler(_completeSpeaking)
      ..setCancelHandler(_completeSpeaking)
      ..setErrorHandler((_) => _completeSpeaking());

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playAndRecord,
        [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
        ],
      );
    }

    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.50);
    await _tts.setVolume(1);
    await _tts.setPitch(1);
    await _tts.awaitSpeakCompletion(false);
    _ttsInitialized = true;
  }

  @override
  Future<void> speak(String text, {VoidCallback? onDone}) async {
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) {
      onDone?.call();
      return;
    }

    await stopSpeaking();
    _pendingSpeakDone = onDone;
    _isSpeaking = true;

    try {
      await _initTts();
      final result = await _tts.speak(cleaned);
      if (result != 1) {
        _completeSpeaking();
      }
    } on Exception catch (_) {
      _completeSpeaking();
    }
  }

  @override
  Future<void> stopSpeaking() async {
    if (_isSpeaking) {
      try {
        await _tts.stop();
      } on Exception catch (_) {}
    }
    _completeSpeaking();
  }

  @override
  Future<void> dispose() async {
    _cancelled = true;
    _isListening = false;
    try {
      await _speech.cancel();
    } on Exception catch (_) {}
    await stopSpeaking();
  }

  void _handleSpeechStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      if (_isListening && !_cancelled && !_finalDelivered) {
        _isListening = false;
        _finalDelivered = true;
        if (_latestTranscript.isNotEmpty) {
          _onFinalResult?.call(_latestTranscript);
        } else {
          _onListeningStopped?.call();
        }
      }
    }
  }

  void _handleSpeechError(SpeechRecognitionError error) {
    _isListening = false;
    if (_cancelled) {
      return;
    }
    _onError?.call(error.errorMsg);
    _onListeningStopped?.call();
  }

  void _completeSpeaking() {
    _isSpeaking = false;
    final done = _pendingSpeakDone;
    _pendingSpeakDone = null;
    done?.call();
  }
}

