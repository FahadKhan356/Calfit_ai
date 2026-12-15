import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';

/// Athletic onboarding step scaffold: uppercase condensed title + content + pinned action bar.
class OnboardingStepScaffold extends StatelessWidget {
  const OnboardingStepScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.showBack,
    required this.buttonLabel,
    required this.onBack,
    required this.onPrimary,
    super.key,
    this.isSubmitting = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;
  final String buttonLabel;
  final bool isSubmitting;
  final VoidCallback onBack;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(CF.pagePad, 14, CF.pagePad, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: CFType.display(
                    36,
                    color: c.text,
                    weight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: CFType.body(14, color: c.textMuted),
                ),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.bg,
            border: Border(top: BorderSide(color: c.borderSubtle)),
          ),
          padding: const EdgeInsets.fromLTRB(CF.pagePad, 14, CF.pagePad, 20),
          child: Row(
            children: [
              if (showBack) ...[
                Expanded(
                  child: CFButton(
                    label: 'BACK',
                    variant: CFButtonVariant.outline,
                    onPressed: isSubmitting ? null : onBack,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: showBack ? 2 : 1,
                child: CFButton(
                  label: buttonLabel,
                  loading: isSubmitting,
                  onPressed: isSubmitting ? null : onPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
