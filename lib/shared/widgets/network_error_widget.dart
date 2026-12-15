import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/utils/app_error_formatter.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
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
    final c = context.cf;
    final isNetwork = error == null || AppErrorFormatter.isNetworkError(error);
    final icon = isNetwork ? Icons.wifi_off_rounded : Icons.cloud_off_rounded;

    final resolvedTitle =
        title ?? (isNetwork ? 'No Internet Connection' : 'Unable to Load Data');
    final resolvedMessage = message ??
        (isNetwork
            ? 'Please check your Wi-Fi or mobile network and try again.'
            : AppErrorFormatter.format(error));

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: CF.pagePad, vertical: 10),
        child: CFCard(
          padding: const EdgeInsets.all(14),
          radius: CF.rTile,
          child: Row(
            children: [
              CFIconBadge(
                icon: icon,
                color: CF.error,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      resolvedTitle,
                      style: CFType.title(14, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      resolvedMessage,
                      style: CFType.body(12, color: c.textMuted, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: 10),
                CFButton(
                  label: retryLabel,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onRetry!();
                  },
                  expanded: false,
                  height: 38,
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Full screen / large layout — athletic CFEmptyState-style error card
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: CF.pagePad, vertical: 24),
        child: CFCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.border),
                ),
                child: Icon(icon, size: 34, color: CF.error),
              ),
              const SizedBox(height: 18),
              CFLabel(
                isNetwork ? 'OFFLINE' : 'SYNC ERROR',
                color: CF.error,
              ),
              const SizedBox(height: 6),
              Text(
                resolvedTitle.toUpperCase(),
                textAlign: TextAlign.center,
                style: CFType.display(24, color: c.text),
              ),
              const SizedBox(height: 8),
              Text(
                resolvedMessage,
                textAlign: TextAlign.center,
                style: CFType.body(13.5, color: c.textMuted, height: 1.45),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 22),
                CFButton(
                  label: retryLabel,
                  icon: Icons.refresh_rounded,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onRetry!();
                  },
                  expanded: false,
                  height: 50,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
