import 'package:flutter/material.dart';
import '../../../coach/coach_screen.dart';

/// Adapter wrapper so existing routes and tabs pointing to [AiCoachScreen]
/// seamlessly render the new, high-performance [CoachScreen].
class AiCoachScreen extends StatelessWidget {
  const AiCoachScreen({
    super.key,
    this.bottomPadding = 0.0,
  });

  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return CoachScreen(
      showBackButton: false,
      bottomPadding: bottomPadding,
    );
  }
}
