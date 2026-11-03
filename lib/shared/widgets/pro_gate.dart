import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/routes.dart';
import '../../core/di/service_locator.dart';
import '../../core/services/entitlement_service.dart';

const Color _kProPurple = Color(0xFF5B4EE8);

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E1D2A);
    final textSecondary =
        isDark ? const Color(0xFFB4B2C4) : const Color(0xFF6F6C7B);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          // The real content, blurred so numbers are not legible.
          ExcludeSemantics(
            child: IgnorePointer(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                child: Opacity(opacity: 0.6, child: child),
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              color: (isDark ? Colors.black : Colors.white)
                  .withValues(alpha: 0.45),
              child: InkWell(
                onTap: () => openPaywall(context),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: const BoxDecoration(
                            color: _kProPurple,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 9),
                          decoration: BoxDecoration(
                            color: _kProPurple,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.workspace_premium_rounded,
                                  size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text(
                                'Upgrade to Pro',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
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
        ],
      ),
    );
  }
}

