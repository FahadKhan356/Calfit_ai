import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fitfuel_ai/core/utils/app_error_formatter.dart';

void main() {
  group('AppErrorFormatter.isNetworkError', () {
    test('returns true for SocketException', () {
      expect(
        AppErrorFormatter.isNetworkError(
          const SocketException('Failed host lookup: aijdrpisjamcspptrpiu.supabase.co'),
        ),
        isTrue,
      );
    });

    test('returns true for TimeoutException', () {
      expect(
        AppErrorFormatter.isNetworkError(TimeoutException('Request timed out')),
        isTrue,
      );
    });

    test('returns true for ClientException with SocketException string', () {
      const rawError =
          "ClientException with SocketException: Failed host lookup: 'aijdrpisjamcspptrpiu.supabase.co' (OS Error: nodename nor servname provided, or not known, errno = 8)";
      expect(AppErrorFormatter.isNetworkError(rawError), isTrue);
    });

    test('returns true for Connection refused or connection reset', () {
      expect(AppErrorFormatter.isNetworkError('Connection refused (errno = 61)'), isTrue);
      expect(AppErrorFormatter.isNetworkError('Connection reset by peer'), isTrue);
    });

    test('returns false for unrelated errors', () {
      expect(AppErrorFormatter.isNetworkError('Invalid password length'), isFalse);
      expect(AppErrorFormatter.isNetworkError(null), isFalse);
    });
  });

  group('AppErrorFormatter.format', () {
    test('formats network errors cleanly into noInternetMessage', () {
      const rawError =
          "ClientException with SocketException: Failed host lookup: 'aijdrpisjamcspptrpiu.supabase.co' (OS Error: nodename nor servname provided, or not known, errno = 8)";
      final formatted = AppErrorFormatter.format(rawError);
      expect(formatted, equals(AppErrorFormatter.noInternetMessage));
      expect(formatted.contains('aijdrpisjamcspptrpiu'), isFalse);
      expect(formatted.contains('errno'), isFalse);
    });

    test('formats Supabase / Postgrest leaks cleanly', () {
      const dbError =
          'PostgrestException: {message: relation "water_intake" does not exist, code: 42P01} uri=https://aijdrpisjamcspptrpiu.supabase.co/rest/v1/water_intake';
      final formatted = AppErrorFormatter.format(dbError);
      expect(formatted, equals('Unable to sync data with server. Please try again.'));
      expect(formatted.contains('supabase.co'), isFalse);
    });

    test('formats auth errors into user-friendly text', () {
      expect(
        AppErrorFormatter.format('Invalid login credentials'),
        equals('Invalid email or password. Please try again.'),
      );
      expect(
        AppErrorFormatter.format('User already registered'),
        equals('An account with this email already exists. Try signing in.'),
      );
    });

    test('uses default message fallback when provided for empty or null', () {
      expect(
        AppErrorFormatter.format(null, defaultMessage: 'Custom fallback'),
        equals('Custom fallback'),
      );
    });
  });
}

