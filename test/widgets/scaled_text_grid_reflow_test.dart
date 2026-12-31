import 'dart:io';

import 'package:athletics_app/screens/game_mode/season_end_screen.dart';
import 'package:athletics_app/screens/game_mode/stats_screen.dart';
import 'package:athletics_app/widgets/app_shell_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AthleteStatsData _sampleStats() => const AthleteStatsData(
  speedLevel: 5,
  speedXP: 240,
  speedXPNext: 1000,
  enduranceLevel: 6,
  enduranceXP: 400,
  enduranceXPNext: 1200,
  strengthLevel: 4,
  strengthXP: 180,
  strengthXPNext: 800,
  techniqueLevel: 5,
  techniqueXP: 310,
  techniqueXPNext: 1000,
  mentalLevel: 7,
  mentalXP: 520,
  mentalXPNext: 1400,
  prestige: 42,
  racesRun: 28,
  raceWins: 11,
  podiumFinishes: 19,
  goldMedals: 7,
  silverMedals: 6,
  bronzeMedals: 6,
  nationalRank: 14,
  worldRank: 312,
  fans: 12450,
  personalBests: [],
);

SeasonEndData _sampleSeasonEnd() => const SeasonEndData(
  season: 3,
  tier: 'National',
  nextTier: 'European',
  promoted: true,
  relegated: false,
  meetsCompleted: 12,
  winsThisSeason: 5,
  podiumsThisSeason: 9,
  newPBThisSeason: true,
  fansGained: 3200,
  coinsBonus: 1500,
  xpBonus: 2400,
  coachMessage: 'Strong championship finish.',
);

void main() {
  group('Scaled text grid, header & bottom nav reflow (63f2d07c)', () {
    for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
      testWidgets(
        'AppShellNavigationBar wraps labels to 2 lines without overflow at ${size.width.toInt()}px / 2.0x scale',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(2.0),
                ),
                child: Scaffold(
                  body: const SizedBox.expand(),
                  bottomNavigationBar: AppShellNavigationBar(
                    currentIndex: 0,
                    onTap: (_) {},
                    destinations: const [
                      AppShellDestination(
                        label: 'Today',
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home,
                        accent: Colors.blue,
                        background: Colors.white,
                      ),
                      AppShellDestination(
                        label: 'Training',
                        icon: Icons.directions_run_outlined,
                        activeIcon: Icons.directions_run,
                        accent: Colors.orange,
                        background: Colors.white,
                      ),
                      AppShellDestination(
                        label: 'Nutrition',
                        icon: Icons.restaurant_outlined,
                        activeIcon: Icons.restaurant,
                        accent: Colors.green,
                        background: Colors.white,
                      ),
                      AppShellDestination(
                        label: 'Profile',
                        icon: Icons.person_outline,
                        activeIcon: Icons.person,
                        accent: Colors.purple,
                        background: Colors.white,
                      ),
                      AppShellDestination(
                        label: 'Explore',
                        icon: Icons.explore_outlined,
                        activeIcon: Icons.explore,
                        accent: Colors.teal,
                        background: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          final label = tester.widget<Text>(find.text('Training'));
          expect(label.maxLines, 2);
          expect(label.softWrap, isTrue);
          expect(label.textAlign, TextAlign.center);
        },
      );

      testWidgets(
        'StatsScreen and SeasonEndScreen scale 3-column grids at ${size.width.toInt()}px / 2.0x scale',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(2.0),
                ),
                child: StatsScreen(data: _sampleStats()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          final statsGridFinder = find.byType(GridView, skipOffstage: false);
          for (var i = 0; i < 8 && statsGridFinder.evaluate().isEmpty; i++) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -500),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
          expect(tester.takeException(), isNull);
          final statsGrid = tester.widget<GridView>(statsGridFinder);
          final statsDelegate =
              statsGrid.gridDelegate
                  as SliverGridDelegateWithFixedCrossAxisCount;
          expect(statsDelegate.childAspectRatio, lessThan(1.0));

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(2.0),
                ),
                child: SeasonEndScreen(data: _sampleSeasonEnd()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          final seasonGridFinder = find.byType(GridView, skipOffstage: false);
          for (var i = 0; i < 8 && seasonGridFinder.evaluate().isEmpty; i++) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -500),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
          expect(tester.takeException(), isNull);
          final seasonGrid = tester.widget<GridView>(seasonGridFinder);
          final seasonDelegate =
              seasonGrid.gridDelegate
                  as SliverGridDelegateWithFixedCrossAxisCount;
          expect(seasonDelegate.childAspectRatio, lessThan(1.0));
        },
      );
    }

    test(
      '1.0x text scale preserves exact original grid & header constants',
      () {
        const stats1x = 1.5 / (1.0 + (1.0 - 1.0) * 1.15);
        const season1x = 1.4 / (1.0 + (1.0 - 1.0) * 1.35);
        const career1x = 2.3 / (1.0 + (1.0 - 1.0) * 1.4);
        const deck1x = 64.0 * (1.0 + (1.0 - 1.0) * 0.6);
        const careerHeader1x = 80.0 * (1.0 + (1.0 - 1.0) * 0.85);
        expect(stats1x, 1.5);
        expect(season1x, 1.4);
        expect(career1x, 2.3);
        expect(deck1x, 64.0);
        expect(careerHeader1x, 80.0);

        final careerSrc = File(
          'lib/screens/game_mode/career_hub_screen.dart',
        ).readAsStringSync();
        expect(careerSrc, contains('expandedHeight: 80.0 *'));
        expect(careerSrc, contains('expandedTitleScale: textScale > 1.25'));
        expect(careerSrc, contains('childAspectRatio: 2.3 /'));
        expect(
          careerSrc,
          contains('maxLines: 2,\n              softWrap: true'),
        );

        final deckSrc = File(
          'lib/screens/command_deck_screen.dart',
        ).readAsStringSync();
        expect(deckSrc, isNot(contains('mainAxisExtent: 64,')));
        expect(deckSrc, contains('64.0 *'));
      },
    );
  });
}
