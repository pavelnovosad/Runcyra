import 'package:athletics_app/widgets/cyra/cyra_card.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/cyra/juice_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraFocusableTap inside CyraFocusableTap throws assertion in debug mode',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final prevHandler = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CyraFocusableTap(
                onTap: () {},
                child: CyraFocusableTap(
                  onTap: () {},
                  child: const Text('Nested'),
                ),
              ),
            ),
          ),
        );
        expect(errors, isNotEmpty);
        expect(
          errors.any(
            (e) => e.exceptionAsString().contains('Nested interactive'),
          ),
          isTrue,
        );
      } finally {
        FlutterError.onError = prevHandler;
      }
    },
  );

  testWidgets(
    'CyraFocusableTap inside interactive CyraCard throws assertion in debug mode',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final prevHandler = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CyraCard(
                onTap: () {},
                child: CyraFocusableTap(
                  onTap: () {},
                  child: const Text('Nested'),
                ),
              ),
            ),
          ),
        );
        expect(errors, isNotEmpty);
        expect(
          errors.any(
            (e) => e.exceptionAsString().contains('Nested interactive'),
          ),
          isTrue,
        );
      } finally {
        FlutterError.onError = prevHandler;
      }
    },
  );

  testWidgets(
    'TopLitSurface(onTap:) wrapping CyraFocusableTap throws assertion in debug mode',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final prevHandler = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TopLitSurface(
                onTap: () {},
                child: CyraFocusableTap(
                  onTap: () {},
                  child: const Text('Nested'),
                ),
              ),
            ),
          ),
        );
        expect(errors, isNotEmpty);
        expect(
          errors.any(
            (e) => e.exceptionAsString().contains('Nested interactive'),
          ),
          isTrue,
        );
      } finally {
        FlutterError.onError = prevHandler;
      }
    },
  );

  testWidgets(
    'Sibling CyraFocusableTap controls inside non-interactive CyraCard pass',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraCard(
              child: Row(
                children: [
                  Expanded(
                    child: CyraFocusableTap(
                      onTap: () {},
                      child: const Text('Primary'),
                    ),
                  ),
                  CyraFocusableTap(
                    onTap: () {},
                    child: const Text('Secondary'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
