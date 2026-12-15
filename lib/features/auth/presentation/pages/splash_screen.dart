import 'dart:async';
import 'dart:math' as math;

import 'package:fitfuel_ai/core/config/routes.dart';
import 'package:fitfuel_ai/core/services/home_data_cache.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:fitfuel_ai/shared/widgets/fitfuel_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _rotationController;
  late final AnimationController _pulseController;
  late final AnimationController _progressController;

  bool _navigated = false;
  Timer? _initializationTimer;

  @override
  void initState() {
    super.initState();

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..forward();

    _initInitializationProcess();
  }

  Future<void> _initInitializationProcess() async {
    _initializationTimer = Timer(
      const Duration(seconds: 3),
      _resolveInitialRoute,
    );
  }

  Future<void> _resolveInitialRoute() async {
    if (!mounted || _navigated) {
      return;
    }
    _navigated = true;
    unawaited(HapticFeedback.mediumImpact());

    // Check if this is the first time user is opening the app
    final prefs = await SharedPreferences.getInstance();
    final hasCompletedOnboarding = prefs.getBool('onboarding_completed') ?? false;

    // Check if user is already logged in
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser != null) {
      var shouldGoHome = hasCompletedOnboarding;
      if (!shouldGoHome) {
        // If not completed locally, check DB to see if they already have a profile
        try {
          final response = await Supabase.instance.client
              .from('user_profiles')
              .select('user_id')
              .eq('user_id', currentUser.id)
              .limit(1);
          if (response is List && response.isNotEmpty) {
            await prefs.setBool('onboarding_completed', true);
            shouldGoHome = true;
          }
        } on Exception catch (_) {}
      }

      if (shouldGoHome) {
        try {
          await HomeDataCache.loadPersistent(currentUser.id);
        } on Exception catch (_) {}
      }

      if (!mounted) {
        return;
      }
      // User is already logged in:
      // - Onboarding complete → straight to Home dashboard
      // - Onboarding pending (e.g. new signup) → OnboardingFlow first
      context.go(shouldGoHome ? AppRoutes.home : AppRoutes.onboarding);
    } else if (hasCompletedOnboarding) {
      if (!mounted) {
        return;
      }
      // Returning user who completed onboarding → go to login
      context.go(AppRoutes.login);
    } else {
      if (!mounted) {
        return;
      }
      // Brand new user: show onboarding first (can save locally), then prompt login
      context.go(AppRoutes.onboarding);
    }
  }

  @override
  void dispose() {
    _initializationTimer?.cancel();
    _rotationController.dispose();
    _pulseController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Subtle athletic precision rings in background
            AnimatedBuilder(
              animation: Listenable.merge([_rotationController, _pulseController]),
              builder: (context, _) {
                final pulse = 0.55 + (_pulseController.value * 0.45);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: -_rotationController.value * 2 * math.pi * 0.6,
                      child: CustomPaint(
                        size: const Size(310, 310),
                        painter: DottedCirclePainter(
                          color: c.border.withValues(alpha: pulse * 0.7),
                          dashCount: 44,
                          strokeWidth: 1.2,
                        ),
                      ),
                    ),
                    Transform.rotate(
                      angle: _rotationController.value * 2 * math.pi,
                      child: CustomPaint(
                        size: const Size(240, 240),
                        painter: DottedCirclePainter(
                          color: CF.volt.withValues(alpha: pulse * 0.22),
                          dashCount: 24,
                          strokeWidth: 1.5,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),

            // Center athletic pulse loader with CFLogo
            Center(
              child: AnimatedBuilder(
                animation: _progressController,
                builder: (context, _) => FitFuelLoadingProgress(
                  size: 148,
                  progress: _progressController.value,
                  title: 'CALFIT AI',
                  logoWidget: const CFLogo(size: 64, showWordmark: false),
                  showPercentage: true,
                  showLinearBar: true,
                  statusMessages: const [
                    'INITIALIZING VISION ENGINE...',
                    'SYNCING ATHLETE PROFILE...',
                    'CALIBRATING MACRO TARGETS...',
                    'READY TO TRAIN...',
                  ],
                ),
              ),
            ),

            // Bottom version eyebrow
            Positioned(
              bottom: 24,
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
                  const SizedBox(width: 8),
                  CFLabel(
                    'CALFIT AI  •  VER 2.4.0',
                    color: c.textFaint,
                    size: 10,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DottedCirclePainter extends CustomPainter {
  DottedCirclePainter({
    required this.color,
    required this.dashCount,
    required this.strokeWidth,
  });

  final Color color;
  final int dashCount;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sweepAngle = (2 * math.pi) / dashCount;

    for (var i = 0; i < dashCount; i++) {
      if (i.isEven) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          i * sweepAngle,
          sweepAngle * 0.55,
          false,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant DottedCirclePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dashCount != dashCount ||
      oldDelegate.strokeWidth != strokeWidth;
}
