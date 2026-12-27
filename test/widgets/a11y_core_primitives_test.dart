import 'dart:ui' show Tristate;

import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:athletics_app/widgets/cyra/cyra_button.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/cyra/cyra_section_header.dart';
import 'package:athletics_app/widgets/cyra/cyra_segmented_control.dart';
import 'package:athletics_app/widgets/effects/shimmer_preloader.dart';
import 'package:athletics_app/widgets/effects/tactile_spring_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WCAG 2.2 Core Primitives A11y', () {
    testWidgets(
      'CyraButton exposes button semantics and activates via Tab + Enter',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        var tapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraButton(
                  label: 'Spustit běh',
                  onPressed: () => tapped = true,
                ),
              ),
            ),
          ),
        );

        final semantics = tester.getSemantics(find.byType(CyraButton));
        // ignore: deprecated_member_use
        expect(semantics.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(semantics.label, 'Spustit běh');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(tapped, isTrue);
        semanticsHandle.dispose();
      },
    );

    testWidgets(
      'CyraSegmentedControl exposes semantics and switches selection via keyboard',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        var selected = 'day';

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CyraSegmentedControl<String>(
                  items: const [
                    CyraSegmentItem(value: 'day', label: 'Den'),
                    CyraSegmentItem(value: 'week', label: 'Týden'),
                  ],
                  selectedValue: selected,
                  onChanged: (v) => setState(() => selected = v),
                ),
              ),
            ),
          ),
        );

        final daySemantics = tester.getSemantics(find.bySemanticsLabel('Den'));
        expect(daySemantics.role, SemanticsRole.tab);
        expect(daySemantics.flagsCollection.isButton, isFalse);
        // ignore: deprecated_member_use
        expect(daySemantics.hasFlag(SemanticsFlag.isSelected), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(selected, 'week');
        semanticsHandle.dispose();
      },
    );

    testWidgets(
      'AppShellNavigationBar exposes selected semantics and activates via keyboard',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        var activeTab = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              bottomNavigationBar: StatefulBuilder(
                builder: (context, setState) => AppShellNavigationBar(
                  currentIndex: activeTab,
                  onTap: (index) => setState(() => activeTab = index),
                  destinations: const [
                    AppShellDestination(
                      label: 'Dnes',
                      icon: Icons.today_outlined,
                      activeIcon: Icons.today,
                      accent: Color(0xFFFF5E3A),
                      background: Colors.white,
                    ),
                    AppShellDestination(
                      label: 'Trénink',
                      icon: Icons.directions_run_outlined,
                      activeIcon: Icons.directions_run,
                      accent: Color(0xFF007AFF),
                      background: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final todaySemantics = tester.getSemantics(
          find.bySemanticsLabel('Dnes'),
        );
        // ignore: deprecated_member_use
        expect(todaySemantics.hasFlag(SemanticsFlag.isButton), isTrue);
        // ignore: deprecated_member_use
        expect(todaySemantics.hasFlag(SemanticsFlag.isSelected), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(activeTab, 1);
        semanticsHandle.dispose();
      },
    );

    testWidgets('TactileSpringCard activates onTap via keyboard Enter', (
      tester,
    ) async {
      var pressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TactileSpringCard(
              onTap: () => pressed = true,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Detail aktivity'),
              ),
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(pressed, isTrue);
    });

    testWidgets('CyraSectionHeader marks title block with header semantics', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: CyraSectionHeader(title: 'Týdenní přehled')),
        ),
      );

      final headerFinder = find.ancestor(
        of: find.text('TÝDENNÍ PŘEHLED'),
        matching: find.byType(Semantics),
      );
      final semantics = tester.getSemantics(headerFinder.first);
      // ignore: deprecated_member_use
      expect(semantics.hasFlag(SemanticsFlag.isHeader), isTrue);
      semanticsHandle.dispose();
    });

    testWidgets(
      'ShimmerPreloader disables shimmer animation when Reduce Motion is enabled',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(body: ShimmerPreloader(width: 120, height: 24)),
            ),
          ),
        );

        final shimmer = tester.widget<Shimmer>(find.byType(Shimmer));
        expect(shimmer.enabled, isFalse);
      },
    );

    testWidgets(
      'CyraFocusableTap invokes onActivate via Enter/Space without tap-up cancellation',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        var activatedCount = 0;
        var cancelledCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: CyraFocusableTap(
                  semanticLabel: 'Hold to finish',
                  onActivate: () => activatedCount++,
                  onTapDown: (_) {},
                  onTapUp: (_) => cancelledCount++,
                  child: const SizedBox(
                    width: 160,
                    height: 54,
                    child: Text('Finish'),
                  ),
                ),
              ),
            ),
          ),
        );

        final semantics = tester.getSemantics(find.byType(CyraFocusableTap));
        // ignore: deprecated_member_use
        expect(semantics.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(semantics.label, contains('Hold to finish'));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();

        expect(activatedCount, 2);
        expect(cancelledCount, 0);
        semanticsHandle.dispose();
      },
    );

    testWidgets(
      'CyraFocusableTap supports useMaterialInk, expand, and exposeDisabledSemantics',
      (tester) async {
        final handle = tester.ensureSemantics();
        var taps = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    semanticLabel: 'Ink action',
                    onTap: () => taps++,
                    child: const SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: Text('Ink'),
                    ),
                  ),
                  const CyraFocusableTap(
                    exposeDisabledSemantics: true,
                    semanticLabel: 'Locked action',
                    onTap: null,
                    child: SizedBox(height: 40, child: Text('Locked')),
                  ),
                ],
              ),
            ),
          ),
        );

        final inkSemantics = tester.getSemantics(
          find.bySemanticsLabel('Ink action'),
        );
        expect(inkSemantics.flagsCollection.isButton, isTrue);
        expect(inkSemantics.flagsCollection.isEnabled, Tristate.isTrue);
        // Full-width expand skips shrink-wrapping Align.
        final inkSize = tester.getSize(find.byType(CyraFocusableTap).first);
        expect(inkSize.width, equals(800.0));

        // Single Tab stop: InkWell has canRequestFocus: false.
        final inkWell = tester.widget<InkWell>(find.byType(InkWell));
        expect(inkWell.canRequestFocus, isFalse);

        await tester.tap(find.text('Ink'));
        await tester.pump();
        expect(taps, 1);

        final lockedSemantics = tester.getSemantics(
          find.bySemanticsLabel(RegExp('Locked action')),
        );
        expect(lockedSemantics.flagsCollection.isButton, isTrue);
        expect(lockedSemantics.flagsCollection.isEnabled, Tristate.isFalse);

        handle.dispose();
      },
    );
  });
}
