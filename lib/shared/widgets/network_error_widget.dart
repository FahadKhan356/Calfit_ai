import 'package:fitfuel_ai/core/constants/app_colors.dart';
import 'package:fitfuel_ai/core/utils/app_error_formatter.dart';
import 'package:fitfuel_ai/shared/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A reusable, polished error widget designed for network disconnections and failures.
///
/// Ensures an abstract, user-friendly UI instead of technical stack traces.
class NetworkErrorWidget extends StatelessWidget {
  const NetworkErrorWidget({
    super.key,
    this.error,
    this.onRetry,
    this.title,
    this.message,
    this.retryLabel = 'Try Again',
    this.compact = false,
  });

  final dynamic error;
  final VoidCallback? onRetry;
  final String? title;
  final String? message;
  final String retryLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNetwork = error == null || AppErrorFormatter.isNetworkError(error);

    final resolvedTitle = title ??
        (isNetwork ? 'No Internet Connection' : 'Unable to Load Data');
    final resolvedMessage = message ??
        (isNetwork
            ? 'Please check your Wi-Fi or mobile network and try again.'
            : AppErrorFormatter.format(error));

    final textPrimary = isDark ? AppDarkColors.textPrimary : const Color(0xFF1E1B2E);
    final textSecondary = isDark ? AppDarkColors.textSecondary : const Color(0xFF6B7280);
    const purple = Color(AppColors.authPurple);

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppDarkColors.surface : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppDarkColors.border : const Color(0xFFE5E7EB),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: purple.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isNetwork ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
                  color: purple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      resolvedTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      resolvedMessage,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onRetry!();
                  },
                  child: Text(
                    retryLabel,
                    style: const TextStyle(
                      color: purple,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Full screen / large layout
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: purple.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(
                  color: purple.withValues(alpha: 0.15),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Icon(
                  isNetwork ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
                  size: 40,
                  color: purple,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              resolvedTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              resolvedMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: textSecondary,
                height: 1.45,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onRetry!();
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    retryLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: purple,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
