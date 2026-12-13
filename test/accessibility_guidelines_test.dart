import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flutter ships WCAG guideline matchers, and this app used none of them. These
/// tests run the real bottom bar — five destinations, `compact: true`, the exact
/// configuration `main_shell` builds — through the platform tap-target and
/// contrast guidelines.
///
/// The point is to catch the failures automatically rather than eyeballing them,
/// and to keep them caught: shrinking a tap target or dimming an inactive label
/// now fails the suite instead of quietly shipping.
void main() {
  // Mirrors _getNavDestinations(AthleteAppMode.athlete) in main_shell.dart.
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
    AppShellDestination(
      label: 'Nutrition',
      icon: Icons.restaurant_outlined,
      activeIcon: Icons.restaurant,
      accent: Color(0xFFFF9E00),
      background: Color(0xFFFFF7EA),
    ),
    AppShellDestination(
      label: 'Game',
      icon: Icons.sports_esports_outlined,
      activeIcon: Icons.sports_esports_rounded,
      accent: Color(0xFFF59E0B),
      background: Color(0xFFFEF3C7),
    ),
    AppShellDestination(
      label: 'Explore',
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore,
      accent: Color(0xFF10B981),
      background: Color(0xFFECFDF5),
    ),
  ];

  /// The narrowest phone the app claims to support. Tap targets are tightest
  /// here, because five destinations share the width.
  Future<void> pumpRealBar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // The bar renders over dark content in the real app; a white Scaffold
          // would flatter the contrast check.
          backgroundColor: const Color(0xFF0B1220),
          bottomNavigationBar: AppShellNavigationBar(
            currentIndex: 0,
            onTap: (_) {},
            destinations: destinations,
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('bottom navigation meets the Android tap-target guideline', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpRealBar(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    handle.dispose();
  });

  testWidgets('bottom navigation meets the iOS tap-target guideline', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpRealBar(tester);

    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    handle.dispose();
  });

  testWidgets('every tappable node carries a label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpRealBar(tester);

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    handle.dispose();
  });

  testWidgets('navigation labels meet the WCAG AA contrast guideline', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpRealBar(tester);

    await expectLater(tester, meetsGuideline(textContrastGuideline));

    handle.dispose();
  });
}
