import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitfuel_ai/shared/widgets/network_error_widget.dart';

void main() {
  testWidgets('NetworkErrorWidget renders offline title and retry button', (tester) async {
    bool retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NetworkErrorWidget(
            error: 'SocketException: Failed host lookup',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('No Internet Connection'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);

    await tester.tap(find.text('Try Again'));
    await tester.pump();
    expect(retried, isTrue);
  });

  testWidgets('NetworkErrorWidget renders compact card layout correctly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NetworkErrorWidget(
            compact: true,
            title: 'Offline Mode',
            message: 'Showing cached data',
          ),
        ),
      ),
    );

    expect(find.text('Offline Mode'), findsOneWidget);
    expect(find.text('Showing cached data'), findsOneWidget);
  });
}
