import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/cf_tokens.dart';
import 'cf_widgets.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// CALFIT AI — Athletic Kinetic Loading & Progress Suite (VOLT Design System)
/// ─────────────────────────────────────────────────────────────────────────

class FitFuelLoadingProgress extends StatefulWidget {
  const FitFuelLoadingProgress({
    super.key,
    this.progress,
    this.size = 140.0,
    this.title = 'CALFIT AI',
    this.subtitle,
    this.statusMessages,
    this.showPercentage = true,
    this.showLinearBar = true,
    this.isDark = false,
    this.logoAsset,
    this.logoWidget,
  });

  /// Explicit progress from 0.0 to 1.0. If null, runs smooth indeterminate motion.
  final double? progress;

  /// Overall outer diameter of the circular progress ring.
  final double size;

  /// Primary branded heading.
  final String title;

  /// Static subtitle (used if [statusMessages] is null).
  final String? subtitle;

  /// Optional list of dynamic rotating status messages.
  final List<String>? statusMessages;

  /// Whether to display the live percentage badge under the title.
  final bool showPercentage;

  /// Whether to render the linear progress bar below.
  final bool showLinearBar;

  /// Forces dark palette when rendered over a dark backdrop.
  final bool isDark;

  /// Legacy optional logo asset parameter (kept for API compatibility).
  final String? logoAsset;

  /// Optional custom logo widget.
  final Widget? logoWidget;

  @override
  State<FitFuelLoadingProgress> createState() => _FitFuelLoadingProgressState();
}

class _FitFuelLoadingProgressState extends State<FitFuelLoadingProgress>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  late final AnimationController _barController;
  late final AnimationController _messageFadeController;

  int _currentMessageIndex = 0;

  List<String> get _messages =>
      widget.statusMessages ??
      const [
        'CALIBRATING NUTRITION ENGINE...',
        'LOADING PERFORMANCE TARGETS...',
        'SYNCING DAILY METRICS...',
        'READY TO FUEL YOUR SESSION...',
      ];

  @override
  void initState() {
    super.initState();

    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _messageFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    );

    if (widget.statusMessages != null || widget.subtitle == null) {
      _startMessageCycle();
    }
  }

  void _startMessageCycle() {
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) {
        return;
      }
      _messageFadeController.reverse().then((_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _currentMessageIndex = (_currentMessageIndex + 1) % _messages.length;
        });
        _messageFadeController.forward().then((_) => _startMessageCycle());
      });
    });
  }

  @override
  void dispose() {
    _spinController.dispose();
    _pulseController.dispose();
    _barController.dispose();
    _messageFadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.isDark ? CF.dark : context.cf;
    final effectiveProgress = widget.progress?.clamp(0.0, 1.0);
    final percentageInt =
        effectiveProgress != null ? (effectiveProgress * 100).toInt() : null;
    final displayTitle =
        widget.title.toUpperCase() == 'NIBBLO' ? 'CALFIT AI' : widget.title;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // ── Athletic Volt Ring & Logo Core ──
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _spinController,
                builder: (context, _) => CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: _VoltRingPainter(
                    progress: effectiveProgress,
                    spinValue: _spinController.value,
                    trackColor: c.track,
                    tickColor: c.border,
                    accentColor: CF.volt,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 0.96 + (_pulseController.value * 0.06);
                  return Transform.scale(scale: scale, child: child);
                },
                child: widget.logoWidget ??
                    CFLogo(
                      size: widget.size * 0.44,
                      showWordmark: false,
                    ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // ── Brand Title ──
        Text(
          displayTitle.toUpperCase(),
          textAlign: TextAlign.center,
          style: CFType.display(26, color: c.text, weight: FontWeight.w900),
        ),

        const SizedBox(height: 8),

        // ── Live Percentage Pill ──
        if (widget.showPercentage) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(CF.rPill),
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: CF.volt,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  percentageInt != null ? '$percentageInt%' : 'LOADING',
                  style: CFType.label(
                    color: c.accentText,
                    size: 11,
                    weight: FontWeight.w800,
                  ).copyWith(
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Volt Linear Progress Bar ──
        if (widget.showLinearBar) ...[
          SizedBox(
            width: widget.size * 1.45,
            child: AnimatedBuilder(
              animation: _barController,
              builder: (context, _) => _VoltLinearBar(
                progress: effectiveProgress,
                animValue: _barController.value,
                trackColor: c.track,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Status Subtitle ──
        FadeTransition(
          opacity: _messageFadeController,
          child: Text(
            (widget.subtitle ?? _messages[_currentMessageIndex]).toUpperCase(),
            textAlign: TextAlign.center,
            style: CFType.label(
              color: c.textMuted,
              size: 10,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _VoltRingPainter extends CustomPainter {
  const _VoltRingPainter({
    required this.progress,
    required this.spinValue,
    required this.trackColor,
    required this.tickColor,
    required this.accentColor,
  });

  final double? progress;
  final double spinValue;
  final Color trackColor;
  final Color tickColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 12) / 2;

    // 1. Crisp outer track ring
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    // 2. Subtle athletic inner tick ring
    final innerRadius = radius - 11.0;
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = tickColor;
    const tickCount = 24;
    for (var i = 0; i < tickCount; i++) {
      final angle = (i * 2 * math.pi) / tickCount;
      final p1 = Offset(
        center.dx + (innerRadius - 3) * math.cos(angle),
        center.dy + (innerRadius - 3) * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. Active volt progress arc
    final sweepAngle =
        progress != null ? progress! * 2 * math.pi : math.pi * 0.85;
    final startAngle = progress != null
        ? -math.pi / 2
        : (spinValue * 2 * math.pi) - math.pi / 2;

    if (sweepAngle > 0.001) {
      final arcRect = Rect.fromCircle(center: center, radius: radius);
      final arcPaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5.0;
      canvas.drawArc(arcRect, startAngle, sweepAngle, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoltRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.spinValue != spinValue ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.tickColor != tickColor;
}

class _VoltLinearBar extends StatelessWidget {
  const _VoltLinearBar({
    required this.progress,
    required this.animValue,
    required this.trackColor,
  });

  final double? progress;
  final double animValue;
  final Color trackColor;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(CF.rPill),
        child: Container(
          height: 6,
          color: trackColor,
          child: progress != null
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress!.clamp(0.04, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: CF.volt,
                        borderRadius: BorderRadius.circular(CF.rPill),
                      ),
                    ),
                  ),
                )
              : FractionallySizedBox(
                  widthFactor: 0.38,
                  alignment: Alignment((animValue * 2.8) - 1.4, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: CF.volt,
                      borderRadius: BorderRadius.circular(CF.rPill),
                    ),
                  ),
                ),
        ),
      );
}

/// ─────────────────────────────────────────────────────────────────────────
/// COMPACT LOADER
/// Drop-in athletic spinner for cards, buttons, or dialogs.
/// ─────────────────────────────────────────────────────────────────────────
class FitFuelCompactLoader extends StatefulWidget {
  const FitFuelCompactLoader({
    super.key,
    this.size = 32.0,
    this.color = CF.volt,
  });

  final double size;
  final Color color;

  @override
  State<FitFuelCompactLoader> createState() => _FitFuelCompactLoaderState();
}

class _FitFuelCompactLoaderState extends State<FitFuelCompactLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RotationTransition(
            turns: _controller,
            child: CustomPaint(
              size: Size(widget.size, widget.size),
              painter: _CompactRingPainter(
                color: widget.color,
                trackColor: c.track,
              ),
            ),
          ),
          Icon(
            Icons.bolt_rounded,
            color: widget.color == CF.volt ? c.accentText : widget.color,
            size: widget.size * 0.48,
          ),
        ],
      ),
    );
  }
}

class _CompactRingPainter extends CustomPainter {
  const _CompactRingPainter({
    required this.color,
    required this.trackColor,
  });

  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = trackColor;
    canvas.drawOval(rect, track);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 1.15, false, arc);
  }

  @override
  bool shouldRepaint(covariant _CompactRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.trackColor != trackColor;
}

/// ─────────────────────────────────────────────────────────────────────────
/// FULLSCREEN LOADING OVERLAY DIALOG
/// ─────────────────────────────────────────────────────────────────────────
class FitFuelLoadingOverlay {
  static void show(
    BuildContext context, {
    String title = 'CALFIT AI',
    String? message,
    List<String>? statusMessages,
    double? progress,
    String? logoAsset,
    Widget? logoWidget,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: CF.ink.withValues(alpha: 0.72),
      builder: (dialogContext) {
        final c = dialogContext.cf;
        return PopScope(
          canPop: false,
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              decoration: c.card(radius: CF.rCard),
              child: Material(
                color: Colors.transparent,
                child: FitFuelLoadingProgress(
                  size: 124,
                  title: title,
                  subtitle: message,
                  statusMessages: statusMessages,
                  progress: progress,
                  logoAsset: logoAsset,
                  logoWidget: logoWidget,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static void hide(BuildContext context) {
    Navigator.of(context, rootNavigator: true).pop();
  }
}
