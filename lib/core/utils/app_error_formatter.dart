import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fitfuel_ai/core/constants/app_colors.dart';

/// Centralized utility to catch, sanitize, and format exceptions across FitFuelAI.
///
/// Ensures raw technical exceptions (e.g., Supabase URLs, SocketException,
/// SQL schema traces, OS errno codes) are logged ONLY to `debugPrint` and
/// NEVER exposed to end-users on UI screens or SnackBars.
class AppErrorFormatter {
  const AppErrorFormatter._();

  /// User-friendly message displayed when no network connectivity is available.
  static const String noInternetMessage =
      'No internet connection. Please check your network and try again.';

  /// User-friendly message displayed for generic unexpected failures.
  static const String genericErrorMessage =
      'Something went wrong. Please try again in a moment.';

  /// Checks if an error represents a network or connectivity failure.
  static bool isNetworkError(dynamic error) {
    if (error == null) return false;
    if (error is SocketException || error is TimeoutException || error is HttpException) {
      return true;
    }

    final message = error.toString().toLowerCase();
    return message.contains('socketexception') ||
        message.contains('clientexception') ||
        message.contains('failed host lookup') ||
        message.contains('nodename nor servname provided') ||
        message.contains('network is unreachable') ||
        message.contains('connection refused') ||
        message.contains('connection closed') ||
        message.contains('connection reset') ||
        message.contains('connection timed out') ||
        message.contains('timed out') ||
        message.contains('handshakeexception') ||
        message.contains('certificateexception') ||
        message.contains('broken pipe') ||
        message.contains('software caused connection abort') ||
        message.contains('no internet') ||
        message.contains('offline');
  }

  /// Sanitizes any error and converts it into a concise, human-friendly string.
  ///
  /// Logs the full raw error and stack trace to `debugPrint` for developer debugging.
  static String format(dynamic error, {String? defaultMessage}) {
    if (error == null) {
      return defaultMessage ?? genericErrorMessage;
    }

    // Always log the raw error in debug console for developers
    debugPrint('⚠️ [FitFuelAI Error Log]: $error');

    // 1. Detect Network & Offline issues
    if (isNetworkError(error)) {
      return noInternetMessage;
    }

    final raw = error.toString();
    final lower = raw.toLowerCase();

    // 2. Detect Supabase / Postgrest technical leaks (URLs, tables, SQL errors)
    if (lower.contains('supabase.co') ||
        lower.contains('rest/v1') ||
        lower.contains('postgrestexception') ||
        lower.contains('violates foreign key') ||
        lower.contains('relation') ||
        lower.contains('column') ||
        lower.contains('syntax error') ||
        lower.contains('pgrst') ||
        lower.contains('select=') ||
        lower.contains('user_id=eq.')) {
      return 'Unable to sync data with server. Please try again.';
    }

    // 3. Detect Auth errors
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials') ||
        lower.contains('invalid_grant')) {
      return 'Invalid email or password. Please try again.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please verify your email address before signing in.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('user already exists')) {
      return 'An account with this email already exists. Try signing in.';
    }
    if (lower.contains('jwt expired') ||
        lower.contains('session expired') ||
        lower.contains('invalid claim')) {
      return 'Your session has expired. Please sign in again.';
    }
    if (lower.contains('password should be at least')) {
      return 'Password must be at least 6 characters long.';
    }

    // 4. Strip "Exception:" prefix if present
    String cleaned = raw;
    if (cleaned.startsWith('Exception: ')) {
      cleaned = cleaned.substring('Exception: '.length).trim();
    }

    // If cleaned string looks technical (contains braces, URLs, colons with traces)
    if (cleaned.contains('{') ||
        cleaned.contains('}') ||
        cleaned.contains('http://') ||
        cleaned.contains('https://') ||
        cleaned.contains('OS Error') ||
        cleaned.contains('errno =')) {
      return defaultMessage ?? genericErrorMessage;
    }

    if (cleaned.isEmpty) {
      return defaultMessage ?? genericErrorMessage;
    }

    return cleaned;
  }

  /// Displays a floating, styled SnackBar with an appropriate icon and optional retry action.
  static void showFloatingSnackBar(
    BuildContext context, {
    required dynamic error,
    String? customMessage,
    VoidCallback? onRetry,
    String retryLabel = 'Retry',
  }) {
    final isNetwork = isNetworkError(error);
    final message = customMessage ?? format(error);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1B2E) : const Color(0xFF14131E);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: bgColor,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isNetwork
                ? const Color(0xFF6366F1).withOpacity(0.3)
                : const Color(AppColors.error).withOpacity(0.3),
            width: 1,
          ),
        ),
        elevation: 6,
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: isNetwork
                    ? const Color(0xFF6366F1).withOpacity(0.18)
                    : const Color(AppColors.error).withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isNetwork ? Icons.wifi_off_rounded : Icons.info_outline_rounded,
                color: isNetwork ? const Color(0xFF818CF8) : const Color(AppColors.error),
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  HapticFeedback.lightImpact();
                  onRetry();
                },
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFA5B4FC),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  retryLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
        duration: Duration(seconds: onRetry != null ? 5 : 3),
      ),
    );
  }
}

