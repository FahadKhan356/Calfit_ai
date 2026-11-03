import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vibration/vibration.dart';

import '../../../core/services/local_notification_service.dart';
import '../models/exercise_model.dart';
import '../models/posture_result.dart';
import '../painters/skeleton_painter.dart';
import '../services/calories_calculator.dart';
import '../services/pose_analyzer.dart';
import '../services/pose_smoother.dart';
import '../services/posture_audio_service.dart';
import '../widgets/ai_rep_breakdown_panel.dart';
import '../widgets/feedback_banner.dart';
import '../widgets/rep_counter_widget.dart';

class LivePostureScreen extends StatefulWidget {
  final Exercise exercise;
  const LivePostureScreen({super.key, required this.exercise});

  @override
  State<LivePostureScreen> createState() => _LivePostureScreenState();
}

class _LivePostureScreenState extends State<LivePostureScreen> {
  CameraController? _cameraCtrl;

  // Real-time stream mode BlazePose detector
  final _detector = PoseDetector(
    options: PoseDetectorOptions(
      mode: PoseDetectionMode.stream,
      model: PoseDetectionModel.base,
    ),
  );

  // Pixel-calibrated velocity-adaptive EMA joint smoother
  final _smoother = PoseSmoother();

  bool _isDetecting = false;
  Pose? _currentPose;
  PostureResult _result = const PostureResult(
    isCorrect: true,
    feedback: 'Step into camera view to begin...',
    repPhaseLabel: 'READY',
  );

  // Customizable targets (seeded from widget.exercise)
  late int _targetSets;
  late int _targetReps;
  late int _targetHoldSeconds;
  late int _restDurationSeconds;

  // Rep & Set state machine
  int _repCount = 0; // Current set reps (or current set hold seconds for Plank)
  int _setCount = 1;
  int _completedSetsCount = 0;
  int _totalRepsCompleted = 0; // Total reps across all sets (or total hold seconds)
  bool _isPeakReached = false;
  int _peakFrameStreak = 0;
  DateTime _lastRepTime = DateTime.fromMillisecondsSinceEpoch(0);

  // Rest timer between sets
  bool _isResting = false;
  int _restSecondsRemaining = 0;

  double _liveBurnedKcal = 0.0;
  bool _sessionSaved = false;
  double _userWeight = 70.0;

  int get _effectiveCompletedSets {
    if (_completedSetsCount > 0) return _completedSetsCount;
    if (_totalRepsCompleted > 0 || _seconds > 10) return 1;
    return 0;
  }

  // Per-rep form quality history
  final List<RepSnapshot> _repHistory = [];
  double? _lastRepScore;
  String? _lastRepGrade;
  final List<double> _repScoreBuffer = [];

  bool _showAiPanel = false;

  // Session timer
  int _seconds = 0;
  bool _timerRunning = false;

  // Camera image metadata for coordinate translation
  Size _imageSize = Size.zero;
  InputImageRotation _imageRotation = InputImageRotation.rotation90deg;
  bool _isFrontCamera = true;
  bool _showGuideBanner = true;

  @override
  void initState() {
    super.initState();
    _targetSets = widget.exercise.targetSets;
    _targetReps = widget.exercise.targetReps;
    _targetHoldSeconds = widget.exercise.targetHoldSeconds;
    _restDurationSeconds = widget.exercise.defaultRestSeconds;
    PostureAudioService.init();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _isFrontCamera = camera.lensDirection == CameraLensDirection.front;

      _cameraCtrl = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );

      await _cameraCtrl!.initialize();

      _imageRotation = InputImageRotationValue.fromRawValue(
            camera.sensorOrientation,
          ) ??
          InputImageRotation.rotation90deg;

      final previewSize = _cameraCtrl!.value.previewSize;
      if (previewSize != null) {
        _imageSize = Size(previewSize.width, previewSize.height);
      }

      await _cameraCtrl!.startImageStream(_processCameraImage);
      _startTimer();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[LivePostureScreen] Camera init error: $e');
    }
  }

  void _recalculateLiveBurn() {
    _liveBurnedKcal = CaloriesCalculator.calculate(
      exerciseName: widget.exercise.name,
      sets: _setCount,
      reps: _totalRepsCompleted,
      durationSeconds: _seconds,
      userWeightKg: _userWeight,
    );
  }

  void _startTimer() {
    _timerRunning = true;
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted || !_timerRunning) return false;

      setState(() {
        _seconds++;

        // Handle between-set rest countdown
        if (_isResting) {
          if (_restSecondsRemaining > 1) {
            _restSecondsRemaining--;
            if (_restSecondsRemaining == 3) {
              PostureAudioService.speak('Get ready for Set $_setCount');
            }
          } else {
            _isResting = false;
            _restSecondsRemaining = 0;
            HapticFeedback.mediumImpact();
            PostureAudioService.speak('Start Set $_setCount!');
          }
        } else if (!widget.exercise.hasReps) {
          // Isometric hold exercise (Plank): count hold seconds when posture is valid
          if (_currentPose != null && _result.isAtPeak) {
            _repCount++;
            _totalRepsCompleted++;
            if (_result.formScore != null) {
              _lastRepScore = _result.formScore;
              _lastRepGrade = _result.formGrade;
            }
            if (_repCount >= _targetHoldSeconds) {
              _onSetCompleted();
            }
          }
        }

        _recalculateLiveBurn();
      });
      return true;
    });
  }

  String get _timerDisplay {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isDetecting || !mounted) return;
    _isDetecting = true;

    try {
      final inputImage = _buildInputImage(image);
      if (inputImage == null) {
        _isDetecting = false;
        return;
      }

      _imageSize = Size(image.width.toDouble(), image.height.toDouble());

      final poses = await _detector.processImage(inputImage);
      if (!mounted) {
        _isDetecting = false;
        return;
      }

      if (poses.isEmpty) {
        _smoother.reset();
        _peakFrameStreak = 0;
        if (_currentPose != null) {
          setState(() {
            _currentPose = null;
            _result = const PostureResult(
              isCorrect: false,
              feedback: 'Step into camera view',
              tip: 'Make sure your body is clearly visible in frame',
              severity: FormSeverity.low,
              repPhaseLabel: 'NO POSE DETECTED',
            );
          });
        }
        _isDetecting = false;
        return;
      }

      // Smooth joint coordinates in pixel space
      final smoothedPose = _smoother.smooth(poses.first);
      final result = PoseAnalyzer.analyze(widget.exercise.type, smoothedPose);

      if (!_isResting && widget.exercise.hasReps) {
        // Buffer form scores while actively in a rep
        if (result.formScore != null &&
            (_isPeakReached || result.phaseProgress > 0.35)) {
          _repScoreBuffer.add(result.formScore!);
        }
        _evaluateRepStateMachine(result);
      }

      // Intelligent audio & haptic coaching
      if (!_isResting) {
        if (result.isInjuryRisk) {
          PostureAudioService.speak(result.feedback, isUrgent: true);
          _triggerVibration();
        } else if (!result.isCorrect &&
            result.repPhaseLabel != 'STEP IN FRAME') {
          PostureAudioService.speak(result.feedback);
        }
      }

      setState(() {
        _currentPose = smoothedPose;
        _result = result;
      });
    } catch (e) {
      debugPrint('_processCameraImage error: $e');
    } finally {
      _isDetecting = false;
    }
  }

  /// Hysteresis + debounce rep state machine powered by PoseAnalyzer's
  /// exercise-specific `isAtPeak` and `isAtStart` signals.
  void _evaluateRepStateMachine(PostureResult result) {
    if (result.repPhaseLabel == 'STEP IN FRAME') return;

    if (result.isAtPeak) {
      _peakFrameStreak++;
      // Require 2 consecutive frames in target peak zone to prevent noise spikes
      if (_peakFrameStreak >= 2 && !_isPeakReached) {
        _isPeakReached = true;
        HapticFeedback.selectionClick();
      }
    } else {
      _peakFrameStreak = 0;
    }

    // Complete rep when user returns to starting/lockout zone after reaching peak
    if (_isPeakReached && result.isAtStart) {
      final now = DateTime.now();
      // Minimum 650ms debounce between reps to prevent double counting
      if (now.difference(_lastRepTime).inMilliseconds >= 650) {
        _lastRepTime = now;
        _onRepCompleted(result);
      }
    }
  }

  Future<void> _triggerVibration() async {
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(duration: 300, amplitude: 255);
      } else {
        await HapticFeedback.heavyImpact();
      }
    } catch (_) {
      HapticFeedback.heavyImpact();
    }
  }

  void _onRepCompleted(PostureResult result) {
    _isPeakReached = false;
    _peakFrameStreak = 0;
    _repCount++;
    _totalRepsCompleted++;
    _recalculateLiveBurn();

    final double score;
    if (_repScoreBuffer.isNotEmpty) {
      score =
          _repScoreBuffer.reduce((a, b) => a + b) / _repScoreBuffer.length;
      _repScoreBuffer.clear();
    } else {
      score = result.formScore ?? 90.0;
    }

    final grade = score >= 90
        ? 'A+'
        : score >= 82
            ? 'A'
            : score >= 72
                ? 'B'
                : score >= 60
                    ? 'C'
                    : 'D';

    _lastRepScore = score;
    _lastRepGrade = grade;

    _repHistory.add(
      RepSnapshot(
        repNumber: _totalRepsCompleted,
        formScore: score,
        grade: grade,
        joints: List<JointFeedback>.from(result.jointBreakdown),
        severity: result.severity,
        feedback: result.feedback,
      ),
    );

    HapticFeedback.mediumImpact();
    PostureAudioService.speakRep(_repCount);

    if (_repCount >= _targetReps) {
      _onSetCompleted();
    }
  }

  void _onSetCompleted() {
    _completedSetsCount++;
    HapticFeedback.heavyImpact();

    if (_setCount < _targetSets) {
      final finishedSet = _setCount;
      _setCount++;
      _repCount = 0;
      _isPeakReached = false;
      _peakFrameStreak = 0;
      _isResting = true;
      _restSecondsRemaining = _restDurationSeconds;
      PostureAudioService.speak(
        'Set $finishedSet complete! Great job. Rest for $_restDurationSeconds seconds.',
      );
    } else {
      // Final target set completed!
      _repCount = widget.exercise.hasReps ? _targetReps : _targetHoldSeconds;
      PostureAudioService.speak(
        'All $_targetSets sets complete! Outstanding workout!',
      );
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _showSummary();
      });
    }
  }

  void _manualAddRep() {
    if (_isResting) return;
    HapticFeedback.lightImpact();
    if (widget.exercise.hasReps) {
      _onRepCompleted(_result);
    } else {
      setState(() {
        _repCount = (_repCount + 5).clamp(0, _targetHoldSeconds);
        _totalRepsCompleted += 5;
        if (_repCount >= _targetHoldSeconds) {
          _onSetCompleted();
        }
      });
    }
  }

  void _showTargetCustomizerSheet() {
    int tempSets = _targetSets;
    int tempReps = widget.exercise.hasReps ? _targetReps : _targetHoldSeconds;
    int tempRest = _restDurationSeconds;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            decoration: const BoxDecoration(
              color: Color(0xFF141629),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      widget.exercise.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${widget.exercise.name} Targets',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Target Sets
                _TargetStepperRow(
                  label: 'Target Sets',
                  subtitle: 'Total sets for this session',
                  valueText: '$tempSets sets',
                  onDecrement: tempSets > 1
                      ? () => setSheetState(() => tempSets--)
                      : null,
                  onIncrement: tempSets < 10
                      ? () => setSheetState(() => tempSets++)
                      : null,
                ),
                const SizedBox(height: 12),

                // Target Reps or Hold Seconds
                _TargetStepperRow(
                  label: widget.exercise.hasReps
                      ? 'Target Reps per Set'
                      : 'Target Hold per Set',
                  subtitle: widget.exercise.hasReps
                      ? 'Auto-advances set on completion'
                      : 'Active plank hold duration',
                  valueText: widget.exercise.hasReps
                      ? '$tempReps reps'
                      : '${tempReps}s',
                  onDecrement: tempReps > (widget.exercise.hasReps ? 3 : 10)
                      ? () => setSheetState(
                            () => tempReps -=
                                widget.exercise.hasReps ? 1 : 5,
                          )
                      : null,
                  onIncrement: tempReps < (widget.exercise.hasReps ? 50 : 180)
                      ? () => setSheetState(
                            () => tempReps +=
                                widget.exercise.hasReps ? 1 : 5,
                          )
                      : null,
                ),
                const SizedBox(height: 12),

                // Rest Timer
                _TargetStepperRow(
                  label: 'Rest Between Sets',
                  subtitle: 'Recovery countdown timer',
                  valueText: '${tempRest}s',
                  onDecrement: tempRest > 10
                      ? () => setSheetState(() => tempRest -= 5)
                      : null,
                  onIncrement: tempRest < 180
                      ? () => setSheetState(() => tempRest += 5)
                      : null,
                ),

                const SizedBox(height: 22),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _targetSets = tempSets;
                        if (widget.exercise.hasReps) {
                          _targetReps = tempReps;
                        } else {
                          _targetHoldSeconds = tempReps;
                        }
                        _restDurationSeconds = tempRest;
                      });
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Save Workout Targets',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  InputImage? _buildInputImage(CameraImage image) {
    try {
      final camera = _cameraCtrl?.description;
      final sensorOrientation = camera?.sensorOrientation ?? 90;
      final rotation = InputImageRotationValue.fromRawValue(sensorOrientation) ??
          _imageRotation;

      final format = InputImageFormatValue.fromRawValue(image.format.raw) ??
          (Platform.isIOS ? InputImageFormat.bgra8888 : InputImageFormat.nv21);

      if (Platform.isIOS) {
        if (image.planes.isEmpty) return null;
        final plane = image.planes.first;
        return InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: format,
            bytesPerRow: plane.bytesPerRow,
          ),
        );
      } else {
        final WriteBuffer allBytes = WriteBuffer();
        for (final Plane plane in image.planes) {
          allBytes.putUint8List(plane.bytes);
        }
        final bytes = allBytes.done().buffer.asUint8List();
        final bytesPerRow = image.planes.isNotEmpty
            ? image.planes[0].bytesPerRow
            : image.width;

        return InputImage.fromBytes(
          bytes: bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: format,
            bytesPerRow: bytesPerRow,
          ),
        );
      }
    } catch (e) {
      debugPrint('_buildInputImage error: $e');
      return null;
    }
  }

  String get _cameraRequirementBadge {
    switch (widget.exercise.type) {
      case ExerciseType.squat:
      case ExerciseType.deadlift:
      case ExerciseType.lunge:
        return 'SIDE OR 45° VIEW';
      case ExerciseType.pushUp:
      case ExerciseType.plank:
      case ExerciseType.sitUp:
        return 'FLOOR SIDE VIEW';
      case ExerciseType.bicepCurl:
        return 'FRONT OR SIDE VIEW';
      case ExerciseType.shoulderPress:
      case ExerciseType.lateralRaise:
        return 'FRONT VIEW';
      case ExerciseType.pullUp:
        return 'FULL UPPER BODY';
    }
  }

  String get _cameraRequirementReason {
    switch (widget.exercise.type) {
      case ExerciseType.squat:
      case ExerciseType.deadlift:
        return 'Place phone at waist height (~6 ft away) so hips, knees & ankles are in frame.';
      case ExerciseType.pushUp:
      case ExerciseType.plank:
        return 'Place phone near floor level to your side to track spine & elbow angles.';
      case ExerciseType.bicepCurl:
        return 'Stand facing or angled to camera with shoulders, elbows & wrists visible.';
      case ExerciseType.shoulderPress:
      case ExerciseType.lateralRaise:
        return 'Face camera with upper body and overhead arm path clearly visible.';
      case ExerciseType.lunge:
      case ExerciseType.sitUp:
        return 'Side profile lets AI measure your 90° knee and hip flexion accurately.';
      case ExerciseType.pullUp:
        return 'Keep full arms and bar in frame from dead-hang to chin-over-bar.';
    }
  }

  @override
  void dispose() {
    _timerRunning = false;
    _cameraCtrl?.stopImageStream();
    _cameraCtrl?.dispose();
    _detector.close();
    PostureAudioService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraCtrl == null || !_cameraCtrl!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF6366F1)),
              SizedBox(height: 16),
              Text(
                'Starting AI Vision Posture Engine...',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final previewSize = _cameraCtrl!.value.previewSize;
    final double previewW;
    final double previewH;
    if (previewSize != null) {
      previewW = previewSize.width < previewSize.height
          ? previewSize.width
          : previewSize.height;
      previewH = previewSize.width < previewSize.height
          ? previewSize.height
          : previewSize.width;
    } else {
      previewW = 720.0;
      previewH = 1280.0;
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. Camera Feed + Real-Time Skeleton Overlay ─────────────
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: previewW,
              height: previewH,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CameraPreview(_cameraCtrl!),
                  if (_currentPose != null)
                    CustomPaint(
                      painter: SkeletonPainter(
                        pose: _currentPose!,
                        absoluteImageSize: _imageSize,
                        rotation: _imageRotation,
                        cameraDirection:
                            _cameraCtrl!.description.lensDirection,
                        postureResult: _result,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ── 2. Top Navigation Bar ───────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(
                  children: [
                    // Back button
                    GestureDetector(
                      onTap: () async {
                        await _saveWorkoutSession();
                        if (mounted) Navigator.pop(context);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.60),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Exercise Title Chip (tap to customize sets/reps)
                    Expanded(
                      child: GestureDetector(
                        onTap: _showTargetCustomizerSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.60),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                widget.exercise.emoji,
                                style: const TextStyle(fontSize: 17),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.exercise.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      widget.exercise.hasReps
                                          ? '$_targetSets sets × $_targetReps reps'
                                          : '$_targetSets sets × ${_targetHoldSeconds}s hold',
                                      style: const TextStyle(
                                        color: Color(0xFFA5B4FC),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.tune_rounded,
                                color: Colors.white70,
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Session Timer Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.60),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 14,
                            color: Color(0xFFFDE047),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _timerDisplay,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── 3. Floating Rep / Hold & Set Counter (Top Right) ────────
          Positioned(
            top: 108,
            right: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: _showTargetCustomizerSheet,
                  child: RepCounterWidget(
                    repCount: _repCount,
                    targetReps: widget.exercise.hasReps
                        ? _targetReps
                        : _targetHoldSeconds,
                    setCount: _setCount,
                    targetSets: _targetSets,
                    isHoldExercise: !widget.exercise.hasReps,
                    lastRepScore: _lastRepScore,
                    lastRepGrade: _lastRepGrade,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: Color(0xFFEF4444),
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_liveBurnedKcal.toStringAsFixed(1)} kcal',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── 4. Camera Positioning Guide Banner (Top Left) ───────────
          if (_showGuideBanner)
            Positioned(
              top: 108,
              left: 14,
              right: 118,
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1)
                                  .withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _cameraRequirementBadge,
                              style: const TextStyle(
                                color: Color(0xFFA5B4FC),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _showGuideBanner = false),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _cameraRequirementReason,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── 5. Between-Set Rest Timer Overlay ───────────────────────
          if (_isResting)
            Positioned(
              left: 20,
              right: 20,
              bottom: 120,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34C759).withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'SET ${_setCount - 1} COMPLETE • REST & RECOVER',
                        style: const TextStyle(
                          color: Color(0xFF34C759),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${_restSecondsRemaining}s',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Up Next: Set $_setCount of $_targetSets',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _restSecondsRemaining =
                                  (_restSecondsRemaining + 15).clamp(5, 300);
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            '+15s Rest',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            setState(() {
                              _isResting = false;
                              _restSecondsRemaining = 0;
                            });
                            PostureAudioService.speak('Start Set $_setCount!');
                          },
                          icon: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          label: Text(
                            'Start Set $_setCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            // ── 6. Live Feedback & ROM Progress Banner (Bottom) ───────
            Positioned(
              bottom: 112,
              left: 14,
              right: 14,
              child: FeedbackBanner(result: _result),
            ),

          // ── 7. Bottom Action Controls ───────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.90),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Reset Button
                  _BottomActionBtn(
                    icon: Icons.refresh_rounded,
                    label: 'Reset',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _repCount = 0;
                        _setCount = 1;
                        _completedSetsCount = 0;
                        _totalRepsCompleted = 0;
                        _seconds = 0;
                        _isPeakReached = false;
                        _peakFrameStreak = 0;
                        _isResting = false;
                        _repHistory.clear();
                        _lastRepScore = null;
                        _lastRepGrade = null;
                      });
                    },
                  ),

                  // Manual +1 Rep / +5s Hold Assist Button
                  _BottomActionBtn(
                    icon: Icons.plus_one_rounded,
                    label: widget.exercise.hasReps ? '+1 Rep' : '+5s Hold',
                    color: const Color(0xFF34C759),
                    onTap: _manualAddRep,
                  ),

                  // AI Rep Breakdown Button
                  _BottomActionBtn(
                    icon: Icons.auto_awesome_rounded,
                    label: 'AI Form',
                    color: _repHistory.isNotEmpty
                        ? const Color(0xFF6366F1)
                        : Colors.white54,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      if (_repHistory.isNotEmpty) {
                        setState(() => _showAiPanel = true);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Complete at least 1 rep to view AI joint analysis!',
                            ),
                            duration: Duration(seconds: 2),
                            backgroundColor: Color(0xFF1E1B4B),
                          ),
                        );
                      }
                    },
                  ),

                  // Flip Camera Button
                  _BottomActionBtn(
                    icon: Icons.flip_camera_ios_rounded,
                    label: _isFrontCamera ? 'Front' : 'Back',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _flipCamera();
                    },
                  ),

                  // Finish Workout Button
                  _BottomActionBtn(
                    icon: Icons.check_rounded,
                    label: 'Finish',
                    color: const Color(0xFFEF4444),
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _showSummary();
                    },
                  ),
                ],
              ),
            ),
          ),

          // ── 8. AI Rep Breakdown Panel Overlay ───────────────────────
          if (_showAiPanel)
            AiRepBreakdownPanel(
              repHistory: _repHistory,
              onDismiss: () => setState(() => _showAiPanel = false),
            ),
        ],
      ),
    );
  }

  Future<void> _flipCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.length < 2) return;

      final current = _cameraCtrl?.description;
      final next = cameras.firstWhere(
        (c) => c.lensDirection != current?.lensDirection,
        orElse: () => cameras.first,
      );

      await _cameraCtrl?.stopImageStream();
      await _cameraCtrl?.dispose();

      _isFrontCamera = next.lensDirection == CameraLensDirection.front;
      _cameraCtrl = CameraController(
        next,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );

      await _cameraCtrl!.initialize();
      if (!mounted) return;

      _imageRotation = InputImageRotationValue.fromRawValue(
            next.sensorOrientation,
          ) ??
          InputImageRotation.rotation90deg;

      final previewSize = _cameraCtrl!.value.previewSize;
      if (previewSize != null) {
        _imageSize = Size(previewSize.width, previewSize.height);
      }

      _smoother.reset();
      await _cameraCtrl!.startImageStream(_processCameraImage);
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[LivePostureScreen] _flipCamera error: $e');
    }
  }

  Future<double> _saveWorkoutSession() async {
    if (_sessionSaved) return _liveBurnedKcal;
    if (_totalRepsCompleted == 0 && _seconds < 6) return 0.0;

    _sessionSaved = true;

    double userWeight = 70.0;
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        final profile = await Supabase.instance.client
            .from('user_profiles')
            .select('weight_kg')
            .eq('user_id', userId)
            .single();
        userWeight = (profile['weight_kg'] as num? ?? 70).toDouble();
        _userWeight = userWeight;
      }
    } catch (_) {}

    final setsToSave =
        _effectiveCompletedSets > 0 ? _effectiveCompletedSets : 1;

    final caloriesBurned = CaloriesCalculator.calculate(
      exerciseName: widget.exercise.name,
      sets: setsToSave,
      reps: _totalRepsCompleted,
      durationSeconds: _seconds,
      userWeightKg: userWeight,
    );

    _liveBurnedKcal = caloriesBurned;

    await CaloriesCalculator.saveSession(
      exerciseName: widget.exercise.name,
      sets: setsToSave,
      reps: _totalRepsCompleted,
      durationSeconds: _seconds,
      userWeightKg: userWeight,
    );

    unawaited(
      LocalNotificationService.instance.triggerWorkoutCompletedNotification(
        exerciseName: widget.exercise.name,
        reps: _totalRepsCompleted,
        sets: setsToSave,
        caloriesBurned: caloriesBurned,
      ),
    );

    return caloriesBurned;
  }

  void _showSummary() async {
    _timerRunning = false;
    _isResting = false;
    try {
      _cameraCtrl?.stopImageStream();
    } catch (_) {}
    PostureAudioService.stop();

    final caloriesBurned = await _saveWorkoutSession();

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE8E6F5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              '${widget.exercise.emoji} Session Complete!',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF14142B),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),

            Builder(
              builder: (context) {
                final double avgFormScore = _repHistory.isNotEmpty
                    ? (_repHistory
                            .map((r) => r.formScore)
                            .reduce((a, b) => a + b) /
                        _repHistory.length)
                    : (_lastRepScore ?? 92.0);
                final String avgGrade = avgFormScore >= 90
                    ? 'A+'
                    : avgFormScore >= 80
                        ? 'A'
                        : avgFormScore >= 70
                            ? 'B'
                            : 'C';

                return Wrap(
                  spacing: 18,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceEvenly,
                  children: [
                    _SummaryStat('⏱', _timerDisplay, 'Duration'),
                    _SummaryStat(
                      '🔁',
                      widget.exercise.hasReps
                          ? '$_totalRepsCompleted'
                          : '${_totalRepsCompleted}s',
                      widget.exercise.hasReps ? 'Total Reps' : 'Total Hold',
                    ),
                    _SummaryStat('💪', '$_effectiveCompletedSets', 'Sets Done'),
                    _SummaryStat(
                      '🎯',
                      '${avgFormScore.round()}% ($avgGrade)',
                      'Avg Form',
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF5B4EE8), Color(0xFF7B6FF0)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'CALORIES BURNED',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: caloriesBurned.toStringAsFixed(1),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                        const TextSpan(
                          text: ' kcal',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'MET ${kExerciseMET[widget.exercise.name]?.toStringAsFixed(1) ?? '4.0'} '
                    '× ${_userWeight.round()}kg × $_timerDisplay',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            if (_repHistory.isNotEmpty) ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() => _showAiPanel = true);
                  },
                  icon: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF5B4EE8),
                    size: 18,
                  ),
                  label: const Text(
                    'Review AI Rep Breakdown',
                    style: TextStyle(
                      color: Color(0xFF5B4EE8),
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: Color(0xFF5B4EE8),
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B4EE8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _TargetStepperRow extends StatelessWidget {
  final String label;
  final String subtitle;
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _TargetStepperRow({
    required this.label,
    required this.subtitle,
    required this.valueText,
    this.onDecrement,
    this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDecrement,
            icon: Icon(
              Icons.remove_circle_outline_rounded,
              color: onDecrement != null ? Colors.white : Colors.white24,
            ),
          ),
          Text(
            valueText,
            style: const TextStyle(
              color: Color(0xFFA5B4FC),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          IconButton(
            onPressed: onIncrement,
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: onIncrement != null ? Colors.white : Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String emoji;
  final String value;
  final String label;

  const _SummaryStat(this.emoji, this.value, this.label);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF14142B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF8A8A9A),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _BottomActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _BottomActionBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              shape: BoxShape.circle,
              border: Border.all(
                color: color.withValues(alpha: 0.45),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.90),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
