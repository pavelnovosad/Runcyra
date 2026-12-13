import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bottom navigation is the first control a screen-reader user meets, and
/// it used to be a bare GestureDetector: the label was read out, but nothing
/// said it was a button or which tab was selected.
void main() {
  const destinations = <AppShellDestination>[
    AppShellDestination(
      label: 'Today',
      icon: Icons.wb_sunny_outlined,
      activeIcon: Icons.wb_sunny_rounded,
      accent: Color(0xFF38BDF8),
      background: Color(0xFFF1FBFF),
    ),
    AppShellDestination(
      label: 'Training',
      icon: Icons.fitness_center_outlined,
      activeIcon: Icons.fitness_center,
      accent: Color(0xFFEF4444),
      background: Color(0xFFFFF3F2),
    ),
  ];

  Future<void> pumpBar(
    WidgetTester tester, {
    required int currentIndex,
    required void Function(int) onTap,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppShellNavigationBar(
            currentIndex: currentIndex,
            onTap: onTap,
            destinations: destinations,
          ),
        ),
      ),
    );
  }

  testWidgets('every destination is announced as a selectable button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester, currentIndex: 1, onTap: (_) {});

    expect(
      tester.getSemantics(find.bySemanticsLabel('Training')),
      matchesSemantics(
        label: 'Training',
        isButton: true,
        isFocusable: true,
        hasFocusAction: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Today')),
      matchesSemantics(
        label: 'Today',
        isButton: true,
        isFocusable: true,
        hasFocusAction: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );

    handle.dispose();
  });

  testWidgets('the advertised tap action routes to the callback', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var tapped = -1;
    await pumpBar(tester, currentIndex: 0, onTap: (index) => tapped = index);

    await tester.tap(find.text('Training'));
    await tester.pump();

    expect(tapped, 1);

    handle.dispose();
  });

  testWidgets('the label is announced once, not duplicated', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester, currentIndex: 0, onTap: (_) {});

    // Inner semantics are excluded, so the label must resolve to exactly one
    // node rather than a wrapper plus the inner Text.
    expect(find.bySemanticsLabel('Today'), findsOneWidget);

    handle.dispose();
  });
}
