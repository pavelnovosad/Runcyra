import 'package:athletics_app/theme/app_page_transitions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'cyraPageTransitionsTheme builds iOS transitions in standard and reduced motion',
    (tester) async {
      for (final disableAnimations in const [false, true]) {
        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            theme: ThemeData(
              platform: TargetPlatform.iOS,
              pageTransitionsTheme: cyraPageTransitionsTheme,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: disableAnimations),
              child: child!,
            ),
            home: const Scaffold(body: Text('Page A')),
          ),
        );
        navKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Page B')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Page B'), findsOneWidget);
      }
    },
  );
}
