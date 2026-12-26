import 'dart:ui' show SemanticsRole, Tristate;

import 'package:athletics_app/screens/training/training_shell.dart';
import 'package:athletics_app/widgets/app_cinematic_background.dart';
import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:athletics_app/widgets/cyra/cyra_focusable_tap.dart';
import 'package:athletics_app/widgets/cyra/cyra_landmark_scope.dart';
import 'package:athletics_app/widgets/cyra/cyra_scaffold.dart';
import 'package:athletics_app/widgets/cyra/cyra_segmented_control.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

List<SemanticsNode> _collectNodes(SemanticsNode root) {
  final out = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    out.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return out;
}

SemanticsNode _rootSemanticsNode(WidgetTester tester) {
  return tester
      .binding
      .renderViews
      .first
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  testWidgets(
    'CyraMainLandmark exposes main role standalone and avoids nested main errors',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: CyraMainLandmark(
            label: 'Primary workspace',
            child: CyraScaffold(
              variant: AppBackgroundVariant.training,
              title: 'Nested cyra',
              body: AppSectionScaffold(
                variant: AppBackgroundVariant.training,
                body: CyraMainLandmark(
                  label: 'Inner landmark',
                  child: Text('Body text'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final root = _rootSemanticsNode(tester);
      final mainNodes = _collectNodes(
        root,
      ).where((n) => n.getSemanticsData().role == SemanticsRole.main).toList();

      expect(mainNodes, hasLength(1));
      expect(mainNodes.single.getSemanticsData().label, 'Primary workspace');
      handle.dispose();
    },
  );

  testWidgets('CyraScaffold emits main landmark when rendered standalone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      const MaterialApp(
        home: CyraScaffold(
          variant: AppBackgroundVariant.training,
          title: 'Workouts',
          body: Text('Workout list'),
        ),
      ),
    );

    await tester.pump();
    expect(tester.takeException(), isNull);

    final root = _rootSemanticsNode(tester);
    final mainNodes = _collectNodes(
      root,
    ).where((n) => n.getSemanticsData().role == SemanticsRole.main).toList();

    expect(mainNodes, hasLength(1));
    expect(mainNodes.single.getSemanticsData().label, 'Workouts');
    handle.dispose();
  });

  testWidgets(
    'AppShellNavigationBar and SectionRail expose labeled navigation landmarks',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SectionRail(activeIndex: 0, onSelect: (_) {}),
            bottomNavigationBar: AppShellNavigationBar(
              currentIndex: 0,
              onTap: (_) {},
              destinations: const <AppShellDestination>[
                AppShellDestination(
                  label: 'Today',
                  icon: Icons.today_outlined,
                  activeIcon: Icons.today,
                  accent: Color(0xFFFF5E3A),
                  background: Colors.white,
                ),
                AppShellDestination(
                  label: 'Training',
                  icon: Icons.directions_run_outlined,
                  activeIcon: Icons.directions_run,
                  accent: Color(0xFF007AFF),
                  background: Colors.white,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final root = _rootSemanticsNode(tester);
      final navNodes = _collectNodes(root)
          .where((n) => n.getSemanticsData().role == SemanticsRole.navigation)
          .toList();

      expect(navNodes, hasLength(2));
      final labels = navNodes.map((n) => n.getSemanticsData().label).toSet();
      expect(
        labels,
        containsAll(<String>['Primary navigation', 'Section navigation']),
      );
      handle.dispose();
    },
  );

  testWidgets(
    'CyraSegmentedControl exposes tabBar with mutually exclusive tab children',
    (tester) async {
      final handle = tester.ensureSemantics();

      var value = 'day';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CyraSegmentedControl<String>(
                items: const <CyraSegmentItem<String>>[
                  CyraSegmentItem(value: 'day', label: 'Day'),
                  CyraSegmentItem(value: 'week', label: 'Week'),
                ],
                selectedValue: value,
                onChanged: (next) => setState(() => value = next),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final root = _rootSemanticsNode(tester);
      final nodes = _collectNodes(root);
      final tabBars = nodes
          .where((n) => n.getSemanticsData().role == SemanticsRole.tabBar)
          .toList();
      final tabs = nodes
          .where((n) => n.getSemanticsData().role == SemanticsRole.tab)
          .toList();

      expect(tabBars, hasLength(1));
      expect(tabs, hasLength(2));
      for (final tab in tabs) {
        final data = tab.getSemanticsData();
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      }
      expect(
        tabs
            .firstWhere((t) => t.getSemanticsData().label == 'Day')
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(
        tabs
            .firstWhere((t) => t.getSemanticsData().label == 'Week')
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isFalse,
      );
      handle.dispose();
    },
  );

  testWidgets(
    'CyraFocusableTap forwards semanticRole and inMutuallyExclusiveGroup',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraFocusableTap(
              semanticRole: SemanticsRole.tab,
              inMutuallyExclusiveGroup: true,
              selected: true,
              excludeSemantics: true,
              semanticLabel: 'Overview',
              onTap: () {},
              child: const Text('Overview'),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);

      final data = tester
          .getSemantics(find.bySemanticsLabel('Overview'))
          .getSemanticsData();
      expect(data.role, SemanticsRole.tab);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      handle.dispose();
    },
  );

  testWidgets(
    'TrainingShell skip link is visible and tappable under accessibleNavigation',
    (tester) async {
      final handle = tester.ensureSemantics();

      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              accessibleNavigation: true,
            ),
            child: const TrainingShell(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      final skipText = find.text('Skip to training content');
      expect(skipText, findsOneWidget);

      final opacityWidget = tester.widget<Opacity>(
        find.ancestor(of: skipText, matching: find.byType(Opacity)).first,
      );
      expect(opacityWidget.opacity, 1.0);

      final ignoreWidget = tester.widget<IgnorePointer>(
        find.ancestor(of: skipText, matching: find.byType(IgnorePointer)).first,
      );
      expect(ignoreWidget.ignoring, isFalse);

      final skipSize = tester.getSize(
        find.ancestor(of: skipText, matching: find.byType(Container)).first,
      );
      expect(skipSize.width, greaterThanOrEqualTo(44));
      expect(skipSize.height, greaterThanOrEqualTo(44));

      await tester.tap(skipText);
      await tester.pump();
      expect(tester.takeException(), isNull);
      handle.dispose();
    },
  );
}
