import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/screens/game_mode/stats_screen.dart';
import 'package:athletics_app/screens/nutrition/race_fueling_strategy_screen.dart';
import 'package:athletics_app/screens/profile/analytics_dashboard_screen.dart';
import 'package:athletics_app/screens/profile/system_health_screen.dart';
import 'package:athletics_app/screens/training/chronic_load_screen.dart';
import 'package:athletics_app/screens/training/zone_calibration_screen.dart';
import 'package:athletics_app/screens/wellness/sweat_sodium_screen.dart';
import 'package:athletics_app/widgets/app_cinematic_background.dart';
import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: child);
}

List<SemanticsNode> _collectNodes(SemanticsNode root) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return nodes;
}

void _expectValidTableSemantics(
  WidgetTester tester, {
  required int minDataRows,
  required int expectedColumns,
}) {
  final root = tester.getSemantics(find.byType(MaterialApp));
  final nodes = _collectNodes(root);
  final tables = nodes
      .where((n) => n.getSemanticsData().role == SemanticsRole.table)
      .toList();
  expect(tables, isNotEmpty, reason: 'Expected at least one table role node');

  final table = tables.first;
  final rows = <SemanticsNode>[];
  table.visitChildren((child) {
    expect(
      child.getSemanticsData().role,
      SemanticsRole.row,
      reason: 'Every direct child of table must have role row',
    );
    rows.add(child);
    return true;
  });
  expect(rows.length, greaterThanOrEqualTo(minDataRows + 1));

  final headerCells = <SemanticsNode>[];
  rows.first.visitChildren((cell) {
    expect(cell.getSemanticsData().role, SemanticsRole.columnHeader);
    headerCells.add(cell);
    return true;
  });
  expect(headerCells.length, expectedColumns);

  for (final row in rows.skip(1)) {
    final dataCells = <SemanticsNode>[];
    row.visitChildren((cell) {
      expect(cell.getSemanticsData().role, SemanticsRole.cell);
      dataCells.add(cell);
      return true;
    });
    expect(dataCells.length, expectedColumns);
  }
}

void _expectHeadingLevelOne(WidgetTester tester) {
  final root = tester.getSemantics(find.byType(MaterialApp));
  final nodes = _collectNodes(root);
  final h1Nodes = nodes.where((n) {
    final data = n.getSemanticsData();
    return data.flagsCollection.isHeader && data.headingLevel == 1;
  }).toList();
  expect(
    h1Nodes,
    isNotEmpty,
    reason: 'Expected a semantics node with header: true and headingLevel: 1',
  );
}

void main() {
  testWidgets('StatsScreen PB table exposes valid table semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          const StatsScreen(
            data: AthleteStatsData(
              speedLevel: 2,
              speedXP: 100,
              speedXPNext: 400,
              enduranceLevel: 2,
              enduranceXP: 50,
              enduranceXPNext: 400,
              strengthLevel: 1,
              strengthXP: 20,
              strengthXPNext: 200,
              techniqueLevel: 1,
              techniqueXP: 10,
              techniqueXPNext: 200,
              mentalLevel: 1,
              mentalXP: 10,
              mentalXPNext: 200,
              prestige: 5,
              racesRun: 3,
              raceWins: 1,
              podiumFinishes: 2,
              goldMedals: 1,
              silverMedals: 1,
              bronzeMedals: 0,
              nationalRank: 12,
              worldRank: 240,
              fans: 100,
              personalBests: [
                PBEntry(event: '100m', time: 11.42, season: 1),
                PBEntry(event: '400m', time: 52.10, season: 2),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      _expectValidTableSemantics(tester, minDataRows: 2, expectedColumns: 3);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('SweatSodiumScreen adaptation table exposes table semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrap(const SweatSodiumScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      final tile = find.byType(ExpansionTile);
      await tester.ensureVisible(tile.first);
      await tester.tap(tile.first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      _expectValidTableSemantics(tester, minDataRows: 3, expectedColumns: 3);
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'ZoneCalibrationScreen comparison table exposes valid table semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        tester.view.physicalSize = const Size(1200, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            ZoneCalibrationScreen(
              profile: UserProfile(name: 'Test', createdAt: DateTime(2025)),
              sessions: const [],
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final tabs = find.byType(Tab);
        await tester.tap(tabs.at(1));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        final calcButton = find.byType(ElevatedButton);
        expect(calcButton, findsWidgets);
        await tester.ensureVisible(calcButton.first);
        await tester.tap(calcButton.first);
        await tester.pump(const Duration(milliseconds: 200));

        _expectValidTableSemantics(tester, minDataRows: 1, expectedColumns: 3);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets('Standalone screens expose headingLevel 1 header semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final screens = <Widget>[
        const RaceFuelingStrategyScreen(),
        const ChronicLoadScreen(),
        const AnalyticsDashboardScreen(),
        const SystemHealthScreen(),
      ];

      for (final screen in screens) {
        await tester.pumpWidget(_wrap(screen));
        await tester.pump(const Duration(milliseconds: 100));
        _expectHeadingLevelOne(tester);
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets('Shared Cyra primitives expose headingLevel 1 and 2 hierarchy', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _wrap(
          const CyraScaffold(
            variant: AppBackgroundVariant.training,
            title: 'Page Title',
            body: Column(
              children: [
                CyraSectionHeader(title: 'Section One'),
                CyraGroupedSection(
                  header: 'Group Two',
                  children: [Text('Item')],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final root = tester.getSemantics(find.byType(MaterialApp));
      final nodes = _collectNodes(root);
      expect(
        nodes.any((n) {
          final d = n.getSemanticsData();
          return d.flagsCollection.isHeader &&
              d.headingLevel == 1 &&
              d.label.contains('Page Title');
        }),
        isTrue,
      );
      expect(
        nodes.any((n) {
          final d = n.getSemanticsData();
          return d.flagsCollection.isHeader &&
              d.headingLevel == 2 &&
              d.label.contains('SECTION ONE');
        }),
        isTrue,
      );
      expect(
        nodes.any((n) {
          final d = n.getSemanticsData();
          return d.flagsCollection.isHeader &&
              d.headingLevel == 2 &&
              d.label.contains('GROUP TWO');
        }),
        isTrue,
      );

      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: CustomScrollView(
              slivers: [
                CyraSliverNavigationBar(largeTitle: 'Sliver Title'),
                SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final sliverNodes = _collectNodes(
        tester.getSemantics(find.byType(MaterialApp)),
      );
      expect(
        sliverNodes.any((n) {
          final d = n.getSemanticsData();
          return d.flagsCollection.isHeader && d.headingLevel == 1;
        }),
        isTrue,
      );
    } finally {
      handle.dispose();
    }
  });
}
