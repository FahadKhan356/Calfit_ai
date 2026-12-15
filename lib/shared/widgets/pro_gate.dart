import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/routes.dart';
import '../../core/di/service_locator.dart';
import '../../core/services/entitlement_service.dart';
import '../../core/theme/cf_tokens.dart';
import 'cf_widgets.dart';

/// Opens the paywall.
void openPaywall(BuildContext context) => context.push(AppRoutes.subscription);

/// Shows [child] to Pro users and a blurred, tappable "Unlock with Pro"
/// teaser to everyone else. Rebuilds automatically the moment the user
/// subscribes (or their plan expires), so there is nothing to refresh.
///
/// Used for premium-only content such as micronutrients — macros
/// (calories / protein / carbs / fat) stay outside any gate.
class ProGate extends StatelessWidget {
  const ProGate({
    required this.child,
    super.key,
    this.title = 'Unlock with Pro',
    this.subtitle = 'Upgrade to see this and every other Pro insight.',
    this.borderRadius = 18,
  });

  final Widget child;
  final String title;
  final String subtitle;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<EntitlementService>()) {
      return _locked(context);
    }
    final entitlements = sl<EntitlementService>();
    return ListenableBuilder(
      listenable: entitlements,
      builder: (context, _) =>
          entitlements.isPro ? child : _locked(context),
    );
  }

  Widget _locked(BuildContext context) {
    final c = context.cf;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          // The real content, blurred so numbers are not legible.
          ExcludeSemantics(
            child: IgnorePointer(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                child: Opacity(opacity: 0.45, child: child),
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              color: c.bg.withValues(alpha: c.isDark ? 0.62 : 0.72),
              child: InkWell(
                onTap: () => openPaywall(context),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(CF.rCard),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: c.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: c.border),
                                ),
                                child: Icon(
                                  Icons.lock_rounded,
                                  color: c.accentText,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const CFTag('PRO'),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            title.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: CFType.display(20, color: c.text),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: CFType.body(12.5, color: c.textMuted),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: CF.volt,
                              borderRadius: BorderRadius.circular(CF.rPill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 16,
                                  color: CF.onVolt,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'UPGRADE TO PRO',
                                  style: CFType.label(
                                    color: CF.onVolt,
                                    size: 12,
                                    weight: FontWeight.w800,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

