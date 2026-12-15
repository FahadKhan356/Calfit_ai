import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';

/// Clean flat athletic canvas background for the onboarding flow.
class OnboardingBackground extends StatelessWidget {
  const OnboardingBackground({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.cf.bg,
        child: const SizedBox.expand(),
      );
}
