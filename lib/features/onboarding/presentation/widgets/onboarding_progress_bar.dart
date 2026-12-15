import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';

/// Segmented volt progress bar shown at the top of the onboarding flow.
class OnboardingProgressBar extends StatelessWidget {
  const OnboardingProgressBar({
    required this.stepIndex,
    required this.totalSteps,
    super.key,
  });

  final int stepIndex;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Row(
      children: List.generate(totalSteps, (index) {
        final isActive = index <= stepIndex;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : 6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              height: 5,
              decoration: BoxDecoration(
                color: isActive ? CF.volt : c.track,
                borderRadius: BorderRadius.circular(CF.rPill),
              ),
            ),
          ),
        );
      }),
    );
  }
}
