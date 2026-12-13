import 'dart:convert';
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/territory_conquest_milestones.dart';
import 'package:athletics_app/models/map_conquest_season_models.dart';
import 'package:athletics_app/services/map_conquest_season_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MapConquestSeasonService', () {
    test('builds season progress from current-window routes only', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: <GpsRoute>[
          _loopRoute('current', DateTime(2026, 5, 20), 50.0755, 14.4378),
          _loopRoute('old', DateTime(2026, 3, 10), 50.0855, 14.4478),
        ],
        scopeLabel: 'Running territory',
        referenceDate: DateTime(2026, 5, 22),
      );

      expect(snapshot.seasonLabel, 'Conquest Season 5');
      expect(snapshot.routeCount, 1);
      expect(snapshot.scopeLabel, 'Running territory');
      expect(snapshot.resetLabel, 'Resets in 9 days');
      expect(snapshot.distanceKm, greaterThan(0));
      expect(snapshot.conquestScore, greaterThan(0));
      expect(snapshot.summary, contains('captured'));
      expect(snapshot.milestones.length, 12);
      expect(snapshot.relics.length, 4);
      expect(snapshot.tacticalMissions.length, 3);
      expect(snapshot.dominanceRank.rankLevel, greaterThanOrEqualTo(1));
    });

    test('returns first-sweep guidance when no routes exist yet', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: const <GpsRoute>[],
        scopeLabel: 'All movement',
        referenceDate: DateTime(2026, 5, 22),
      );

      expect(snapshot.routeCount, 0);
      expect(snapshot.conquestScore, 0);
      expect(snapshot.tierLabel, 'First sweep');
      expect(snapshot.rewardHeadline, 'No season reward pressure yet');
      expect(snapshot.nextMission, contains('Start the first sweep'));
      expect(snapshot.sectors.length, 4);
      expect(snapshot.hasQuadraticDominance, false);
      expect(snapshot.milestones.length, 12);
      expect(snapshot.dominanceRank.title, 'Průzkumník nováček');
    });

    test('evaluates completed milestones and claimed status accurately', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: <GpsRoute>[
          _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          _loopRoute('r2', DateTime(2026, 5, 21), 50.0760, 14.4380),
        ],
        scopeLabel: 'Running',
        referenceDate: DateTime(2026, 5, 22),
        conquestStreak: 8,
        treasuryScore: 5500,
        claimedMilestoneIds: {'m_first_hex', 'm_streak_7'},
      );

      final firstHexMilestone = snapshot.milestones.firstWhere(
        (m) => m.id == 'm_first_hex',
      );
      expect(firstHexMilestone.isCompleted, true);
      expect(firstHexMilestone.isClaimed, true);

      final streak7Milestone = snapshot.milestones.firstWhere(
        (m) => m.id == 'm_streak_7',
      );
      expect(streak7Milestone.isCompleted, true);
      expect(streak7Milestone.isClaimed, true);

      final treasuryMilestone = snapshot.milestones.firstWhere(
        (m) => m.id == 'm_treasury_tycoon',
      );
      expect(treasuryMilestone.isCompleted, true);
      expect(treasuryMilestone.isClaimed, false);

      expect(snapshot.completedMilestonesCount, greaterThanOrEqualTo(3));
      expect(snapshot.unclaimedMilestonesCount, greaterThanOrEqualTo(1));
    });

    test('activates fortified sector status and quadratic dominance', () {
      final service = MapConquestSeasonService();

      final now = DateTime(2026, 5, 22);
      final future = now.add(const Duration(hours: 36));

      final snapshot = service.build(
        routes: const <GpsRoute>[],
        scopeLabel: 'All',
        referenceDate: now,
        fortifiedSectors: {'alfa': future, 'beta': future},
      );

      final alfa = snapshot.sectors.firstWhere((s) => s.id == 'alfa');
      final beta = snapshot.sectors.firstWhere((s) => s.id == 'beta');
      final gamma = snapshot.sectors.firstWhere((s) => s.id == 'gamma');

      expect(alfa.isFortified, true);
      expect(beta.isFortified, true);
      expect(gamma.isFortified, false);
      expect(snapshot.fortifiedSectorsCount, 2);
    });

    test('unlocks and equips relics based on milestone completions', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: <GpsRoute>[
          _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
        ],
        scopeLabel: 'Running',
        referenceDate: DateTime(2026, 5, 22),
        treasuryScore: 6000,
        equippedRelicIds: {'relic_radar', 'relic_capacitor'},
      );

      final radar = snapshot.relics.firstWhere((r) => r.id == 'relic_radar');
      expect(radar.isUnlocked, true);
      expect(radar.isEquipped, true);

      final capacitor = snapshot.relics.firstWhere(
        (r) => r.id == 'relic_capacitor',
      );
      expect(capacitor.isUnlocked, true);
      expect(capacitor.isEquipped, true);
    });

    test(
      'generates sector guardians and doubles yield when player is overlord',
      () {
        final service = MapConquestSeasonService();

        final snapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          ],
          scopeLabel: 'Running',
          referenceDate: DateTime(2026, 5, 22),
          overlordSectorIds: {'alfa'},
        );

        expect(snapshot.sectorGuardians.length, 4);

        final alfaSector = snapshot.sectors.firstWhere((s) => s.id == 'alfa');
        expect(alfaSector.isOverlordActive, true);
        expect(alfaSector.strategicDividendYield, 300); // 150 * 2
        expect(alfaSector.guardian, isNotNull);
        expect(alfaSector.guardian!.isPlayerOverlord, true);
        expect(snapshot.defeatedGuardiansCount, 1);

        final betaSector = snapshot.sectors.firstWhere((s) => s.id == 'beta');
        expect(betaSector.isOverlordActive, false);
        expect(betaSector.strategicDividendYield, 180);
      },
    );

    test('generates tactical supply drops and handles claimed state', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: <GpsRoute>[
          _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
        ],
        scopeLabel: 'Running',
        referenceDate: DateTime(2026, 5, 22),
        claimedSupplyDropIds: {'drop_alfa_1'},
        nanoCrystals: 500,
      );

      expect(snapshot.supplyDrops.length, 4);
      expect(snapshot.nanoCrystalsBalance, 500);

      final drop1 = snapshot.supplyDrops.firstWhere(
        (d) => d.id == 'drop_alfa_1',
      );
      expect(drop1.isClaimed, true);

      final drop2 = snapshot.supplyDrops.firstWhere(
        (d) => d.id == 'drop_beta_1',
      );
      expect(drop2.isClaimed, false);
      expect(snapshot.availableSupplyDropsCount, 3);
    });

    test('manages relic levels and overcharge matrix scaling', () {
      final service = MapConquestSeasonService();

      final snapshot = service.build(
        routes: <GpsRoute>[
          _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
        ],
        scopeLabel: 'Running',
        referenceDate: DateTime(2026, 5, 22),
        relicLevels: {'relic_radar': 3, 'relic_shield': 2},
      );

      final radar = snapshot.relics.firstWhere((r) => r.id == 'relic_radar');
      expect(radar.level, 3);
      expect(radar.levelLabel, 'Mk III Overcharged');
      expect(radar.isOvercharged, true);
      expect(radar.upgradeCost, 0);

      final shield = snapshot.relics.firstWhere((r) => r.id == 'relic_shield');
      expect(shield.level, 2);
      expect(shield.levelLabel, 'Mk II');
      expect(shield.isOvercharged, false);
      expect(shield.upgradeCost, 280);
    });

    test(
      'handles War Chest charge ratio, ready state, and blitz combo multiplier',
      () {
        final service = MapConquestSeasonService();

        final readySnapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 21), 50.0755, 14.4378),
          ],
          scopeLabel: 'All',
          referenceDate: DateTime(2026, 5, 22),
          warChestCharge: 100,
        );

        expect(readySnapshot.warChest.currentCharge, 100);
        expect(readySnapshot.warChest.isReadyToOpen, true);
        expect(readySnapshot.warChest.chargeRatio, 1.0);
        expect(readySnapshot.warChest.blitzComboMultiplier, 2);
        expect(
          readySnapshot.warChest.blitzComboTitle,
          contains('Teritoriální spěch'),
        );

        final feverSnapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 21), 50.0755, 14.4378),
            _loopRoute('r2', DateTime(2026, 5, 21), 50.0760, 14.4380),
            _loopRoute('r3', DateTime(2026, 5, 22), 50.0765, 14.4385),
          ],
          scopeLabel: 'All',
          referenceDate: DateTime(2026, 5, 22),
          warChestCharge: 50,
        );

        expect(feverSnapshot.warChest.isReadyToOpen, false);
        expect(feverSnapshot.warChest.blitzComboMultiplier, 3);
        expect(
          feverSnapshot.warChest.blitzComboTitle,
          contains('Blesková horečka'),
        );
      },
    );

    test(
      'generates rival faction sieges, marks sectors as besieged, and respects defended state',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22);

        final snapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          ],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshot.sieges.length, 2);
        expect(snapshot.activeSiegesCount, 2);

        final alfaSector = snapshot.sectors.firstWhere((s) => s.id == 'alfa');
        expect(alfaSector.isBesieged, true);
        expect(alfaSector.activeSiege, isNotNull);
        expect(alfaSector.activeSiege!.factionName, 'Černí Panteři');
        expect(alfaSector.status, contains('Obléháno: Černí Panteři'));

        // Now defend Alfa
        final defendedSnapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          ],
          scopeLabel: 'Running',
          referenceDate: now,
          defendedSiegeIds: {'siege_panthers_alfa'},
        );

        expect(defendedSnapshot.activeSiegesCount, 1);
        final defendedAlfa = defendedSnapshot.sectors.firstWhere(
          (s) => s.id == 'alfa',
        );
        expect(defendedAlfa.isBesieged, false);
        expect(defendedAlfa.activeSiege, isNull);
      },
    );

    test(
      'generates hardcore iron contracts and manages accepted & completed states',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22);

        final snapshot = service.build(
          routes: <GpsRoute>[
            _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          ],
          scopeLabel: 'Running',
          referenceDate: now,
          acceptedContractIds: {'contract_apex_lockdown'},
          completedContractIds: {'contract_night_phantom'},
        );

        expect(snapshot.contracts.length, 4);
        expect(snapshot.acceptedContractsCount, 1);

        final apexContract = snapshot.contracts.firstWhere(
          (c) => c.id == 'contract_apex_lockdown',
        );
        expect(apexContract.isAccepted, true);
        expect(apexContract.isCompleted, false);
        expect(apexContract.multiplier, 3.5);

        final nightContract = snapshot.contracts.firstWhere(
          (c) => c.id == 'contract_night_phantom',
        );
        expect(nightContract.isCompleted, true);
      },
    );

    test(
      'generates multi-phase titan bosses with phase tracking and health percentages',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22);

        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshot.titanBosses.length, 4);

        final titanAlfa = snapshot.titanBosses.firstWhere(
          (b) => b.id == 'titan_alfa',
        );
        expect(titanAlfa.phases.length, 3);
        expect(titanAlfa.isDefeated, false);
        expect(titanAlfa.bossHealthPercent, greaterThan(0.0));
        expect(titanAlfa.currentPhaseIndex, 1);

        final defeatedSnapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          referenceDate: now,
          defeatedTitanBossIds: {'titan_alfa'},
        );

        final defeatedAlfa = defeatedSnapshot.titanBosses.firstWhere(
          (b) => b.id == 'titan_alfa',
        );
        expect(defeatedAlfa.isDefeated, true);
        expect(defeatedAlfa.bossHealthPercent, 0.0);
      },
    );

    test(
      'generates kinetic fuel battery with offline decay and overcharge tracking',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22, 10, 0);

        final snapshotNoRecent = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshotNoRecent.battery.maxFuel, 100.0);
        expect(snapshotNoRecent.battery.fuelPercentage, 0);
        expect(snapshotNoRecent.battery.decayHoursRemaining, 0.0);
        expect(snapshotNoRecent.battery.isDecayed, true);

        final activeRoute = _loopRoute(
          'fresh_run',
          now.subtract(const Duration(hours: 2)),
          50.0755,
          14.4378,
        );
        final snapshotActive = service.build(
          routes: [activeRoute],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshotActive.battery.fuelPercentage, greaterThan(0));
        expect(snapshotActive.battery.decayHoursRemaining, 46.0);
        expect(snapshotActive.battery.isDecayed, false);
      },
    );

    test(
      'generates deterministic offline daily patrols and tracks completion',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22, 8, 30); // morning

        final morningRoute = _longRoute(
          'morning_patrol_run',
          now.subtract(const Duration(minutes: 40)),
          50.0755,
          14.4378,
        );

        final snapshot = service.build(
          routes: [morningRoute],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshot.dailyPatrols.length, 4);
        final morningPatrol = snapshot.dailyPatrols.firstWhere(
          (p) => p.category == 'morning',
        );
        expect(morningPatrol.isCompleted, true);
        expect(morningPatrol.targetValue, 2.0);
        expect(morningPatrol.nanoCrystalsReward, greaterThan(0));
      },
    );

    test(
      'generates simulated offline local runners and computes lead deltas',
      () {
        final service = MapConquestSeasonService();
        final now = DateTime(2026, 5, 22);

        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          referenceDate: now,
        );

        expect(snapshot.localRivals.length, 3);
        final flash = snapshot.localRivals.firstWhere(
          (r) => r.callsign.contains('Blesk'),
        );
        expect(flash.name, contains('Viktor'));
        expect(flash.weeklyKm, 28.5);
        expect(flash.trashTalkPrompt.isNotEmpty, true);
      },
    );

    test(
      'processes offline workout into conquest debrief report with fuel and rewards',
      () async {
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 6.5,
          durationSeconds: 1800,
          elevationGainM: 120.0,
          workoutTimestamp: DateTime(2026, 5, 22, 7, 30),
        );

        expect(debrief.distanceKm, 6.5);
        expect(debrief.kineticFuelHarvested, greaterThan(50));
        expect(debrief.nanoCrystalsEarned, greaterThan(100));
        expect(debrief.warChestChargeGained, greaterThan(10));
        expect(debrief.titanBossDamageDealt, greaterThan(0));
        expect(debrief.titanBossDefeated, true);
        expect(debrief.completedPatrolTitles.isNotEmpty, true);
        expect(debrief.rivalLeadOvertakes.isNotEmpty, true);
        expect(debrief.unlockedMilestoneTitles.isNotEmpty, true);
      },
    );

    test(
      'constructs, upgrades and demolishes hex tactical buildings offline',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 2000,
        });

        final built = await MapConquestSeasonService.buildOrUpgradeHexBuilding(
          'hex_alpha_1',
          ConquestBuildingType.naniteHarvester,
        );
        expect(built, true);

        final buildingLvl1 = await MapConquestSeasonService.getBuildingForHex(
          'hex_alpha_1',
        );
        expect(buildingLvl1, isNotNull);
        expect(buildingLvl1!.level, 1);
        expect(buildingLvl1.type, ConquestBuildingType.naniteHarvester);

        // Upgrade to level 2
        final upgradedLvl2 =
            await MapConquestSeasonService.buildOrUpgradeHexBuilding(
              'hex_alpha_1',
              ConquestBuildingType.naniteHarvester,
            );
        expect(upgradedLvl2, true);
        final buildingLvl2 = await MapConquestSeasonService.getBuildingForHex(
          'hex_alpha_1',
        );
        expect(buildingLvl2!.level, 2);

        // Upgrade to level 3
        final upgradedLvl3 =
            await MapConquestSeasonService.buildOrUpgradeHexBuilding(
              'hex_alpha_1',
              ConquestBuildingType.naniteHarvester,
            );
        expect(upgradedLvl3, true);
        final buildingLvl3 = await MapConquestSeasonService.getBuildingForHex(
          'hex_alpha_1',
        );
        expect(buildingLvl3!.level, 3);
        expect(buildingLvl3.isMaxLevel, true);

        // Attempt upgrade beyond level 3 should fail
        final overUpgrade =
            await MapConquestSeasonService.buildOrUpgradeHexBuilding(
              'hex_alpha_1',
              ConquestBuildingType.naniteHarvester,
            );
        expect(overUpgrade, false);

        // Demolish building
        final demolished = await MapConquestSeasonService.demolishHexBuilding(
          'hex_alpha_1',
        );
        expect(demolished, true);
        final buildingAfterDemolish =
            await MapConquestSeasonService.getBuildingForHex('hex_alpha_1');
        expect(buildingAfterDemolish, isNull);
      },
    );

    test(
      'loads deterministic district anomalies and handles claim status',
      () async {
        SharedPreferences.setMockInitialValues({});

        final anomalies = await MapConquestSeasonService.getDistrictAnomalies();
        expect(anomalies.length, greaterThanOrEqualTo(4));

        final firstAnomaly = anomalies.first;
        expect(firstAnomaly.isDiscovered, false);

        final claimed = await MapConquestSeasonService.claimAnomaly(
          firstAnomaly.id,
        );
        expect(claimed, isNotNull);

        final anomaliesAfterClaim =
            await MapConquestSeasonService.getDistrictAnomalies();
        final claimedAnomaly = anomaliesAfterClaim.firstWhere(
          (a) => a.id == firstAnomaly.id,
        );
        expect(claimedAnomaly.isDiscovered, true);
      },
    );

    test(
      'tracks frontline sectors and executes tactical frontline breach',
      () async {
        SharedPreferences.setMockInitialValues({});

        final sectors = await MapConquestSeasonService.getFrontlineSectors();
        expect(sectors.length, greaterThanOrEqualTo(2));

        final contestedSector = sectors.first;
        expect(contestedSector.rivalPressure, greaterThan(0));

        final breached = await MapConquestSeasonService.recordFrontlineBreach(
          contestedSector.sectorId,
        );
        expect(breached, isNotNull);

        final sectorsAfter =
            await MapConquestSeasonService.getFrontlineSectors();
        final updatedSector = sectorsAfter.firstWhere(
          (s) => s.sectorId == contestedSector.sectorId,
        );
        expect(updatedSector.isBreached, true);
        expect(
          updatedSector.rivalPressure,
          lessThan(contestedSector.rivalPressure),
        );
      },
    );

    test(
      'processOfflineWorkout detects spatial anomalies and computes harvester bonus',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 1000,
        });

        // Construct a Harvester
        await MapConquestSeasonService.buildOrUpgradeHexBuilding(
          'hex_mine_1',
          ConquestBuildingType.naniteHarvester,
        );

        final anomalies = await MapConquestSeasonService.getDistrictAnomalies();
        final targetAnomaly = anomalies.first;

        // Create route points that pass directly through the anomaly coordinates
        final routePoints = <ll.LatLng>[
          ll.LatLng(targetAnomaly.latitude - 0.0001, targetAnomaly.longitude),
          ll.LatLng(targetAnomaly.latitude, targetAnomaly.longitude),
          ll.LatLng(targetAnomaly.latitude + 0.0001, targetAnomaly.longitude),
        ];

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.2,
          durationSeconds: 1500, // fast pace: 4:48/km
          elevationGainM: 50.0,
          workoutTimestamp: DateTime(2026, 5, 22, 10, 0),
          routePoints: routePoints,
        );

        expect(debrief.distanceKm, 5.2);
        expect(debrief.bonusHarvesterCrystals, greaterThan(0));
        expect(debrief.frontlineBreached, true);
        expect(debrief.discoveredAnomalies.length, greaterThanOrEqualTo(1));
        expect(
          debrief.discoveredAnomalies.first,
          contains(targetAnomaly.title),
        );
      },
    );

    test(
      'starts, verifies and cancels offline ghost duel against an AI rival',
      () async {
        SharedPreferences.setMockInitialValues({});
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
        );

        final rival = snapshot.localRivals.first;
        expect(rival.targetPace, contains(':'));

        final started = await MapConquestSeasonService.startGhostDuel(
          rival: rival,
          targetDistanceKm: 5.0,
        );
        expect(started, true);

        final active = await MapConquestSeasonService.getActiveGhostDuel();
        expect(active, isNotNull);
        expect(active!.rivalId, rival.id);
        expect(active.rivalName, rival.name);
        expect(active.targetDistanceKm, 5.0);
        expect(active.crystalReward, 300);
        expect(active.formattedPaceTarget, isNotEmpty);

        // Snapshot receives active ghost duel
        final snapWithDuel = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          activeGhostDuel: active,
        );
        expect(snapWithDuel.activeGhostDuel, isNotNull);
        expect(snapWithDuel.activeGhostDuel!.rivalId, rival.id);

        // Cancel duel
        await MapConquestSeasonService.cancelGhostDuel();
        final afterCancel = await MapConquestSeasonService.getActiveGhostDuel();
        expect(afterCancel, isNull);
      },
    );

    test(
      'resolves winning ghost duel during workout and credits crystals',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 100,
        });
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
        );
        final rival =
            snapshot.localRivals.first; // Viktor Blesk: 4:45/km = 4.75 min/km

        await MapConquestSeasonService.startGhostDuel(
          rival: rival,
          targetDistanceKm: 5.0,
        );

        // Run 5.5 km at 4:00/km (1320 seconds) -> Much faster than 4:45/km!
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.5,
          durationSeconds: 1320,
          workoutTimestamp: DateTime(2026, 5, 22, 17, 0),
        );

        expect(debrief.resolvedGhostDuel, isNotNull);
        final resolved = debrief.resolvedGhostDuel!;
        expect(resolved.isWon, true);
        expect(resolved.timeDeltaSeconds, lessThan(0)); // Negative = faster!
        expect(
          resolved.playerAvgPaceMinKm,
          lessThan(resolved.rivalTargetPaceMinKm),
        );
        expect(debrief.celebratoryMessage, contains('Blesk'));

        // Active duel should be cleared
        final active = await MapConquestSeasonService.getActiveGhostDuel();
        expect(active, isNull);

        // Completed history should contain this victory
        final completed =
            await MapConquestSeasonService.getCompletedGhostDuels();
        expect(completed.length, 1);
        expect(completed.first.isWon, true);

        // Crystals increased by reward (300) + base crystals
        final currentCrystals =
            await MapConquestSeasonService.getNanoCrystals();
        expect(currentCrystals, greaterThan(400));
      },
    );

    test(
      'resolves losing ghost duel when athlete runs slower than target pace',
      () async {
        SharedPreferences.setMockInitialValues({});
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
        );
        final rival = snapshot.localRivals.first; // 4:45/km

        await MapConquestSeasonService.startGhostDuel(
          rival: rival,
          targetDistanceKm: 3.0,
        );

        // Run 3.2 km at 6:00/km (1152 seconds) -> Slower than 4:45/km!
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.2,
          durationSeconds: 1152,
          workoutTimestamp: DateTime(2026, 5, 22, 18, 0),
        );

        expect(debrief.resolvedGhostDuel, isNotNull);
        final resolved = debrief.resolvedGhostDuel!;
        expect(resolved.isWon, false);
        expect(resolved.timeDeltaSeconds, greaterThan(0)); // Positive = slower!
        expect(
          resolved.playerAvgPaceMinKm,
          greaterThan(resolved.rivalTargetPaceMinKm),
        );

        // Active duel is removed, logged to completed history
        expect(await MapConquestSeasonService.getActiveGhostDuel(), isNull);
        final completed =
            await MapConquestSeasonService.getCompletedGhostDuels();
        expect(completed.length, 1);
        expect(completed.first.isWon, false);
      },
    );

    test(
      'generates speed traps and crowns player champion when beating record',
      () async {
        SharedPreferences.setMockInitialValues({});
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
        );

        expect(snapshot.speedTraps.length, 3);
        final sprintTrap = snapshot.speedTraps.first;
        expect(sprintTrap.name, contains('Blesk'));
        expect(sprintTrap.segmentLengthMeters, 400);
        expect(sprintTrap.isPlayerCrownChampion, false);

        // Athlete runs 1.0 km at 3:15/km pace (195s) -> 400m takes 78s, beating AI record of 84s!
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 1.0,
          durationSeconds: 195,
          avgPaceMinKm: 3.25,
        );

        expect(debrief.speedTrapsBeaten, isNotEmpty);
        expect(debrief.speedTrapsBeaten.first, contains('Blesk'));

        final updatedTraps = await MapConquestSeasonService.getSpeedTraps();
        final updatedSprint = updatedTraps.firstWhere(
          (t) => t.id == sprintTrap.id,
        );
        expect(updatedSprint.isPlayerCrownChampion, true);
        expect(
          updatedSprint.playerBestTimeSeconds,
          lessThan(updatedSprint.aiRecordTimeSeconds),
        );
      },
    );

    test(
      'repels emergency incursion via hard offline workout and awards crystal bounty',
      () async {
        SharedPreferences.setMockInitialValues({});
        final incursions =
            await MapConquestSeasonService.getEmergencyIncursions();
        expect(incursions.length, 2);
        final alpha = incursions.first;
        expect(alpha.isRepelled, false);
        expect(alpha.requiredDistanceKm, 3.0);

        // Athlete runs 3.5 km workout -> repels alpha incursion!
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.5,
          durationSeconds: 1200,
        );

        expect(debrief.incursionsRepelled, contains(alpha.title));
        expect(
          debrief.crystalsEarned,
          greaterThanOrEqualTo(alpha.crystalBounty),
        );

        final updated = await MapConquestSeasonService.getEmergencyIncursions();
        final updatedAlpha = updated.firstWhere(
          (i) => i.incursionId == alpha.incursionId,
        );
        expect(updatedAlpha.isRepelled, true);
      },
    );

    test(
      'connects captured cells with laser energy corridor links and grants bonus fuel',
      () async {
        SharedPreferences.setMockInitialValues({});
        final service = MapConquestSeasonService();
        final routes = [
          _loopRoute('r1', DateTime(2026, 5, 20), 50.0755, 14.4378),
          _loopRoute('r2', DateTime(2026, 5, 21), 50.0785, 14.4418),
        ];
        final snapshot = service.build(
          routes: routes,
          scopeLabel: 'Running territory',
          referenceDate: DateTime(2026, 5, 22),
        );

        expect(snapshot.powerGridLinks, isNotEmpty);
        expect(snapshot.powerGridLinks.first.isActive, true);
        expect(snapshot.powerGridLinks.first.synergyMultiplier, 1.5);

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 4.0,
          durationSeconds: 1300,
        );
        expect(debrief.corridorBonusFuel, greaterThan(0));
      },
    );

    test(
      'evaluates District Governor decay countdown and quells coup d\'État on 2.5+ km run',
      () async {
        SharedPreferences.setMockInitialValues({});
        final refDate = DateTime(2026, 5, 22, 12, 0);

        // 1. Initial Governor Status
        final initialGov = await MapConquestSeasonService.getDistrictGovernor(
          null,
          refDate,
        );
        expect(initialGov.isGovernor, true);
        expect(initialGov.hoursUntilCoup, 48.0);
        expect(initialGov.isUnderThreat, false);
        expect(initialGov.hasCoupOccurred, false);
        expect(initialGov.formattedCoupCountdown, contains('48h'));

        // 2. Fast forward 30 hours without physical workout -> Threat should activate!
        final simulatedThreatDate = refDate.add(const Duration(hours: 30));
        final threatenedGov =
            await MapConquestSeasonService.getDistrictGovernor(
              null,
              simulatedThreatDate,
            );
        expect(threatenedGov.hoursUntilCoup, closeTo(18.0, 0.5));
        expect(threatenedGov.isUnderThreat, true);
        expect(threatenedGov.hasCoupOccurred, false);
        expect(threatenedGov.formattedCoupCountdown, contains('18h'));

        // 3. Fast forward 50 hours -> Coup should occur!
        final simulatedCoupDate = refDate.add(const Duration(hours: 50));
        final coupedGov = await MapConquestSeasonService.getDistrictGovernor(
          null,
          simulatedCoupDate,
        );
        expect(coupedGov.hoursUntilCoup, 0.0);
        expect(coupedGov.hasCoupOccurred, true);
        expect(coupedGov.formattedCoupCountdown, contains('PUČ PROBÍHÁ'));

        // 4. Athlete executes a 3.0 km workout to quell the coup and restore district order!
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.0,
          durationSeconds: 960,
          workoutTimestamp: simulatedCoupDate,
        );

        expect(debrief.coupSuppressed, true);
        expect(debrief.celebratoryMessage, contains('PUČ POTLAČEN'));

        // 5. Verify Governor sovereignty is fully restored to 48 hours
        final restoredGov = await MapConquestSeasonService.getDistrictGovernor(
          null,
          simulatedCoupDate,
        );
        expect(restoredGov.isGovernor, true);
        expect(restoredGov.hoursUntilCoup, 48.0);
        expect(restoredGov.isUnderThreat, false);
      },
    );

    test('serializes and deserializes ConquestDistrictGovernor correctly', () {
      final now = DateTime(2026, 5, 20, 14, 30);
      final gov = ConquestDistrictGovernor(
        districtName: 'Jižní Sektor',
        isGovernor: true,
        governorRankTitle: 'Nejvyšší Protektor',
        hoursUntilCoup: 12.5,
        coupThreatenedRivalName: 'Rudý Úsvit',
        requiredWorkoutKmToQuell: 3.0,
        dailyYieldNanocrystals: 150,
        lastSuppressedDate: now,
      );

      final json = gov.toJson();
      final parsed = ConquestDistrictGovernor.fromJson(json);

      expect(parsed.districtName, 'Jižní Sektor');
      expect(parsed.isGovernor, true);
      expect(parsed.governorRankTitle, 'Nejvyšší Protektor');
      expect(parsed.hoursUntilCoup, 12.5);
      expect(parsed.isUnderThreat, true);
      expect(parsed.hasCoupOccurred, false);
      expect(parsed.coupThreatenedRivalName, 'Rudý Úsvit');
      expect(parsed.requiredWorkoutKmToQuell, 3.0);
      expect(parsed.dailyYieldNanocrystals, 150);
      expect(parsed.lastSuppressedDate, now);
      expect(parsed.formattedCoupCountdown, '12h 30m do převratu');
    });

    test(
      'crafts, activates, and consumes Nanite Boosters with physical workout fuel multiplication',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 500,
          'conquest_nanite_boosters_v1': jsonEncode([
            const ConquestNaniteBooster(
              id: 'booster_custom_1',
              type: 'kinetic_overdrive',
              title: 'Kinetický Overdrive (2× Palivo)',
              description: 'Zdvojnásobí kinetické palivo.',
              iconEmoji: '⚡',
              crystalCost: 180,
              isActive: false,
              durationWorkouts: 1,
            ).toJson(),
          ]),
        });

        // 1. Initial booster in inventory
        var boosters = await MapConquestSeasonService.getNaniteBoosters();
        expect(boosters.length, 1);
        expect(boosters.first.isActive, false);

        // 2. Craft another booster
        final crafted = await MapConquestSeasonService.craftNaniteBooster(
          'radar_amplifier',
        );
        expect(crafted, isNotNull);
        expect(crafted!.type, 'radar_amplifier');
        expect(crafted.crystalCost, 200);

        // Verify crystals spent: 500 - 200 = 300
        final balance = await MapConquestSeasonService.getNanoCrystals();
        expect(balance, 300);

        boosters = await MapConquestSeasonService.getNaniteBoosters();
        expect(boosters.length, 2);

        // Attempt to craft when balance is too low
        final failedCraft = await MapConquestSeasonService.craftNaniteBooster(
          'governor_diplomacy',
        ); // 250 cost, but balance is 300 -> should succeed
        expect(failedCraft, isNotNull);
        final newBalance = await MapConquestSeasonService.getNanoCrystals();
        expect(newBalance, 50);

        // Now 50 is too low for 180 cost
        final trulyFailed = await MapConquestSeasonService.craftNaniteBooster(
          'kinetic_overdrive',
        );
        expect(trulyFailed, isNull);

        // 3. Activate the kinetic_overdrive booster
        final activated = await MapConquestSeasonService.activateNaniteBooster(
          'booster_custom_1',
        );
        expect(activated, true);

        boosters = await MapConquestSeasonService.getNaniteBoosters();
        final activeOne = boosters.firstWhere(
          (b) => b.id == 'booster_custom_1',
        );
        expect(activeOne.isActive, true);

        // 4. Process an offline workout and verify fuel is multiplied and booster is consumed
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.0,
          durationSeconds: 1500, // 5:00 min/km
          elevationGainM: 20.0,
          workoutTimestamp: DateTime(2026, 6, 1, 9, 30),
        );

        expect(
          debrief.consumedBoosterTitles,
          contains('Kinetický Overdrive (2× Palivo)'),
        );
        expect(
          debrief.kineticFuelHarvested,
          greaterThanOrEqualTo(80),
        ); // 2x multiplied fuel

        // Booster should be consumed (removed because duration was 1)
        final boostersAfterWorkout =
            await MapConquestSeasonService.getNaniteBoosters();
        expect(
          boostersAfterWorkout.any((b) => b.id == 'booster_custom_1'),
          false,
        );
      },
    );

    test(
      'tracks and progresses Biome Mastery based on physical workout metrics',
      () async {
        SharedPreferences.setMockInitialValues({});

        // 1. Load initial default biome masteries
        final masteries = await MapConquestSeasonService.getBiomeMasteries();
        expect(masteries.length, 4);
        expect(masteries.any((m) => m.biomeName.contains('Urban')), true);
        expect(masteries.any((m) => m.biomeName.contains('Výškový')), true);
        expect(masteries.any((m) => m.biomeName.contains('Park')), true);
        expect(masteries.any((m) => m.biomeName.contains('Říční')), true);

        final initialElevBiome = masteries.firstWhere(
          (m) => m.biomeName.contains('Výškový'),
        );
        final initialElevKm = initialElevBiome.loggedKm;

        // 2. Process a hill workout (elevationGainM >= 50m)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 6.0,
          durationSeconds: 2100, // 5:50 min/km
          elevationGainM: 75.0,
          workoutTimestamp: DateTime(2026, 6, 1, 10, 0),
        );

        expect(debrief.advancedBiomeTitles.isNotEmpty, true);
        expect(
          debrief.advancedBiomeTitles.any((t) => t.contains('Výškový Hřeben')),
          true,
        );

        // Verify that Výškový biome logged km increased by 6.0 km
        final updatedMasteries =
            await MapConquestSeasonService.getBiomeMasteries();
        final updatedElevBiome = updatedMasteries.firstWhere(
          (m) => m.biomeName.contains('Výškový'),
        );
        expect(updatedElevBiome.loggedKm, closeTo(initialElevKm + 6.0, 0.01));
      },
    );

    test(
      'serializes and deserializes ConquestNaniteBooster and ConquestBiomeMastery accurately',
      () {
        final now = DateTime(2026, 6, 1, 12, 0);
        final booster = ConquestNaniteBooster(
          id: 'b_test_1',
          type: 'kinetic_overdrive',
          title: 'Overdrive',
          description: 'Double kinetic fuel',
          iconEmoji: '⚡',
          crystalCost: 180,
          isActive: true,
          durationWorkouts: 2,
          activatedAt: now,
        );

        final boosterJson = booster.toJson();
        final parsedBooster = ConquestNaniteBooster.fromJson(boosterJson);
        expect(parsedBooster.id, 'b_test_1');
        expect(parsedBooster.type, 'kinetic_overdrive');
        expect(parsedBooster.title, 'Overdrive');
        expect(parsedBooster.crystalCost, 180);
        expect(parsedBooster.isActive, true);
        expect(parsedBooster.durationWorkouts, 2);
        expect(parsedBooster.activatedAt, now);

        final mastery = ConquestBiomeMastery(
          biomeName: 'Urban Speedway & Koridory',
          iconEmoji: '🏙️',
          loggedKm: 25.5,
          level: 2,
          activePerk: '+15% dividendy',
          nextLevelKm: 40.0,
        );

        final masteryJson = mastery.toJson();
        final parsedMastery = ConquestBiomeMastery.fromJson(masteryJson);
        expect(parsedMastery.biomeName, 'Urban Speedway & Koridory');
        expect(parsedMastery.iconEmoji, '🏙️');
        expect(parsedMastery.loggedKm, 25.5);
        expect(parsedMastery.level, 2);
        expect(parsedMastery.activePerk, '+15% dividendy');
        expect(parsedMastery.nextLevelKm, 40.0);
        expect(parsedMastery.levelTitle, 'Strážce biomu (II)');
        expect(parsedMastery.progress, closeTo(25.5 / 40.0, 0.001));
      },
    );

    test(
      'verifies snapshot fields for nanite boosters and biome masteries',
      () {
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          naniteBoosters: [
            const ConquestNaniteBooster(
              id: 'b1',
              type: 'kinetic_overdrive',
              title: 'Overdrive',
              description: 'Double fuel',
              iconEmoji: '⚡',
              crystalCost: 180,
              isActive: true,
            ),
            const ConquestNaniteBooster(
              id: 'b2',
              type: 'radar_amplifier',
              title: 'Radar',
              description: 'Amplifier',
              iconEmoji: '📡',
              crystalCost: 200,
              isActive: false,
            ),
          ],
          biomeMasteries: [
            const ConquestBiomeMastery(
              biomeName: 'Urban',
              iconEmoji: '🏙️',
              loggedKm: 15.0,
              level: 2,
              activePerk: 'Perk 1',
            ),
            const ConquestBiomeMastery(
              biomeName: 'Trail',
              iconEmoji: '🌲',
              loggedKm: 5.0,
              level: 1,
              activePerk: 'Perk 2',
            ),
          ],
        );

        expect(snapshot.naniteBoosters.length, 2);
        expect(snapshot.activeBoostersCount, 1);
        expect(snapshot.biomeMasteries.length, 2);
        expect(snapshot.totalBiomeMasteryLevel, 3); // 2 + 1 = 3
      },
    );

    test(
      'serializes and deserializes ConquestPatrolDrone and verifies getters',
      () {
        const drone = ConquestPatrolDrone(
          id: 'drone_test',
          name: 'Test Dron',
          callsign: 'TST-01',
          assignedSectorId: 'alfa',
          assignedSectorName: 'Sektor Alfa',
          role: 'recon',
          iconEmoji: '🦅',
          flightBatteryHours: 10.0,
          maxBatteryHours: 48.0,
          isAirborne: true,
          isEmergencyLanded: false,
          dailyYieldCrystals: 45,
          dronePerkDescription: 'Radar perk',
        );

        expect(drone.isLowBattery, true);
        expect(drone.isEmergencyLanded, false);
        expect(drone.batteryRatio, closeTo(10.0 / 48.0, 0.001));
        expect(drone.formattedStatus, contains('Kritický stav baterie'));

        final json = drone.toJson();
        final parsed = ConquestPatrolDrone.fromJson(json);
        expect(parsed.id, 'drone_test');
        expect(parsed.name, 'Test Dron');
        expect(parsed.callsign, 'TST-01');
        expect(parsed.assignedSectorId, 'alfa');
        expect(parsed.role, 'recon');
        expect(parsed.flightBatteryHours, 10.0);
        expect(parsed.dailyYieldCrystals, 45);

        final landed = drone.copyWith(
          flightBatteryHours: 0.0,
          isAirborne: false,
          isEmergencyLanded: true,
        );
        expect(landed.formattedStatus, contains('Nouzové přistání'));
        expect(landed.isLowBattery, false);
        expect(landed.isEmergencyLanded, true);
      },
    );

    test('gets, saves, redeploys, and reboots patrol drones offline', () async {
      SharedPreferences.setMockInitialValues({});
      final initialDrones = await MapConquestSeasonService.getPatrolDrones();
      expect(initialDrones.length, 3);
      expect(initialDrones.first.id, 'drone_sokol_1');
      expect(initialDrones.first.assignedSectorId, 'alfa');

      // Redeploy drone
      final redeployed = await MapConquestSeasonService.redeployDrone(
        'drone_sokol_1',
        'delta',
        'Jihovýchod (Sektor Delta)',
      );
      expect(redeployed, isNotNull);
      expect(redeployed!.assignedSectorId, 'delta');
      expect(redeployed.assignedSectorName, 'Jihovýchod (Sektor Delta)');

      // Verify persistence
      final refreshed = await MapConquestSeasonService.getPatrolDrones();
      final sokol = refreshed.firstWhere((d) => d.id == 'drone_sokol_1');
      expect(sokol.assignedSectorId, 'delta');

      // Reboot or recharge drone
      final recharged = await MapConquestSeasonService.rebootOrRechargeDrone(
        'drone_sokol_1',
      );
      expect(recharged, isNotNull);
      expect(recharged!.flightBatteryHours, 48.0);
      expect(recharged.isAirborne, true);
      expect(recharged.isEmergencyLanded, false);
    });

    test(
      'charges drone batteries and reboots emergency landed drones on physical workout',
      () async {
        final landedDrone = const ConquestPatrolDrone(
          id: 'drone_sokol_1',
          name: 'Dron Sokol-1',
          callsign: 'SKL-01',
          assignedSectorId: 'alfa',
          assignedSectorName: 'Sektor Alfa',
          flightBatteryHours: 0.0,
          maxBatteryHours: 48.0,
          isAirborne: false,
          isEmergencyLanded: true,
          dailyYieldCrystals: 50,
          dronePerkDescription: 'Radar perk',
        );

        SharedPreferences.setMockInitialValues({
          'conquest_patrol_drones_v1': jsonEncode([landedDrone.toJson()]),
          'conquest_nano_crystals_v1': 100,
        });

        // 3.0 km workout (> 2.0 km requirement to reboot emergency landed drone)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.0,
          durationSeconds: 1000,
          elevationGainM: 10.0,
        );

        expect(debrief.droneMaintenanceTitles.isNotEmpty, true);
        expect(debrief.droneMaintenanceTitles.first, contains('zrestartován'));
        expect(debrief.crystalsEarned, greaterThanOrEqualTo(50));

        final dronesAfter = await MapConquestSeasonService.getPatrolDrones();
        final updatedSokol = dronesAfter.firstWhere(
          (d) => d.id == 'drone_sokol_1',
        );
        expect(updatedSokol.isAirborne, true);
        expect(updatedSokol.isEmergencyLanded, false);
        expect(updatedSokol.flightBatteryHours, greaterThan(0.0));
      },
    );

    test(
      'verifies snapshot getters for active airborne and emergency landed drones',
      () {
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          patrolDrones: [
            const ConquestPatrolDrone(
              id: 'd1',
              name: 'Dron 1',
              callsign: 'D1',
              assignedSectorId: 'alfa',
              assignedSectorName: 'Alfa',
              flightBatteryHours: 20.0,
              isAirborne: true,
              isEmergencyLanded: false,
              dronePerkDescription: '',
            ),
            const ConquestPatrolDrone(
              id: 'd2',
              name: 'Dron 2',
              callsign: 'D2',
              assignedSectorId: 'beta',
              assignedSectorName: 'Beta',
              flightBatteryHours: 0.0,
              isAirborne: false,
              isEmergencyLanded: true,
              dronePerkDescription: '',
            ),
          ],
        );

        expect(snapshot.patrolDrones.length, 2);
        expect(snapshot.activeAirborneDronesCount, 1);
        expect(snapshot.emergencyLandedDronesCount, 1);
      },
    );

    test('serializes and deserializes ConquestExpedition correctly', () {
      const expedition = ConquestExpedition(
        id: 'exp_test',
        title: 'Testovací Expedice',
        description: 'Testovací popis',
        category: 'elevation',
        iconEmoji: '🏔️',
        requiredDistanceKm: 12.0,
        requiredElevationMeters: 250.0,
        maxPaceMinKm: 5.0,
        timeWindow: 'dawn',
        currentDistanceKm: 6.0,
        currentElevationMeters: 125.0,
        isCompleted: false,
        isClaimed: false,
        rewardCrystals: 600,
        rewardVaultTitle: 'Relikviář Hor',
        unlockedPerkDescription: '+15% bonus do kopce',
      );

      final json = expedition.toJson();
      final fromJson = ConquestExpedition.fromJson(json);

      expect(fromJson.id, 'exp_test');
      expect(fromJson.title, 'Testovací Expedice');
      expect(fromJson.category, 'elevation');
      expect(fromJson.iconEmoji, '🏔️');
      expect(fromJson.requiredDistanceKm, 12.0);
      expect(fromJson.requiredElevationMeters, 250.0);
      expect(fromJson.maxPaceMinKm, 5.0);
      expect(fromJson.timeWindow, 'dawn');
      expect(fromJson.currentDistanceKm, 6.0);
      expect(fromJson.currentElevationMeters, 125.0);
      expect(fromJson.isCompleted, false);
      expect(fromJson.isClaimed, false);
      expect(fromJson.rewardCrystals, 600);
      expect(fromJson.rewardVaultTitle, 'Relikviář Hor');
      expect(fromJson.unlockedPerkDescription, '+15% bonus do kopce');
      expect(fromJson.progressRatio, 0.5);
      expect(fromJson.formattedRequirement, contains('250m'));
    });

    test(
      'retrieves default expeditions and allows claiming completed vault reward',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 100,
          'conquest_war_chest_charge_v1': 20,
        });

        final expeditions = await MapConquestSeasonService.getExpeditions();
        expect(expeditions.length, 4);
        final alpine = expeditions.firstWhere(
          (e) => e.id == 'expedition_alpine_summit',
        );
        expect(alpine.requiredElevationMeters, 100.0);
        expect(alpine.isCompleted, false);
        expect(alpine.isClaimed, false);

        // Cannot claim incomplete expedition
        final claimIncomplete =
            await MapConquestSeasonService.claimExpeditionReward(
              'expedition_alpine_summit',
            );
        expect(claimIncomplete?.isClaimed, false);

        // Complete it manually and save
        final completedList = expeditions.map((e) {
          if (e.id == 'expedition_alpine_summit') {
            return e.copyWith(currentElevationMeters: 150.0, isCompleted: true);
          }
          return e;
        }).toList();
        await MapConquestSeasonService.saveExpeditions(completedList);

        // Claim reward
        final claimed = await MapConquestSeasonService.claimExpeditionReward(
          'expedition_alpine_summit',
        );
        expect(claimed, isNotNull);
        expect(claimed!.isClaimed, true);

        // Verify crystals and war chest updated
        final updatedExpeditions =
            await MapConquestSeasonService.getExpeditions();
        final claimedStored = updatedExpeditions.firstWhere(
          (e) => e.id == 'expedition_alpine_summit',
        );
        expect(claimedStored.isClaimed, true);

        final crystals = await MapConquestSeasonService.getNanoCrystals();
        expect(crystals, 100 + claimedStored.rewardCrystals);
      },
    );

    test(
      'progresses physical workout expeditions (elevation, endurance, speed, dawn) in debrief',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 50,
        });

        // 1. Workout with high elevation (120m, 6km) should complete alpine summit (req 100m, 5km)
        final debriefAlpine =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 6.0,
              durationSeconds: 2100,
              elevationGainM: 120.0,
              workoutTimestamp: DateTime(2026, 6, 15, 14, 0),
            );
        expect(
          debriefAlpine.completedExpeditionTitles,
          contains(contains('Alpský')),
        );

        final expeditionsAfterAlpine =
            await MapConquestSeasonService.getExpeditions();
        final alpine = expeditionsAfterAlpine.firstWhere(
          (e) => e.id == 'expedition_alpine_summit',
        );
        expect(alpine.isCompleted, true);
        expect(alpine.currentElevationMeters, greaterThanOrEqualTo(100.0));

        // 2. Fast 5K workout (pace ~4:20/km < 4:36) should complete Sub-23 Corridor
        final debriefSpeed =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 5.2,
              durationSeconds: 1350, // ~4:19 min/km
              elevationGainM: 10.0,
              workoutTimestamp: DateTime(2026, 6, 16, 18, 0),
            );
        expect(
          debriefSpeed.completedExpeditionTitles,
          contains(contains('Sub-23')),
        );

        final expeditionsAfterSpeed =
            await MapConquestSeasonService.getExpeditions();
        final speed = expeditionsAfterSpeed.firstWhere(
          (e) => e.id == 'expedition_sub23_corridor',
        );
        expect(speed.isCompleted, true);

        // 3. Early morning dawn run (7:15 AM, 6.0 km) completes Dawn Sweep
        final debriefDawn =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 6.0,
              durationSeconds: 2100,
              elevationGainM: 20.0,
              workoutTimestamp: DateTime(2026, 6, 17, 7, 15),
            );
        expect(
          debriefDawn.completedExpeditionTitles,
          contains(contains('Úsvitový')),
        );

        final expeditionsAfterDawn =
            await MapConquestSeasonService.getExpeditions();
        final dawn = expeditionsAfterDawn.firstWhere(
          (e) => e.id == 'expedition_dawn_sweep',
        );
        expect(dawn.isCompleted, true);

        // Snapshot calculation integration
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          expeditions: expeditionsAfterDawn,
        );
        expect(snapshot.completedExpeditionsCount, 3);
        expect(snapshot.unclaimedExpeditionsCount, 3);
      },
    );

    test('ConquestWarBanner model properties, copyWith and JSON roundtrip', () {
      final banner = ConquestWarBanner(
        id: 'banner_test_01',
        sectorId: 'sector_central',
        sectorName: 'Centrální Bašta',
        bannerType: 'resilience',
        title: 'Standart Vytrvalosti',
        sigilEmoji: '🛡️',
        level: 2,
        defenseMultiplier: 1.35,
        yieldBonusMultiplier: 1.30,
        motto: 'Kdo vytrvá, ten zvítězí',
        plantedAt: DateTime(2026, 6, 1),
        requiredKmToUpgrade: 15.0,
        currentFortifyKm: 7.5,
      );

      expect(banner.progressRatio, 0.5);
      expect(banner.isMaxLevel, false);
      expect(banner.typeLabel, 'Prapor Vytrvalosti');
      expect(banner.bonusSummary, contains('+35% obrana sektoru'));
      expect(banner.bonusSummary, contains('+30% bodový zisk'));

      final json = banner.toJson();
      final reconstructed = ConquestWarBanner.fromJson(json);

      expect(reconstructed.id, banner.id);
      expect(reconstructed.sectorId, banner.sectorId);
      expect(reconstructed.level, 2);
      expect(reconstructed.defenseMultiplier, 1.35);
      expect(reconstructed.yieldBonusMultiplier, 1.30);
      expect(reconstructed.progressRatio, 0.5);

      final maxed = banner.copyWith(level: 5);
      expect(maxed.isMaxLevel, true);
    });

    test(
      'War Banner service lifecycle: defaults, planting with crystals, and fortifying',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 50,
        });

        // 1. Initially contains default war banners
        final initialBanners = await MapConquestSeasonService.getWarBanners();
        expect(initialBanners.length, 2);
        expect(initialBanners.first.id, 'banner_resilience_centr');

        // 2. Cannot plant banner without sufficient crystals (has 50, needs 150)
        final failedBanner = await MapConquestSeasonService.plantWarBanner(
          sectorId: 'sector_east_ridge',
          sectorName: 'Východní Hřeben',
          bannerType: 'lightning',
          title: 'Blesková Standarta',
          motto: 'Rychlejší než vítr',
          sigilEmoji: '⚡',
        );
        expect(failedBanner, isNull);

        // 3. Add crystals (50 + 200 = 250) and plant banner successfully (costs 150)
        await MapConquestSeasonService.addNanoCrystals(200);
        final newBanner = await MapConquestSeasonService.plantWarBanner(
          sectorId: 'sector_east_ridge',
          sectorName: 'Východní Hřeben',
          bannerType: 'lightning',
          title: 'Blesková Standarta',
          motto: 'Rychlejší než vítr',
          sigilEmoji: '⚡',
        );
        expect(newBanner, isNotNull);
        expect(newBanner!.title, 'Blesková Standarta');
        expect(newBanner.defenseMultiplier, 1.15);
        expect(newBanner.yieldBonusMultiplier, 1.35);

        final crystalsLeft = await MapConquestSeasonService.getNanoCrystals();
        expect(crystalsLeft, 100); // 250 - 150 = 100

        final allBanners = await MapConquestSeasonService.getWarBanners();
        expect(allBanners.length, 3);

        // 4. Fortify directly
        final fortified = await MapConquestSeasonService.fortifyWarBanner(
          newBanner.id,
          4.5,
        );
        expect(fortified, isNotNull);
        expect(fortified!.currentFortifyKm, 4.5);
        expect(fortified.progressRatio, 0.45);
      },
    );

    test(
      'Offline workout fortifies war banners, triggers level-up, and impacts snapshot',
      () async {
        SharedPreferences.setMockInitialValues({});

        // 1. Initial snapshot with default banners
        final initialBanners = await MapConquestSeasonService.getWarBanners();
        final service = MapConquestSeasonService();
        final initialSnapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          warBanners: initialBanners,
        );
        expect(initialSnapshot.plantedBannersCount, 2);
        expect(initialSnapshot.averageBannerDefenseBoost, greaterThan(0.0));

        // 2. Perform a 12.0 km workout (exceeds 10.0 km requiredKmToUpgrade on default banners)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 12.0,
          durationSeconds: 3600,
          elevationGainM: 50.0,
        );

        // Both initial banners with 10.0km required should have leveled up
        expect(debrief.fortifiedBannerTitles.length, greaterThanOrEqualTo(1));
        expect(debrief.fortifiedBannerTitles.first, contains('Úroveň 2'));

        // Check upgraded state in SharedPreferences
        final updatedBanners = await MapConquestSeasonService.getWarBanners();
        final leveledBanner = updatedBanners.firstWhere(
          (b) => b.id == 'banner_resilience_centr',
        );
        expect(leveledBanner.level, 2);
        expect(leveledBanner.currentFortifyKm, 0.0);
        expect(leveledBanner.requiredKmToUpgrade, 15.0); // 10.0 * 1.5

        final updatedSnapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          warBanners: updatedBanners,
        );
        expect(
          updatedSnapshot.averageBannerDefenseBoost,
          greaterThan(initialSnapshot.averageBannerDefenseBoost),
        );
      },
    );

    test('serializes and deserializes ConquestKineticRune accurately', () {
      final now = DateTime(2026, 6, 1, 14, 0);
      final rune = ConquestKineticRune(
        id: 'rune_test_1',
        name: 'Runa Hromového Kroku',
        runeType: 'speed_boost',
        iconEmoji: '⚡',
        description: 'Zvyšuje rychlost obsazování.',
        physicalUnlockCondition: 'Tempo pod 4:30/km.',
        socketBonusDescription: '+15% k rychlosti',
        bonusMultiplier: 0.15,
        isForged: true,
        forgedAt: now,
        socketedRelicId: 'relic_radar',
      );

      final json = rune.toJson();
      final parsed = ConquestKineticRune.fromJson(json);

      expect(parsed.id, 'rune_test_1');
      expect(parsed.name, 'Runa Hromového Kroku');
      expect(parsed.runeType, 'speed_boost');
      expect(parsed.iconEmoji, '⚡');
      expect(parsed.bonusMultiplier, 0.15);
      expect(parsed.isForged, true);
      expect(parsed.forgedAt, now);
      expect(parsed.socketedRelicId, 'relic_radar');
      expect(parsed.isSocketed, true);

      final cleared = parsed.copyWith(clearSocket: true);
      expect(cleared.socketedRelicId, isNull);
      expect(cleared.isSocketed, false);
    });

    test(
      'handles kinetic runes lifecycle, socketing and unsocketing into relics',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();

        // 1. Initially default runes are returned and none are forged
        final runes = await MapConquestSeasonService.getKineticRunes();
        expect(runes.isNotEmpty, true);
        expect(runes.every((r) => !r.isForged), true);

        // Attempting to socket an unforged rune should fail
        final firstRuneId = runes.first.id;
        final failSocket = await MapConquestSeasonService.socketRune(
          runeId: firstRuneId,
          relicId: 'chronos_lens',
        );
        expect(failSocket, false);

        // 2. Mark rune as forged and save
        final updatedRunes = runes.map((r) {
          if (r.id == firstRuneId) {
            return r.copyWith(isForged: true, forgedAt: DateTime.now());
          }
          return r;
        }).toList();
        await MapConquestSeasonService.saveKineticRunes(updatedRunes);

        // 3. Socketing the forged rune now succeeds
        final successSocket = await MapConquestSeasonService.socketRune(
          runeId: firstRuneId,
          relicId: 'chronos_lens',
        );
        expect(successSocket, true);

        final reloadedRunes = await MapConquestSeasonService.getKineticRunes();
        final socketedRune = reloadedRunes.firstWhere(
          (r) => r.id == firstRuneId,
        );
        expect(socketedRune.isSocketed, true);
        expect(socketedRune.socketedRelicId, 'chronos_lens');

        // 4. Test snapshot rune counts
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          kineticRunes: reloadedRunes,
        );
        expect(snapshot.forgedRunesCount, 1);
        expect(snapshot.socketedRunesCount, 1);

        // 5. Unsocket the rune
        final successUnsocket = await MapConquestSeasonService.unsocketRune(
          runeId: firstRuneId,
        );
        expect(successUnsocket, true);

        final unsocketedRunes =
            await MapConquestSeasonService.getKineticRunes();
        final freedRune = unsocketedRunes.firstWhere(
          (r) => r.id == firstRuneId,
        );
        expect(freedRune.isSocketed, false);
        expect(freedRune.socketedRelicId, isNull);
        expect(freedRune.isForged, true);
      },
    );

    test(
      'authentically forges kinetic runes through physical athletic GPS workouts',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();

        // Fast workout: 5 km in 18 minutes (speed ~16.67 km/h, pace 3.6 min/km)
        // Satisfies rune_thunderstep (speed >= 13 km/h or pace <= 4.5 min/km)
        final fastDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 5.0,
              durationSeconds: 18 * 60,
              elevationGainM: 10.0,
              workoutTimestamp: DateTime(2026, 6, 1, 10, 0),
            );

        expect(fastDebrief.forgedRuneTitles.isNotEmpty, true);
        expect(
          fastDebrief.forgedRuneTitles.any(
            (t) => t.contains('Hromového Kroku'),
          ),
          true,
        );

        // Verify persistence
        var runes = await MapConquestSeasonService.getKineticRunes();
        final thunderRune = runes.firstWhere((r) => r.id == 'rune_thunderstep');
        expect(thunderRune.isForged, true);

        // Long workout: 14 km
        // Satisfies rune_iron_breath (distance >= 12 km)
        final longDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 14.0,
              durationSeconds: 70 * 60,
              elevationGainM: 20.0,
              workoutTimestamp: DateTime(2026, 6, 2, 10, 0),
            );

        expect(
          longDebrief.forgedRuneTitles.any(
            (t) => t.contains('Železného Dechu'),
          ),
          true,
        );

        runes = await MapConquestSeasonService.getKineticRunes();
        final breathRune = runes.firstWhere((r) => r.id == 'rune_iron_breath');
        expect(breathRune.isForged, true);

        // Mountain ascent workout: 120m elevation gain
        // Satisfies rune_alpine_ascent (elevationGainM >= 100m)
        final mountainDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 6.0,
              durationSeconds: 35 * 60,
              elevationGainM: 120.0,
              workoutTimestamp: DateTime(2026, 6, 3, 10, 0),
            );

        expect(
          mountainDebrief.forgedRuneTitles.any(
            (t) => t.contains('Horského Kamzíka'),
          ),
          true,
        );

        runes = await MapConquestSeasonService.getKineticRunes();
        final alpineRune = runes.firstWhere(
          (r) => r.id == 'rune_alpine_ascent',
        );
        expect(alpineRune.isForged, true);
      },
    );

    test('serializes and computes metrics for ConquestCitadelRaid', () {
      const citadel = ConquestCitadelRaid(
        id: 'citadel_test',
        name: 'Testovací Bašta',
        factionName: 'Rival Syndicate',
        factionBadge: '🏰',
        factionColorHex: '#EF4444',
        loreDescription: 'Pevnost k otestování obrany.',
        totalCitadelHp: 30.0,
        currentDamageDealt: 12.0,
        currentPhase: 2,
        isBreached: false,
        bountyNanoCrystals: 900,
        bountyWarChestCharge: 40,
        conquestTrophyTitle: 'Dobyvatel Testu',
        activePerkUnlocked: '+15% bonus krystaly',
        isActiveRaidTarget: true,
      );

      expect(citadel.remainingHp, 18.0);
      expect(citadel.healthRatio, closeTo(18.0 / 30.0, 0.01));
      expect(citadel.damageProgressRatio, closeTo(12.0 / 30.0, 0.01));

      final json = citadel.toJson();
      final deserialized = ConquestCitadelRaid.fromJson(json);

      expect(deserialized.id, citadel.id);
      expect(deserialized.name, citadel.name);
      expect(deserialized.totalCitadelHp, citadel.totalCitadelHp);
      expect(deserialized.currentDamageDealt, citadel.currentDamageDealt);
      expect(deserialized.isActiveRaidTarget, true);
      expect(deserialized.remainingHp, 18.0);

      final breachedCopy = citadel.copyWith(
        currentDamageDealt: 30.0,
        isBreached: true,
        breachedAt: DateTime(2026, 6, 1),
      );
      expect(breachedCopy.isBreached, true);
      expect(breachedCopy.remainingHp, 0.0);
      expect(breachedCopy.healthRatio, 0.0);
      expect(breachedCopy.damageProgressRatio, 1.0);
    });

    test('manages citadel raid selection and snapshot properties', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      final citadels = await MapConquestSeasonService.getCitadelRaids();
      expect(citadels.length, 3);
      expect(citadels.first.name, 'Neonová Akropole');
      expect(citadels.first.isActiveRaidTarget, true);

      // Select Cyber Vanguard citadel as active target
      final switched = await MapConquestSeasonService.setActiveCitadelRaid(
        citadelId: 'citadel_cyber_vanguard',
      );
      expect(switched, true);

      final updatedCitadels = await MapConquestSeasonService.getCitadelRaids();
      final vanguard = updatedCitadels.firstWhere(
        (c) => c.id == 'citadel_cyber_vanguard',
      );
      expect(vanguard.isActiveRaidTarget, true);

      final akropole = updatedCitadels.firstWhere(
        (c) => c.id == 'citadel_neon_syndicate',
      );
      expect(akropole.isActiveRaidTarget, false);

      // Build snapshot with citadels
      final service = MapConquestSeasonService();
      final snapshot = service.build(
        routes: const <GpsRoute>[],
        scopeLabel: 'All',
        citadelRaids: updatedCitadels,
      );

      expect(snapshot.citadelRaids.length, 3);
      expect(snapshot.activeCitadelRaid?.id, 'citadel_cyber_vanguard');
      expect(snapshot.breachedCitadelsCount, 0);
      expect(snapshot.activeCitadelsCount, 3);
    });

    test(
      'authentically assaults and breaches enemy citadel via physical workouts',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();

        // Default active target is Neonová Akropole (totalCitadelHp: 20.0 km)
        final initialCitadels =
            await MapConquestSeasonService.getCitadelRaids();
        expect(initialCitadels.first.id, 'citadel_neon_syndicate');
        expect(initialCitadels.first.remainingHp, 20.0);

        // Workout 1: Run 8.0 km -> Partial damage
        final debrief1 = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 8.0,
          durationSeconds: 40 * 60,
          elevationGainM: 20.0,
          workoutTimestamp: DateTime(2026, 6, 5, 8, 0),
        );

        expect(debrief1.damagedCitadelName, 'Neonová Akropole');
        expect(debrief1.citadelDamageKm, 8.0);
        expect(debrief1.citadelBreached, false);

        var citadelsAfter1 = await MapConquestSeasonService.getCitadelRaids();
        var akropole1 = citadelsAfter1.firstWhere(
          (c) => c.id == 'citadel_neon_syndicate',
        );
        expect(akropole1.currentDamageDealt, 8.0);
        expect(akropole1.remainingHp, 12.0);
        expect(akropole1.currentPhase, 2); // 8/20 = 40% -> Phase 2
        expect(akropole1.isBreached, false);

        // Workout 2: Run 15.0 km -> Exceeds remaining 12.0 km -> Breach citadel!
        final debrief2 = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 15.0,
          durationSeconds: 75 * 60,
          elevationGainM: 30.0,
          workoutTimestamp: DateTime(2026, 6, 6, 8, 0),
        );

        expect(debrief2.damagedCitadelName, 'Neonová Akropole');
        expect(debrief2.citadelDamageKm, 15.0);
        expect(debrief2.citadelBreached, true);
        expect(debrief2.celebratoryMessage, contains('CITADELA PROLOMENA'));
        expect(
          debrief2.crystalsEarned,
          greaterThanOrEqualTo(800),
        ); // Bounty 800

        var citadelsAfter2 = await MapConquestSeasonService.getCitadelRaids();
        var akropole2 = citadelsAfter2.firstWhere(
          (c) => c.id == 'citadel_neon_syndicate',
        );
        expect(akropole2.isBreached, true);
        expect(akropole2.remainingHp, 0.0);
        expect(akropole2.currentPhase, 3);
        expect(akropole2.breachedAt, isNotNull);
      },
    );

    test('ConquestCyberAugment serialization, copyWith, and properties', () {
      final now = DateTime(2026, 5, 22, 10, 30);
      const augment = ConquestCyberAugment(
        id: 'aug_test',
        name: 'Syntetický Kinetický Píst',
        category: 'speed',
        iconEmoji: '⚡',
        description: 'Testovací popis implantátu.',
        tier: 2,
        crystalCost: 400,
        isInstalled: false,
        perkTitle: '+10% rychlost',
        perkDescription: 'Zvyšuje tempo.',
        prerequisiteWorkoutDesc: 'Běh v tempu pod 4:30',
      );

      final jsonMap = augment.toJson();
      expect(jsonMap['id'], 'aug_test');
      expect(jsonMap['name'], 'Syntetický Kinetický Píst');
      expect(jsonMap['tier'], 2);
      expect(jsonMap['crystalCost'], 400);
      expect(jsonMap['isInstalled'], false);

      final deserialized = ConquestCyberAugment.fromJson(jsonMap);
      expect(deserialized.id, augment.id);
      expect(deserialized.name, augment.name);
      expect(deserialized.category, augment.category);
      expect(deserialized.iconEmoji, augment.iconEmoji);
      expect(deserialized.tier, augment.tier);
      expect(deserialized.crystalCost, augment.crystalCost);
      expect(deserialized.isInstalled, false);
      expect(deserialized.installedAt, isNull);

      final installedCopy = augment.copyWith(
        isInstalled: true,
        installedAt: now,
      );
      expect(installedCopy.isInstalled, true);
      expect(installedCopy.installedAt, now);
      expect(installedCopy.id, augment.id);
    });

    test(
      'getCyberAugments initializes 6 default athletic implants across 3 tiers',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        final augments = await MapConquestSeasonService.getCyberAugments();
        expect(augments.length, 6);

        // Verify tier distribution
        final t1 = augments.where((a) => a.tier == 1).toList();
        final t2 = augments.where((a) => a.tier == 2).toList();
        final t3 = augments.where((a) => a.tier == 3).toList();
        expect(t1.length, 2);
        expect(t2.length, 2);
        expect(t3.length, 2);

        // Verify specific IDs
        expect(augments.any((a) => a.id == 'augment_kinetic_capacitor'), true);
        expect(augments.any((a) => a.id == 'augment_myoneural_sprint'), true);
        expect(augments.any((a) => a.id == 'augment_tachyon_cardiac'), true);
        expect(augments.any((a) => a.id == 'augment_lung_alveoli'), true);
        expect(augments.any((a) => a.id == 'augment_ocular_hud'), true);
        expect(augments.any((a) => a.id == 'augment_apex_hyper_core'), true);

        // Verify initial uninstalled state
        expect(augments.every((a) => !a.isInstalled), true);

        // Check snapshot counts
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running territory',
          cyberAugments: augments,
        );
        expect(snapshot.installedAugmentsCount, 0);
        expect(snapshot.availableAugmentsCount, 6);
      },
    );

    test(
      'installCyberAugment validates crystal balance, deducts cost, and prevents double-installation',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Initial balance is default (e.g. 320 crystals)
        // augment_kinetic_capacitor costs 200 crystals
        // augment_ocular_hud costs 850 crystals
        final canAffordT3 = await MapConquestSeasonService.installCyberAugment(
          augmentId: 'augment_ocular_hud',
        );
        expect(canAffordT3, false); // cannot afford 850 with 320 crystals

        final installT1 = await MapConquestSeasonService.installCyberAugment(
          augmentId: 'augment_kinetic_capacitor',
        );
        expect(installT1, true);

        // Verify balance was reduced: 320 - 200 = 120
        final balanceAfter = await MapConquestSeasonService.getNanoCrystals();
        expect(balanceAfter, 120);

        // Cannot install again
        final doubleInstall =
            await MapConquestSeasonService.installCyberAugment(
              augmentId: 'augment_kinetic_capacitor',
            );
        expect(doubleInstall, false);

        // Check stored state
        final augments = await MapConquestSeasonService.getCyberAugments();
        final capacitor = augments.firstWhere(
          (a) => a.id == 'augment_kinetic_capacitor',
        );
        expect(capacitor.isInstalled, true);
        expect(capacitor.installedAt, isNotNull);
      },
    );

    test(
      'processOfflineWorkout triggers passive augment bonuses (+fuel, +sprint crystals, +citadel damage)',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Install Subdermal Capacitor (+20% fuel), Sprint Fibers (+50 crystals), and Tachyon Core (+25% damage)
        await MapConquestSeasonService.addNanoCrystals(
          1500,
        ); // Give plenty of crystals
        await MapConquestSeasonService.installCyberAugment(
          augmentId: 'augment_kinetic_capacitor',
        );
        await MapConquestSeasonService.installCyberAugment(
          augmentId: 'augment_myoneural_sprint',
        );
        await MapConquestSeasonService.installCyberAugment(
          augmentId: 'augment_tachyon_cardiac',
        );

        // Process a fast workout (10 km, pace 4:40/km, 60m elevation)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 10.0,
          avgPaceMinKm: 4.65,
          elevationGainM: 60.0,
          duration: const Duration(minutes: 46, seconds: 30),
        );

        // Check active augment bonus titles
        expect(debrief.activeAugmentBonusTitles, isNotEmpty);
        expect(
          debrief.activeAugmentBonusTitles.any(
            (t) => t.contains('Subdermální Kondenzátor'),
          ),
          true,
        );
        expect(
          debrief.activeAugmentBonusTitles.any(
            (t) => t.contains('Myoneurální Vlákna'),
          ),
          true,
        );
        expect(
          debrief.activeAugmentBonusTitles.any(
            (t) => t.contains('Tachyonové Jádro'),
          ),
          true,
        );

        // Citadel damage scaled by 1.25: 10.0 * 1.25 = 12.5 km
        expect(debrief.citadelDamageKm, 12.5);
      },
    );

    test(
      'ConquestSpecialOperation and ConquestOperationObjective serialization, copyWith, and getters',
      () {
        const obj = ConquestOperationObjective(
          id: 'obj_dist',
          title: 'Vzdálenostní Test',
          description: 'Uběhni 10 km',
          metricType: 'distance',
          targetValue: 10.0,
          currentValue: 5.0,
          unit: 'km',
        );
        expect(obj.progressRatio, 0.5);
        expect(obj.progressFraction, 0.5);
        expect(obj.progressText, '5.0 / 10.0 km');
        expect(obj.isCompleted, false);

        final updatedObj = obj.copyWith(currentValue: 10.0, isCompleted: true);
        expect(updatedObj.progressRatio, 1.0);
        expect(updatedObj.isCompleted, true);

        final json = updatedObj.toJson();
        final restoredObj = ConquestOperationObjective.fromJson(json);
        expect(restoredObj.id, 'obj_dist');
        expect(restoredObj.targetValue, 10.0);
        expect(restoredObj.currentValue, 10.0);
        expect(restoredObj.isCompleted, true);

        final op = ConquestSpecialOperation(
          id: 'op_test',
          codename: 'Operace Alfa',
          classification: 'Top Secret',
          iconBadge: '🎖️',
          briefing: 'Přísně tajná mise',
          objectives: [updatedObj],
          rewardMedal: 'Medaile Hrdiny',
          rewardNanoCrystals: 500,
          rewardTreasuryPts: 200,
          rewardWarChestCharge: 25,
          perkUnlocked: '+10% zisk bodů',
        );

        expect(op.name, 'Operace Alfa');
        expect(op.allObjectivesFinished, true);
        expect(op.completedObjectivesCount, 1);
        expect(op.totalProgressRatio, 1.0);

        final opJson = op.toJson();
        final restoredOp = ConquestSpecialOperation.fromJson(opJson);
        expect(restoredOp.id, 'op_test');
        expect(restoredOp.codename, 'Operace Alfa');
        expect(restoredOp.rewardNanoCrystals, 500);
        expect(restoredOp.objectives.first.title, 'Vzdálenostní Test');
      },
    );

    test(
      'MapConquestSeasonService initializes default Special Operations and activates chosen operation',
      () async {
        SharedPreferences.setMockInitialValues({});
        final ops = await MapConquestSeasonService.getSpecialOperations();
        expect(ops.length, greaterThanOrEqualTo(3));
        expect(ops.first.isActive, true);
        expect(ops[1].isActive, false);

        final ok = await MapConquestSeasonService.activateSpecialOperation(
          ops[1].id,
        );
        expect(ok, true);

        final updatedOps =
            await MapConquestSeasonService.getSpecialOperations();
        expect(updatedOps[0].isActive, false);
        expect(updatedOps[1].isActive, true);
      },
    );

    test(
      'MapConquestSeasonService evaluates multi-objective progression and awards completion medals',
      () async {
        SharedPreferences.setMockInitialValues({});
        final customOp = ConquestSpecialOperation(
          id: 'op_athletic_test',
          codename: 'Operace Blesk',
          classification: 'Black Ops',
          iconBadge: '⚡',
          briefing: 'Bleskový test',
          objectives: const [
            ConquestOperationObjective(
              id: 'obj_d',
              title: 'Distanc',
              description: '5 km',
              metricType: 'distance',
              targetValue: 5.0,
              unit: 'km',
            ),
            ConquestOperationObjective(
              id: 'obj_p',
              title: 'Tempo',
              description: 'Tempo pod 5:30',
              metricType: 'pace',
              targetValue: 5.5,
              unit: 'min/km',
            ),
            ConquestOperationObjective(
              id: 'obj_e',
              title: 'Převýšení',
              description: 'Převýšení 50 m',
              metricType: 'elevation',
              targetValue: 50.0,
              unit: 'm',
            ),
          ],
          isActive: true,
          rewardMedal: 'Medaile Blesku',
          rewardNanoCrystals: 650,
          rewardTreasuryPts: 300,
          rewardWarChestCharge: 35,
          perkUnlocked: 'Rychlostní blesk',
        );
        await MapConquestSeasonService.saveSpecialOperations([customOp]);

        final initialCrystals =
            await MapConquestSeasonService.getNanoCrystals();

        final debrief1 = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.0,
          durationSeconds: 15 * 60,
          elevationGainM: 20.0,
          workoutTimestamp: DateTime(2026, 6, 7, 7, 0),
        );

        expect(debrief1.completedOperationName, isNull);

        var currentOps = await MapConquestSeasonService.getSpecialOperations();
        var trackedOp = currentOps.firstWhere(
          (o) => o.id == 'op_athletic_test',
        );
        expect(trackedOp.isCompleted, false);
        expect(
          trackedOp.objectives.firstWhere((o) => o.id == 'obj_d').currentValue,
          3.0,
        );
        expect(
          trackedOp.objectives.firstWhere((o) => o.id == 'obj_p').isCompleted,
          true,
        );
        expect(
          trackedOp.objectives.firstWhere((o) => o.id == 'obj_e').currentValue,
          20.0,
        );

        final debrief2 = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 3.0,
          durationSeconds: 18 * 60,
          elevationGainM: 35.0,
          workoutTimestamp: DateTime(2026, 6, 8, 7, 0),
        );

        expect(debrief2.completedOperationName, 'Operace Blesk');
        expect(debrief2.operationMedalAwarded, 'Medaile Blesku');
        expect(
          debrief2.celebratoryMessage,
          contains('SPECIÁLNÍ OPERACE DOKONČENA'),
        );

        final endCrystals = await MapConquestSeasonService.getNanoCrystals();
        expect(endCrystals, greaterThanOrEqualTo(initialCrystals + 650));

        var finalOps = await MapConquestSeasonService.getSpecialOperations();
        var completedOp = finalOps.firstWhere(
          (o) => o.id == 'op_athletic_test',
        );
        expect(completedOp.isCompleted, true);
        expect(completedOp.completedAt, isNotNull);
      },
    );

    test('ConquestCombatDoctrine serialization, copyWith, and properties', () {
      const doc = ConquestCombatDoctrine(
        id: 'doctrine_spd',
        type: ConquestDoctrineType.speedCavalry,
        level: 2,
        currentXp: 80,
        xpToNextLevel: 300,
        totalXpAccumulated: 230,
        rankTitle: 'Desátník',
        unlockedPerks: ['Základní telemetrie', '+15% Krystaly'],
        lastXpGain: 45,
      );

      expect(doc.name, 'Kavalerie Blesku');
      expect(doc.iconEmoji, '⚡');
      expect(doc.progressRatio, closeTo(80 / 300, 0.01));
      expect(doc.isMaxLevel, false);

      final json = doc.toJson();
      final restored = ConquestCombatDoctrine.fromJson(json);
      expect(restored.id, 'doctrine_spd');
      expect(restored.type, ConquestDoctrineType.speedCavalry);
      expect(restored.level, 2);
      expect(restored.currentXp, 80);
      expect(restored.rankTitle, 'Desátník');
      expect(restored.unlockedPerks.length, 2);
      expect(restored.lastXpGain, 45);
    });

    test(
      'MapConquestSeasonService initializes default combat doctrines and awards XP for athletic metrics',
      () async {
        SharedPreferences.setMockInitialValues({});
        final docs = await MapConquestSeasonService.getCombatDoctrines();
        expect(docs.length, 4);
        expect(docs.every((d) => d.level == 1), true);

        // Workout: 5.0 km, 20 min (pace 4.0 min/km), elevation 40 m, time 06:30 (dawn)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.0,
          durationSeconds: 20 * 60,
          elevationGainM: 40.0,
          workoutTimestamp: DateTime(2026, 6, 9, 6, 30),
        );

        expect(
          debrief.doctrineXpGained.containsKey(
            ConquestDoctrineType.speedCavalry.name,
          ),
          true,
        );
        expect(
          debrief.doctrineXpGained.containsKey(
            ConquestDoctrineType.ironInfantry.name,
          ),
          true,
        );
        expect(
          debrief.doctrineXpGained.containsKey(
            ConquestDoctrineType.mountainRangers.name,
          ),
          true,
        );
        expect(
          debrief.doctrineXpGained.containsKey(
            ConquestDoctrineType.nightPhantoms.name,
          ),
          true,
        );

        final docsAfter = await MapConquestSeasonService.getCombatDoctrines();
        for (final d in docsAfter) {
          expect(d.totalXpAccumulated, greaterThan(0));
        }
      },
    );

    test(
      'MapConquestSeasonService levels up combat doctrine, assigns ranks, and updates debrief result',
      () async {
        SharedPreferences.setMockInitialValues({});
        final testDoc = ConquestCombatDoctrine(
          id: 'doctrine_iron_infantry',
          type: ConquestDoctrineType.ironInfantry,
          level: 1,
          currentXp: 140,
          xpToNextLevel: 150,
          totalXpAccumulated: 140,
          rankTitle: 'Kadet',
        );
        await MapConquestSeasonService.saveCombatDoctrines([testDoc]);

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 6.0,
          durationSeconds: 36 * 60,
          workoutTimestamp: DateTime(2026, 6, 10, 10, 0),
        );

        expect(debrief.leveledUpDoctrines.isNotEmpty, true);
        expect(debrief.leveledUpDoctrines.first, contains('Železná Pěchota'));
        expect(debrief.leveledUpDoctrines.first, contains('Desátník'));

        final docsAfter = await MapConquestSeasonService.getCombatDoctrines();
        final ironDoc = docsAfter.firstWhere(
          (d) => d.type == ConquestDoctrineType.ironInfantry,
        );
        expect(ironDoc.level, 2);
        expect(ironDoc.rankTitle, 'Desátník');
        expect(ironDoc.unlockedPerks.length, greaterThanOrEqualTo(2));
      },
    );

    test(
      'serializes and deserializes ConquestSupplyConvoy accurately and verifies getters',
      () {
        const convoy = ConquestSupplyConvoy(
          id: 'convoy_iron_fist',
          codename: 'Konvoj Železná Pěst',
          originSectorName: 'Sektor Alfa',
          destinationSectorName: 'Sektor Delta',
          targetDistanceKm: 5.0,
          maxAllowedPaceMinKm: 5.45,
          minElevationGainM: 20.0,
          currentDistanceKm: 2.5,
          integrityPercentage: 85,
          isDispatched: true,
          rewardNanoCrystals: 450,
          rewardWarChestCharge: 35,
          rewardFortificationHours: 48,
          iconBadge: '🚚',
        );

        expect(convoy.progressRatio, 0.5);
        expect(convoy.isActive, true);
        expect(convoy.canDispatch, false);
        expect(convoy.routePathLabel, 'Sektor Alfa ➔ Sektor Delta');
        expect(convoy.formattedPaceRequirement, '≤ 5:27 /km');

        final jsonMap = convoy.toJson();
        final roundtrip = ConquestSupplyConvoy.fromJson(jsonMap);

        expect(roundtrip.id, convoy.id);
        expect(roundtrip.codename, convoy.codename);
        expect(roundtrip.originSectorName, convoy.originSectorName);
        expect(roundtrip.destinationSectorName, convoy.destinationSectorName);
        expect(roundtrip.targetDistanceKm, convoy.targetDistanceKm);
        expect(roundtrip.maxAllowedPaceMinKm, convoy.maxAllowedPaceMinKm);
        expect(roundtrip.minElevationGainM, convoy.minElevationGainM);
        expect(roundtrip.currentDistanceKm, convoy.currentDistanceKm);
        expect(roundtrip.integrityPercentage, convoy.integrityPercentage);
        expect(roundtrip.isDispatched, true);
        expect(roundtrip.rewardNanoCrystals, 450);
        expect(roundtrip.rewardWarChestCharge, 35);
        expect(roundtrip.rewardFortificationHours, 48);
        expect(roundtrip.iconBadge, '🚚');

        final modified = convoy.copyWith(
          currentDistanceKm: 5.0,
          isDelivered: true,
        );
        expect(modified.progressRatio, 1.0);
        expect(modified.isDelivered, true);
        expect(modified.isActive, false);
      },
    );

    test(
      'MapConquestSeasonService manages supply convoys defaults, dispatching and snapshot metrics',
      () async {
        SharedPreferences.setMockInitialValues({});

        // 1. Check default convoys loaded
        final defaultConvoys =
            await MapConquestSeasonService.getSupplyConvoys();
        expect(defaultConvoys.length, 3);
        expect(defaultConvoys[0].id, 'convoy_iron_fist');
        expect(defaultConvoys[1].id, 'convoy_wolf_pack');
        expect(defaultConvoys[2].id, 'convoy_apex_titan');

        // 2. Snapshot metrics with default convoys
        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          supplyConvoys: defaultConvoys,
        );
        expect(snapshot.supplyConvoys.length, 3);
        expect(snapshot.activeSupplyConvoy, isNull);
        expect(snapshot.readyConvoysCount, 3);
        expect(snapshot.deliveredConvoysCount, 0);

        // 3. Dispatch iron fist convoy
        final dispatched = await MapConquestSeasonService.dispatchSupplyConvoy(
          'convoy_iron_fist',
        );
        expect(dispatched, isTrue);

        final convoysAfterDispatch =
            await MapConquestSeasonService.getSupplyConvoys();
        final ironFist = convoysAfterDispatch.firstWhere(
          (c) => c.id == 'convoy_iron_fist',
        );
        expect(ironFist.isDispatched, isTrue);
        expect(ironFist.isActive, isTrue);

        // 4. Cannot dispatch another convoy while one is active
        final secondDispatch =
            await MapConquestSeasonService.dispatchSupplyConvoy(
              'convoy_wolf_pack',
            );
        expect(secondDispatch, isFalse);

        final updatedSnapshot = service.build(
          routes: const <GpsRoute>[],
          scopeLabel: 'Running',
          supplyConvoys: convoysAfterDispatch,
        );
        expect(updatedSnapshot.activeSupplyConvoy?.id, 'convoy_iron_fist');
        expect(updatedSnapshot.readyConvoysCount, 2);
      },
    );

    test(
      'Offline workout with pace slower than requirement damages convoy integrity',
      () async {
        SharedPreferences.setMockInitialValues({});

        // Dispatch iron fist (maxAllowedPace 5.45, minElevation 20.0)
        await MapConquestSeasonService.dispatchSupplyConvoy('convoy_iron_fist');

        // Workout: 2.0 km in 11.5 minutes = 5.75 min/km (slower by 0.30 min/km), 0m elevation
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 2.0,
          durationSeconds: 11 * 60 + 30,
          elevationGainM: 0.0,
        );

        final convoys = await MapConquestSeasonService.getSupplyConvoys();
        final ironFist = convoys.firstWhere((c) => c.id == 'convoy_iron_fist');

        // Convoy progressed but sustained damage
        expect(ironFist.currentDistanceKm, 2.0);
        expect(ironFist.integrityPercentage, lessThan(100));
        expect(debrief.convoyIntegrityRemaining, lessThan(100));
        expect(debrief.convoyAmbushedLost, isFalse);
        expect(debrief.deliveredConvoyName, isNull);
      },
    );

    test(
      'Severe pace penalty reducing integrity to 0 destroys convoy and marks ambushed',
      () async {
        SharedPreferences.setMockInitialValues({});

        // Set low integrity on active convoy
        final convoys = await MapConquestSeasonService.getSupplyConvoys();
        convoys[0] = convoys[0].copyWith(
          isDispatched: true,
          integrityPercentage: 20,
        );
        await MapConquestSeasonService.saveSupplyConvoys(convoys);

        // Slow workout (8.0 min/km vs 5.45 max allowed)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 2.0,
          durationSeconds: 16 * 60,
          elevationGainM: 0.0,
        );

        expect(debrief.convoyAmbushedLost, isTrue);
        expect(debrief.convoyIntegrityRemaining, 0);

        final convoysAfter = await MapConquestSeasonService.getSupplyConvoys();
        final ambushedConvoy = convoysAfter.firstWhere(
          (c) => c.id == 'convoy_iron_fist',
        );
        expect(ambushedConvoy.isAmbushed, isTrue);
        expect(ambushedConvoy.isActive, isFalse);
      },
    );

    test(
      'Fast athletic workout meeting requirements delivers convoy, fortifies destination, awards crystals and War Chest',
      () async {
        SharedPreferences.setMockInitialValues({});

        await MapConquestSeasonService.dispatchSupplyConvoy('convoy_iron_fist');

        // Workout: 5.5 km in 27 minutes (pace 4.9 min/km <= 5.45 min/km) with 30m elevation (>= 20m)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.5,
          durationSeconds: 27 * 60,
          elevationGainM: 30.0,
        );

        expect(debrief.deliveredConvoyName, 'Konvoj Železná Pěst');
        expect(debrief.convoyRewardCrystals, 450);
        expect(debrief.convoyIntegrityRemaining, 100);
        expect(debrief.convoyAmbushedLost, isFalse);
        expect(debrief.celebratoryMessage, contains('KONVOJ DORUČEN'));

        // Check SharedPreferences state
        final convoys = await MapConquestSeasonService.getSupplyConvoys();
        final delivered = convoys.firstWhere((c) => c.id == 'convoy_iron_fist');
        expect(delivered.isDelivered, isTrue);
        expect(delivered.isActive, isFalse);
        expect(delivered.currentDistanceKm, 5.0);

        // Check destination sector fortification
        final fortified = await MapConquestSeasonService.getFortifiedSectors();
        expect(fortified.containsKey('delta'), isTrue);
      },
    );

    test(
      'MapConquestSeasonService initializes default orbital satellites constellation correctly',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        final satellites =
            await MapConquestSeasonService.getOrbitalSatellites();
        expect(satellites.length, 3);

        final helios = satellites.firstWhere((s) => s.id == 'sat_helios_4');
        final aegis = satellites.firstWhere((s) => s.id == 'sat_aegis_7');
        final tachyon = satellites.firstWhere((s) => s.id == 'sat_tachyon_x');

        expect(helios.role, ConquestSatelliteRole.solarRecon);
        expect(aegis.role, ConquestSatelliteRole.kineticShield);
        expect(tachyon.role, ConquestSatelliteRole.tachyonStrike);

        expect(helios.codename, contains('Helios-4'));
        expect(aegis.codename, contains('Aegis-7'));
        expect(tachyon.codename, contains('Tachyon-X'));

        expect(helios.syncProgressPercentage, 65);
        expect(aegis.syncProgressPercentage, 40);
        expect(tachyon.syncProgressPercentage, 80);

        expect(helios.availableKineticStrikes, 0);
        expect(tachyon.availableKineticStrikes, 1);
      },
    );

    test(
      'MapConquestSeasonService calibrates orbital satellites via physical workouts and charges strikes',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Workout 1: Daytime run (11:00 AM), 7.0 km (endurance), pace 4:40 min/km (tempo)
        // This should calibrate ALL 3 satellites:
        // Helios: daylight -> +35% sync (65 -> 100%, newly activated)
        // Aegis: distance >= 6.0 km -> +35% sync (40 -> 75%)
        // Tachyon: pace <= 5.0 min/km -> +35% sync (80 -> 100%, newly activated) + 1 strike charge (1 -> 2)
        final dayTime = DateTime(2026, 6, 15, 11, 0);
        final debrief1 = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 7.0,
          durationSeconds: (7.0 * 4.666 * 60).round(),
          workoutTimestamp: dayTime,
        );

        expect(debrief1.calibratedSatelliteTitles.isNotEmpty, isTrue);

        final satsAfter1 =
            await MapConquestSeasonService.getOrbitalSatellites();
        final helios1 = satsAfter1.firstWhere((s) => s.id == 'sat_helios_4');
        final aegis1 = satsAfter1.firstWhere((s) => s.id == 'sat_aegis_7');
        final tachyon1 = satsAfter1.firstWhere((s) => s.id == 'sat_tachyon_x');

        expect(helios1.syncProgressPercentage, 100);
        expect(helios1.isOperational, isTrue);
        expect(helios1.isActiveOperational, isTrue);
        expect(helios1.hoursRemaining, greaterThan(0));

        expect(aegis1.syncProgressPercentage, 75);

        expect(tachyon1.syncProgressPercentage, 100);
        expect(tachyon1.isOperational, isTrue);
        expect(tachyon1.availableKineticStrikes, 2);
        expect(tachyon1.hasStrikeReady, isTrue);

        // Workout 2 to calibrate Aegis past 100%
        await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 10.0,
          durationSeconds: 3600,
          workoutTimestamp: dayTime,
        );

        final satsAfter2 =
            await MapConquestSeasonService.getOrbitalSatellites();
        final aegis2 = satsAfter2.firstWhere((s) => s.id == 'sat_aegis_7');
        expect(aegis2.syncProgressPercentage, 100);
        expect(aegis2.isOperational, isTrue);
        expect(aegis2.isActiveOperational, isTrue);
        expect(aegis2.hoursRemaining, greaterThan(0));
      },
    );

    test(
      'MapConquestSeasonService awards +30% Helios orbital recon crystals bonus in post-workout debrief',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Pre-activate Helios-4
        final defaultSats =
            await MapConquestSeasonService.getOrbitalSatellites();
        final activated = defaultSats.map((s) {
          if (s.id == 'sat_helios_4') {
            return s.copyWith(
              syncProgressPercentage: 100,
              isOperational: true,
              operationalUntil: DateTime.now().add(const Duration(hours: 48)),
            );
          }
          return s;
        }).toList();
        await MapConquestSeasonService.saveOrbitalSatellites(activated);

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.0,
          durationSeconds: 1500,
          workoutTimestamp: DateTime(2026, 6, 15, 12, 0),
        );

        expect(debrief.orbitalBonusCrystals, greaterThan(0));
        expect(debrief.orbitalBonusNanoCrystals, greaterThan(0));
      },
    );

    test(
      'MapConquestSeasonService fires orbital kinetic strike dealing damage to titan and breaking sieges',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Give Tachyon-X 2 strikes
        final defaultSats =
            await MapConquestSeasonService.getOrbitalSatellites();
        final readySats = defaultSats.map((s) {
          if (s.id == 'sat_tachyon_x') {
            return s.copyWith(availableKineticStrikes: 2, isOperational: true);
          }
          return s;
        }).toList();
        await MapConquestSeasonService.saveOrbitalSatellites(readySats);

        // Fire strike
        final result = await MapConquestSeasonService.fireOrbitalStrike(
          'sat_tachyon_x',
        );
        expect(result['success'], isTrue);
        expect(result['satelliteName'], contains('Tachyon-X'));
        expect(result['hitTitan'], isTrue);
        expect(result['siegesDisrupted'], greaterThan(0));

        final satsAfter = await MapConquestSeasonService.getOrbitalSatellites();
        final tachyonAfter = satsAfter.firstWhere(
          (s) => s.id == 'sat_tachyon_x',
        );
        expect(tachyonAfter.availableKineticStrikes, 1);
        expect(tachyonAfter.totalStrikesFired, 1);

        // Fire again
        final result2 = await MapConquestSeasonService.fireOrbitalStrike(
          'sat_tachyon_x',
        );
        expect(result2['success'], isTrue);

        // Fire when 0 strikes remain -> fails gracefully
        final result3 = await MapConquestSeasonService.fireOrbitalStrike(
          'sat_tachyon_x',
        );
        expect(result3['success'], isFalse);
        expect(result3['reason'], contains('Žádné nabité kinetické střely'));
      },
    );

    test(
      'MapConquestSeasonSnapshot integrates orbital satellites and computes getters correctly',
      () {
        final now = DateTime.now();
        final sats = [
          ConquestOrbitalSatellite(
            id: 'sat_helios_4',
            codename: 'Helios-4',
            role: ConquestSatelliteRole.solarRecon,
            coverageArea: 'Globální',
            physicalRequirementDesc: 'Denní běh',
            perkBenefitDesc: '+30% krystalů',
            syncProgressPercentage: 100,
            isOperational: true,
            operationalUntil: now.add(const Duration(hours: 36)),
          ),
          ConquestOrbitalSatellite(
            id: 'sat_tachyon_x',
            codename: 'Tachyon-X',
            role: ConquestSatelliteRole.tachyonStrike,
            coverageArea: 'Orbit',
            physicalRequirementDesc: 'Tempo běh',
            perkBenefitDesc: 'Kinetický úder',
            syncProgressPercentage: 80,
            isOperational: true,
            availableKineticStrikes: 2,
          ),
        ];

        final snapshot = MapConquestSeasonService().build(
          routes: const [],
          scopeLabel: 'Test',
          orbitalSatellites: sats,
        );

        expect(snapshot.orbitalSatellites.length, 2);
        expect(snapshot.operationalSatellitesCount, 2);
        expect(snapshot.hasOrbitalStrikeAvailable, isTrue);
        expect(snapshot.activeStrikeSatellite?.id, 'sat_tachyon_x');
      },
    );

    test(
      'ConquestGeothermalDrill serialization, copyWith, temperature and tier getters',
      () {
        const drill = ConquestGeothermalDrill(
          id: 'drill_test',
          name: 'Vrt Test-1',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          currentDepthMeters: 300.0,
          targetDepthMeters: 1000.0,
          tier: 2,
          plasmaCoresExtracted: 2,
          isOverheated: false,
        );

        expect(drill.depthProgressRatio, closeTo(0.3, 0.001));
        expect(drill.isCoreReached, isFalse);
        expect(drill.temperatureCelsius, closeTo(15.0 + 300.0 * 0.85, 0.1));
        expect(drill.temperatureFormatted, contains('°C'));
        expect(drill.tierName, contains('Čedičový zlom'));
        expect(drill.stratumColorHex, '#FB923C');

        final json = drill.toJson();
        final copy = ConquestGeothermalDrill.fromJson(json);
        expect(copy.id, drill.id);
        expect(copy.currentDepthMeters, 300.0);
        expect(copy.tier, 2);
        expect(copy.plasmaCoresExtracted, 2);

        final reachedCore = drill.copyWith(currentDepthMeters: 1000.0, tier: 4);
        expect(reachedCore.isCoreReached, isTrue);
        expect(reachedCore.tierName, contains('Planetární jádro'));
      },
    );

    test('initializes default geothermal drills correctly', () async {
      SharedPreferences.setMockInitialValues({});
      final drills = await MapConquestSeasonService.getGeothermalDrills();
      expect(drills.length, 4);
      expect(drills.any((d) => d.id == 'drill_alfa'), isTrue);
      expect(drills.any((d) => d.id == 'drill_beta'), isTrue);
      expect(drills.any((d) => d.id == 'drill_gamma'), isTrue);
      expect(drills.any((d) => d.id == 'drill_delta'), isTrue);
    });

    test(
      'MapConquestSeasonService processes physical elevation gain and drills depth',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Starting drills: drill_beta has 60.0m (lowest depth among defaults)
        // Process a workout with elev: 200.0m (hill climb)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.0,
          elevationGainM: 200.0,
          avgPaceMinKm: 5.5,
        );

        expect(debrief.geothermalDepthDrilledM, 200.0);
        expect(debrief.drilledDepthMetersRounded, 200);
        // Because elev >= 150m, it awards at least 1 plasma core
        expect(debrief.plasmaCoresHarvested, greaterThanOrEqualTo(1));

        final updatedDrills =
            await MapConquestSeasonService.getGeothermalDrills();
        final betaDrill = updatedDrills.firstWhere((d) => d.id == 'drill_beta');
        expect(betaDrill.currentDepthMeters, closeTo(260.0, 0.1));
        // 260m puts it in tier 2 (250-500m)
        expect(betaDrill.tier, 2);
      },
    );

    test(
      'MapConquestSeasonService vents geothermal plasma, fortifies sector, and charges war chest',
      () async {
        SharedPreferences.setMockInitialValues({});
        // default drill_alfa has 1 plasma core
        final initialDrills =
            await MapConquestSeasonService.getGeothermalDrills();
        final alfaBefore = initialDrills.firstWhere(
          (d) => d.id == 'drill_alfa',
        );
        expect(alfaBefore.plasmaCoresExtracted, 1);

        final result = await MapConquestSeasonService.ventGeothermalPlasma(
          'drill_alfa',
        );
        expect(result['success'], isTrue);
        expect(result['crystalsAwarded'], 200);
        expect(result['warChestCharged'], 25);

        final updatedDrills =
            await MapConquestSeasonService.getGeothermalDrills();
        final alfaAfter = updatedDrills.firstWhere((d) => d.id == 'drill_alfa');
        expect(alfaAfter.plasmaCoresExtracted, 0);

        // Verify sector fortification
        final fortified = await MapConquestSeasonService.getFortifiedSectors();
        expect(fortified.containsKey('alfa'), isTrue);
      },
    );

    test(
      'MapConquestSeasonSnapshot integrates geothermal drills and computes getters correctly',
      () {
        const drills = [
          ConquestGeothermalDrill(
            id: 'drill_1',
            name: 'Vrt 1',
            sectorId: 'alfa',
            sectorName: 'Sektor Alfa',
            currentDepthMeters: 600.0,
            targetDepthMeters: 1000.0,
            tier: 3,
            plasmaCoresExtracted: 2,
          ),
          ConquestGeothermalDrill(
            id: 'drill_2',
            name: 'Vrt 2',
            sectorId: 'beta',
            sectorName: 'Sektor Beta',
            currentDepthMeters: 100.0,
            targetDepthMeters: 1000.0,
            tier: 1,
            plasmaCoresExtracted: 0,
          ),
        ];

        final snapshot = MapConquestSeasonService().build(
          routes: const [],
          scopeLabel: 'Test',
          geothermalDrills: drills,
        );

        expect(snapshot.geothermalDrills.length, 2);
        expect(snapshot.totalDrilledDepthMeters, 700.0);
        expect(snapshot.deepCoreExtractorsCount, 1);
        expect(snapshot.totalPlasmaCoresAvailable, 2);
        expect(snapshot.hasPlasmaToVent, isTrue);
      },
    );

    test('ConquestHyperloopLine model serialization and calculations', () {
      const line = ConquestHyperloopLine(
        id: 'hyperloop_test',
        name: 'Maglev Test 1',
        originSectorId: 'alfa',
        originSectorName: 'Sektor Alfa',
        destinationSectorId: 'beta',
        destinationSectorName: 'Sektor Beta',
        totalLengthKm: 10.0,
        excavatedLengthKm: 4.0,
        transitSpeedKmh: 450.0,
        requiredPaceMinKm: 5.25,
        dailyFreightCrystals: 200,
        isOperational: false,
      );

      expect(line.excavationProgressRatio, closeTo(0.4, 0.001));
      expect(line.isFullyExcavated, isFalse);
      expect(line.routeLabel, 'Sektor Alfa ➔ Sektor Beta');
      expect(line.statusBadgeText, 'RAŽBA TUNELU (40%)');
      expect(line.statusColorHex, '#06B6D4');

      final json = line.toJson();
      final copy = ConquestHyperloopLine.fromJson(json);
      expect(copy.id, line.id);
      expect(copy.name, line.name);
      expect(copy.excavatedLengthKm, 4.0);
      expect(copy.totalLengthKm, 10.0);
      expect(copy.requiredPaceMinKm, 5.25);

      final completed = line.copyWith(
        excavatedLengthKm: 10.0,
        isOperational: true,
      );
      expect(completed.isFullyExcavated, isTrue);
      expect(completed.statusBadgeText, contains('V PROVOZU'));
      expect(completed.statusColorHex, '#10B981');
    });

    test('initializes default hyperloop lines correctly', () async {
      SharedPreferences.setMockInitialValues({});
      final lines = await MapConquestSeasonService.getHyperloopLines();
      expect(lines.length, 4);
      expect(lines.any((l) => l.id == 'hyperloop_alfa_beta'), isTrue);
      expect(lines.any((l) => l.id == 'hyperloop_beta_gamma'), isTrue);
      expect(lines.any((l) => l.id == 'hyperloop_gamma_delta'), isTrue);
      expect(lines.any((l) => l.id == 'hyperloop_delta_alfa'), isTrue);
    });

    test(
      'MapConquestSeasonService excavates hyperloop lines only when pace requirement is met',
      () async {
        SharedPreferences.setMockInitialValues({});
        // default hyperloop_alfa_beta requires pace <= 5.30 min/km
        // 1. Slow workout (pace = 6.00 min/km) does NOT advance excavation
        final slowDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 5.0,
              elevationGainM: 50.0,
              avgPaceMinKm: 6.0,
            );
        expect(slowDebrief.hyperloopKmExcavated, 0.0);

        final linesAfterSlow =
            await MapConquestSeasonService.getHyperloopLines();
        final lineAlfaSlow = linesAfterSlow.firstWhere(
          (l) => l.id == 'hyperloop_alfa_beta',
        );
        expect(lineAlfaSlow.excavatedLengthKm, 3.5); // default value unchanged

        // 2. Fast tempo workout (pace = 4.80 min/km <= 5.30 min/km) excavates kilometers
        final fastDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 2.0,
              elevationGainM: 50.0,
              avgPaceMinKm: 4.8,
            );
        expect(fastDebrief.hyperloopKmExcavated, 2.0);

        final linesAfterFast =
            await MapConquestSeasonService.getHyperloopLines();
        final lineAlfaFast = linesAfterFast.firstWhere(
          (l) => l.id == 'hyperloop_alfa_beta',
        );
        expect(
          lineAlfaFast.excavatedLengthKm,
          closeTo(5.5, 0.001),
        ); // 3.5 + 2.0 = 5.5 km
      },
    );

    test(
      'MapConquestSeasonService completes line excavation and awards bonuses',
      () async {
        SharedPreferences.setMockInitialValues({});
        // hyperloop_alfa_beta total is 6.0km, initially at 1.8km. Needs 4.2km to finish.
        // Run 5.0km at pace 5.0 min/km (eligible).
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 5.0,
          elevationGainM: 100.0,
          avgPaceMinKm: 5.0,
        );

        expect(debrief.hyperloopKmExcavated, 5.0);
        expect(debrief.completedHyperloopLineName, isNotNull);
        expect(
          debrief.completedHyperloopLineName,
          contains('Maglev Tubus Borealis'),
        );

        final lines = await MapConquestSeasonService.getHyperloopLines();
        final completedLine = lines.firstWhere(
          (l) => l.id == 'hyperloop_alfa_beta',
        );
        expect(completedLine.isOperational, isTrue);
        expect(completedLine.excavatedLengthKm, 6.0);
      },
    );

    test(
      'MapConquestSeasonService dispatches hyperloop freight runs and provides rewards',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Prepare an operational line
        final lines = await MapConquestSeasonService.getHyperloopLines();
        lines[0] = lines[0].copyWith(
          excavatedLengthKm: lines[0].totalLengthKm,
          isOperational: true,
        );
        await MapConquestSeasonService.saveHyperloopLines(lines);

        final initialCrystals =
            await MapConquestSeasonService.getNanoCrystals();
        final result = await MapConquestSeasonService.dispatchHyperloopFreight(
          lines[0].id,
        );

        expect(result['success'], isTrue);
        expect(result['lineName'], lines[0].name);
        expect(result['crystalsAwarded'], lines[0].dailyFreightCrystals);

        final newCrystals = await MapConquestSeasonService.getNanoCrystals();
        expect(newCrystals, initialCrystals + lines[0].dailyFreightCrystals);

        // Verify destination sector fortification
        final fortified = await MapConquestSeasonService.getFortifiedSectors();
        expect(fortified.containsKey(lines[0].destinationSectorId), isTrue);

        // Cannot dispatch again immediately (cooldown 12h)
        final secondDispatch =
            await MapConquestSeasonService.dispatchHyperloopFreight(
              lines[0].id,
            );
        expect(secondDispatch['success'], isFalse);
        expect(secondDispatch['reason'], contains('12h'));
      },
    );

    test('MapConquestSeasonSnapshot computes hyperloop metrics properly', () {
      const lines = [
        ConquestHyperloopLine(
          id: 'l1',
          name: 'Line 1',
          originSectorId: 'a',
          originSectorName: 'A',
          destinationSectorId: 'b',
          destinationSectorName: 'B',
          totalLengthKm: 10.0,
          excavatedLengthKm: 10.0,
          isOperational: true,
          dailyFreightCrystals: 100,
        ),
        ConquestHyperloopLine(
          id: 'l2',
          name: 'Line 2',
          originSectorId: 'b',
          originSectorName: 'B',
          destinationSectorId: 'c',
          destinationSectorName: 'C',
          totalLengthKm: 8.0,
          excavatedLengthKm: 3.5,
          isOperational: false,
          dailyFreightCrystals: 100,
        ),
      ];

      final snapshot = MapConquestSeasonService().build(
        routes: const [],
        scopeLabel: 'Test',
        hyperloopLines: lines,
      );

      expect(snapshot.hyperloopLines.length, 2);
      expect(snapshot.operationalHyperloopLinesCount, 1);
      expect(snapshot.totalHyperloopExcavatedKm, closeTo(13.5, 0.001));
      expect(snapshot.hasHyperloopReadyToDispatch, isTrue);
      expect(snapshot.activeExcavationHyperloopLine?.id, 'l2');
    });

    test(
      'ConquestFusionReactor model serialization, calculations, copyWith and getters',
      () {
        const reactor = ConquestFusionReactor(
          id: 'reactor_test',
          name: 'Test Tokamak',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          outputMegawatts: 400.0,
          targetMegawatts: 1000.0,
          magneticContainment: 60.0,
          plasmaCoresLoaded: 1,
          isOverdriveActive: false,
        );

        expect(reactor.outputProgressRatio, closeTo(0.4, 0.001));
        expect(reactor.isReadyForSurge, isFalse);
        expect(reactor.containmentRatio, closeTo(0.6, 0.001));
        expect(reactor.statusBadgeText, 'ZÁŽEH FÚZE (40%)');
        expect(reactor.statusColorHex, '#A855F7');

        final json = reactor.toJson();
        final restored = ConquestFusionReactor.fromJson(json);
        expect(restored.id, reactor.id);
        expect(restored.name, reactor.name);
        expect(restored.outputMegawatts, 400.0);
        expect(restored.magneticContainment, 60.0);
        expect(restored.plasmaCoresLoaded, 1);

        final ready = reactor.copyWith(
          outputMegawatts: 1000.0,
          isOverdriveActive: true,
        );
        expect(ready.outputProgressRatio, 1.0);
        expect(ready.isReadyForSurge, isTrue);
        expect(ready.statusBadgeText, 'OVERDRIVE (1000 MW)');
        expect(ready.statusColorHex, '#EC4899');
      },
    );

    test(
      'initializes default fusion reactors correctly (4 sector tokamaks)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final reactors = await MapConquestSeasonService.getFusionReactors();
        expect(reactors.length, 4);
        expect(reactors.any((r) => r.id == 'reactor_alfa'), isTrue);
        expect(reactors.any((r) => r.id == 'reactor_beta'), isTrue);
        expect(reactors.any((r) => r.id == 'reactor_gamma'), isTrue);
        expect(reactors.any((r) => r.id == 'reactor_delta'), isTrue);

        final alfa = reactors.firstWhere((r) => r.id == 'reactor_alfa');
        expect(alfa.outputMegawatts, 450.0);
        expect(alfa.magneticContainment, 65.0);
        expect(alfa.plasmaCoresLoaded, 1);
      },
    );

    test(
      'MapConquestSeasonService processes offline workout to generate fusion megawatts and containment',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Workout: 4.0 km with fast tempo (pace 4.5 min/km <= 5.0)
        // Generates: 4.0 * 25.0 + 50.0 (tempo bonus) = 150.0 MW
        // Containment gain: 4.0 * 5.0 = +20%
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 4.0,
          avgPaceMinKm: 4.5,
        );

        expect(debrief.fusionMegawattsGenerated, 150.0);
        expect(debrief.fusionMegawattsRounded, 150);

        final reactors = await MapConquestSeasonService.getFusionReactors();
        final alfa = reactors.firstWhere((r) => r.id == 'reactor_alfa');
        expect(
          alfa.outputMegawatts,
          closeTo(600.0, 0.001),
        ); // 450 + 150 = 600 MW
        expect(alfa.magneticContainment, closeTo(85.0, 0.001)); // 65 + 20 = 85%
      },
    );

    test(
      'MapConquestSeasonService inserts plasma core from geothermal drill into fusion reactor',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Default drills: drill_alfa has 1 plasma core, drill_gamma has 1 plasma core (total 2)
        final drillsBefore =
            await MapConquestSeasonService.getGeothermalDrills();
        final coresBefore = drillsBefore.fold<int>(
          0,
          (sum, d) => sum + d.plasmaCoresExtracted,
        );
        expect(coresBefore, 2);

        final initialCrystals =
            await MapConquestSeasonService.getNanoCrystals();

        // Insert core into reactor_beta (initial 250 MW, containment 50%)
        final result =
            await MapConquestSeasonService.insertPlasmaCoreIntoReactor(
              'reactor_beta',
            );
        expect(result['success'], isTrue);
        expect(result['newMegawatts'], 500.0); // 250 + 250
        expect(result['newContainment'], 75.0); // 50 + 25

        final crystalsAfter = await MapConquestSeasonService.getNanoCrystals();
        expect(crystalsAfter, initialCrystals + 100);

        final drillsAfter =
            await MapConquestSeasonService.getGeothermalDrills();
        final coresAfter = drillsAfter.fold<int>(
          0,
          (sum, d) => sum + d.plasmaCoresExtracted,
        );
        expect(coresAfter, 1);

        // Insert another core into reactor_gamma
        final result2 =
            await MapConquestSeasonService.insertPlasmaCoreIntoReactor(
              'reactor_gamma',
            );
        expect(result2['success'], isTrue);

        // Now all cores are used (0 remain). Attempting another insertion should fail gracefully
        final result3 =
            await MapConquestSeasonService.insertPlasmaCoreIntoReactor(
              'reactor_beta',
            );
        expect(result3['success'], isFalse);
        expect(
          result3['reason'],
          contains('Nemáš žádná dostupná plazmová jádra'),
        );
      },
    );

    test(
      'MapConquestSeasonService triggers fusion surge, disarms active sieges, fortifies sector and charges war chest',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Prepare reactor_delta to be at 1000 MW (ready for surge)
        final reactors = await MapConquestSeasonService.getFusionReactors();
        final deltaIdx = reactors.indexWhere((r) => r.id == 'reactor_delta');
        reactors[deltaIdx] = reactors[deltaIdx].copyWith(
          outputMegawatts: 1000.0,
          isOverdriveActive: true,
        );
        await MapConquestSeasonService.saveFusionReactors(reactors);

        final initialCrystals =
            await MapConquestSeasonService.getNanoCrystals();
        final initialWarChest =
            await MapConquestSeasonService.getWarChestCharge();
        expect(initialWarChest, 45);

        // Trigger fusion surge
        final result = await MapConquestSeasonService.triggerFusionSurge(
          'reactor_delta',
        );
        expect(result['success'], isTrue);
        expect(result['crystalsAwarded'], 350);
        expect(result['warChestCharged'], 40);
        expect(result['shieldHours'], 96);

        // Verify crystals and war chest charge
        final crystalsAfter = await MapConquestSeasonService.getNanoCrystals();
        final warChestAfter =
            await MapConquestSeasonService.getWarChestCharge();
        expect(crystalsAfter, initialCrystals + 350);
        expect(
          warChestAfter,
          100,
        ); // 45 + 30 (siege defense) + 40 (surge) clamped to 100

        // Verify siege in delta was disarmed
        final defendedSieges =
            await MapConquestSeasonService.getDefendedSieges();
        expect(defendedSieges.contains('siege_delta'), isTrue);

        // Verify sector delta fortification
        final fortified = await MapConquestSeasonService.getFortifiedSectors();
        expect(fortified.containsKey('delta'), isTrue);

        // Verify reactor reset to baseline sustaining output (200 MW)
        final reactorsAfter =
            await MapConquestSeasonService.getFusionReactors();
        final deltaAfter = reactorsAfter.firstWhere(
          (r) => r.id == 'reactor_delta',
        );
        expect(deltaAfter.outputMegawatts, 200.0);
        expect(deltaAfter.totalOverdriveSurges, 1);
        expect(deltaAfter.lastSurgeAt, isNotNull);

        // Attempting to trigger again immediately should fail because output is 200 MW (< 1000 MW)
        final surgeAgain = await MapConquestSeasonService.triggerFusionSurge(
          'reactor_delta',
        );
        expect(surgeAgain['success'], isFalse);
        expect(surgeAgain['reason'], contains('1000 MW'));
      },
    );

    test(
      'MapConquestSeasonSnapshot integrates fusion reactors and computes getters accurately',
      () {
        const reactors = [
          ConquestFusionReactor(
            id: 'r1',
            name: 'Reactor 1',
            sectorId: 'alfa',
            sectorName: 'Sektor Alfa',
            outputMegawatts: 1000.0,
            targetMegawatts: 1000.0,
            isOverdriveActive: true,
          ),
          ConquestFusionReactor(
            id: 'r2',
            name: 'Reactor 2',
            sectorId: 'beta',
            sectorName: 'Sektor Beta',
            outputMegawatts: 350.0,
            targetMegawatts: 1000.0,
            isOverdriveActive: false,
          ),
        ];

        final snapshot = MapConquestSeasonService().build(
          routes: const [],
          scopeLabel: 'Test',
          fusionReactors: reactors,
        );

        expect(snapshot.fusionReactors.length, 2);
        expect(snapshot.activeOverdriveReactorsCount, 1);
        expect(snapshot.totalFusionMegawatts, 1350.0);
        expect(snapshot.hasReactorReadyForSurge, isTrue);
        expect(snapshot.primaryFusionReactor?.id, 'r1');
      },
    );

    test(
      'ConquestForwardBase model: getters, progress, serialization, copyWith, tier labels',
      () {
        const base = ConquestForwardBase(
          id: 'fob_test',
          name: 'Testovací Základna',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          tier: 1,
          constructionPoints: 150.0,
          targetConstructionPoints: 300.0,
          garrisonStrength: 2,
          dailyYieldNanoCrystals: 120,
          activeModule: 'radar_beacon',
          iconEmoji: '🏰',
        );

        expect(base.constructionProgressRatio, 0.5);
        expect(base.isReadyToUpgrade, isFalse);
        expect(base.isMaxTier, isFalse);
        expect(base.tierTitle, 'Předsunutá hlídka');
        expect(base.statusBadgeText, contains('50%'));
        expect(base.statusColorHex, '#38BDF8');
        expect(base.activeModuleDescription, contains('+15%'));
        expect(base.garrisonDefenders, 2);
        expect(base.canClaimDividends, isTrue);

        final json = base.toJson();
        final fromJson = ConquestForwardBase.fromJson(json);

        expect(fromJson.id, 'fob_test');
        expect(fromJson.name, 'Testovací Základna');
        expect(fromJson.tier, 1);
        expect(fromJson.constructionPoints, 150.0);
        expect(fromJson.targetConstructionPoints, 300.0);
        expect(fromJson.garrisonStrength, 2);
        expect(fromJson.dailyYieldNanoCrystals, 120);
        expect(fromJson.activeModule, 'radar_beacon');

        // Test copyWith and tier progression
        final upgraded = base.copyWith(
          tier: 4,
          constructionPoints: 1200.0,
          targetConstructionPoints: 1200.0,
        );
        expect(upgraded.isMaxTier, isTrue);
        expect(upgraded.isReadyToUpgrade, isFalse);
        expect(upgraded.tierTitle, 'Apex Pevnost');
        expect(upgraded.statusColorHex, '#F59E0B');
      },
    );

    test(
      'Forward Bases service defaults: loads 4 regional FOBs with correct tiers',
      () async {
        SharedPreferences.setMockInitialValues({});

        final bases = await MapConquestSeasonService.getForwardBases();
        expect(bases.length, 4);

        final alfa = bases.firstWhere((b) => b.id == 'fob_alfa');
        expect(alfa.name, 'Předsunutá základna Valkýra');
        expect(alfa.sectorId, 'alfa');
        expect(alfa.tier, 1);
        expect(alfa.garrisonStrength, 2);

        final gamma = bases.firstWhere((b) => b.id == 'fob_gamma');
        expect(gamma.name, 'Vysokohorská pevnost Titan-Peak');
        expect(gamma.sectorId, 'gamma');
        expect(gamma.tier, 2);
        expect(gamma.garrisonStrength, 4);
        expect(gamma.activeModule, 'defense_turret');
      },
    );

    test(
      'Offline workout accumulates FOB construction points and auto-upgrades base',
      () async {
        SharedPreferences.setMockInitialValues({});

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 10.0,
          durationSeconds: 3000, // 5:00 min/km pace qualifies for pace bonus
        );

        expect(debrief.baseConstructionPoints, greaterThan(0.0));
        expect(debrief.baseConstructionPointsRounded, greaterThan(0));
        expect(debrief.upgradedBaseName, 'Předsunutá základna Valkýra');
        expect(debrief.upgradedBaseTier, 2);

        final bases = await MapConquestSeasonService.getForwardBases();
        final alfa = bases.firstWhere((b) => b.id == 'fob_alfa');
        expect(alfa.tier, 2);
        expect(alfa.garrisonStrength, 4);
        expect(alfa.targetConstructionPoints, 600.0);
      },
    );

    test(
      'Upgrade Forward Base lifecycle: increases tier, awards nanocrystals & fortifies sector',
      () async {
        final readyBase = const ConquestForwardBase(
          id: 'fob_alfa',
          name: 'Předsunutá základna Valkýra',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          tier: 1,
          constructionPoints: 350.0,
          targetConstructionPoints: 300.0,
          garrisonStrength: 2,
          dailyYieldNanoCrystals: 120,
        );

        SharedPreferences.setMockInitialValues({
          'conquest_forward_bases_v1': jsonEncode([readyBase.toJson()]),
          'conquest_nano_crystals_v1': 100,
        });

        final result = await MapConquestSeasonService.upgradeForwardBase(
          'fob_alfa',
        );
        expect(result['success'], isTrue);
        expect(result['newTier'], 2);
        expect(result['crystalsAwarded'], 500); // 250 * 2 = 500

        final crystals = await MapConquestSeasonService.getNanoCrystals();
        expect(crystals, 600); // 100 + 500 = 600

        final fortified = await MapConquestSeasonService.getFortifiedSectors();
        expect(fortified.containsKey('alfa'), isTrue);

        final bases = await MapConquestSeasonService.getForwardBases();
        final updated = bases.firstWhere((b) => b.id == 'fob_alfa');
        expect(updated.tier, 2);
        expect(updated.garrisonStrength, 4);
        expect(updated.targetConstructionPoints, 600.0);
      },
    );

    test(
      'Claim Forward Base daily dividends: awards crystals and enforces 18h cooldown',
      () async {
        final base = const ConquestForwardBase(
          id: 'fob_alfa',
          name: 'Předsunutá základna Valkýra',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          tier: 1,
          dailyYieldNanoCrystals: 120,
        );

        SharedPreferences.setMockInitialValues({
          'conquest_forward_bases_v1': jsonEncode([base.toJson()]),
          'conquest_nano_crystals_v1': 50,
        });

        // First claim should succeed
        final claim1 = await MapConquestSeasonService.claimBaseDividends(
          'fob_alfa',
        );
        expect(claim1['success'], isTrue);
        expect(claim1['dividends'], 120);

        final crystals = await MapConquestSeasonService.getNanoCrystals();
        expect(crystals, 170); // 50 + 120 = 170

        // Immediate second claim should fail due to cooldown
        final claim2 = await MapConquestSeasonService.claimBaseDividends(
          'fob_alfa',
        );
        expect(claim2['success'], isFalse);
        expect(claim2['reason'], contains('18h'));
      },
    );

    test('MapConquestSeasonSnapshot forward base metrics and getters', () {
      final bases = [
        const ConquestForwardBase(
          id: 'fob1',
          name: 'Base 1',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          tier: 2,
          constructionPoints: 600.0,
          targetConstructionPoints: 600.0,
          garrisonStrength: 4,
          dailyYieldNanoCrystals: 200,
        ),
        const ConquestForwardBase(
          id: 'fob2',
          name: 'Base 2',
          sectorId: 'beta',
          sectorName: 'Sektor Beta',
          tier: 1,
          constructionPoints: 100.0,
          targetConstructionPoints: 300.0,
          garrisonStrength: 2,
          dailyYieldNanoCrystals: 120,
        ),
      ];

      final snapshot = MapConquestSeasonService().build(
        routes: const [],
        scopeLabel: 'Test',
        forwardBases: bases,
      );

      expect(snapshot.forwardBases.length, 2);
      expect(snapshot.upgradedBasesCount, 1);
      expect(snapshot.readyToUpgradeBasesCount, 1);
      expect(snapshot.hasBaseReadyToUpgrade, isTrue);
      expect(snapshot.totalBaseGarrisonDefenders, 6);
      expect(snapshot.totalBaseDailyDividends, 320);
      expect(snapshot.primaryForwardBase?.id, 'fob1');
    });

    test(
      'ConquestRegionalWonder serialization, copyWith and progress calculation getters',
      () {
        final wonder = ConquestRegionalWonder(
          id: 'wonder_test',
          title: 'Megaprojekt Alfa',
          districtId: 'dist_a',
          districtName: 'Okres Alfa',
          iconEmoji: '🗼',
          targetDistanceKm: 100.0,
          currentDistanceKm: 50.0,
          targetElevationM: 1000.0,
          currentElevationM: 500.0,
          targetFastWorkouts: 10,
          currentFastWorkouts: 5,
          isCompleted: false,
          passivePerkDescription: '-50% samovolný rozpad sektorů',
          crystalsInvested: 200,
        );

        final json = wonder.toJson();
        final fromJson = ConquestRegionalWonder.fromJson(json);

        expect(fromJson.id, wonder.id);
        expect(fromJson.title, wonder.title);
        expect(fromJson.districtId, wonder.districtId);
        expect(fromJson.districtName, wonder.districtName);
        expect(fromJson.iconEmoji, '🗼');
        expect(fromJson.targetDistanceKm, 100.0);
        expect(fromJson.currentDistanceKm, 50.0);
        expect(fromJson.targetElevationM, 1000.0);
        expect(fromJson.currentElevationM, 500.0);
        expect(fromJson.targetFastWorkouts, 10);
        expect(fromJson.currentFastWorkouts, 5);
        expect(fromJson.isCompleted, isFalse);
        expect(
          fromJson.passivePerkDescription,
          '-50% samovolný rozpad sektorů',
        );
        expect(fromJson.crystalsInvested, 200);

        // Ratios
        expect(wonder.distanceProgressRatio, closeTo(0.5, 0.001));
        expect(wonder.elevationProgressRatio, closeTo(0.5, 0.001));
        expect(wonder.fastWorkoutsProgressRatio, closeTo(0.5, 0.001));
        expect(wonder.constructionProgressRatio, closeTo(0.5, 0.001));
        expect(wonder.isReadyToComplete, isFalse);
        expect(wonder.statusBadgeText, 'VÝSTAVBA (50%)');
        expect(wonder.statusColorHex, '#8B5CF6');
        expect(wonder.progressSummary, contains('50.0 / 100 km'));

        // Ready to complete
        final readyWonder = wonder.copyWith(
          currentDistanceKm: 100.0,
          currentElevationM: 1000.0,
          currentFastWorkouts: 10,
        );
        expect(readyWonder.isReadyToComplete, isTrue);
        expect(readyWonder.constructionProgressRatio, 1.0);
        expect(readyWonder.statusBadgeText, 'PŘIPRAVENO K DOKONČENÍ');
        expect(readyWonder.statusColorHex, '#10B981');

        // Completed
        final completedWonder = readyWonder.copyWith(
          isCompleted: true,
          completedAt: DateTime(2026, 6, 1),
        );
        expect(completedWonder.statusBadgeText, 'DOKONČENÝ DIV REGIONU');
        expect(completedWonder.statusColorHex, '#F59E0B');
      },
    );

    test(
      'MapConquestSeasonService initializes 4 default regional wonders with distinct district megaprojects',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        final wonders = await MapConquestSeasonService.getRegionalWonders();
        expect(wonders.length, 4);

        final cleaner = wonders.firstWhere(
          (w) => w.id == 'wonder_atmospheric_cleaner',
        );
        final colosseum = wonders.firstWhere(
          (w) => w.id == 'wonder_tachyon_colosseum',
        );
        final aqueduct = wonders.firstWhere(
          (w) => w.id == 'wonder_hydro_aqueduct',
        );
        final elevator = wonders.firstWhere(
          (w) => w.id == 'wonder_space_elevator',
        );

        expect(cleaner.districtName, contains('Alfa'));
        expect(cleaner.targetDistanceKm, 100.0);
        expect(cleaner.targetElevationM, 1000.0);
        expect(cleaner.targetFastWorkouts, 0);

        expect(colosseum.districtName, contains('Beta'));
        expect(colosseum.targetDistanceKm, 80.0);
        expect(colosseum.targetFastWorkouts, 15);

        expect(aqueduct.districtName, contains('Delta'));
        expect(aqueduct.targetDistanceKm, 150.0);

        expect(elevator.districtName, contains('Gamma'));
        expect(elevator.targetDistanceKm, 200.0);
        expect(elevator.targetElevationM, 2000.0);
      },
    );

    test(
      'MapConquestSeasonService workout advances regional wonder construction and awards completion bonuses',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();

        // Configure a wonder close to completion
        final defaultWonders =
            await MapConquestSeasonService.getRegionalWonders();
        final nearFinishWonders = defaultWonders.map((w) {
          if (w.id == 'wonder_atmospheric_cleaner') {
            return w.copyWith(
              currentDistanceKm: 95.0,
              currentElevationM: 950.0,
            );
          }
          return w;
        }).toList();
        await MapConquestSeasonService.saveRegionalWonders(nearFinishWonders);

        // Workout that finishes the wonder (10 km > 5 km needed, 100m elev > 50m needed)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 10.0,
          durationSeconds: 3000,
          elevationGainM: 100.0,
          workoutTimestamp: DateTime(2026, 6, 15, 10, 0),
        );

        expect(debrief.wonderProgressContributedKm, 10.0);
        expect(debrief.completedWonderTitle, contains('Atmosférického'));
        expect(debrief.celebratoryMessage, contains('REGIONÁLNÍ DIV DOKONČEN'));

        final wondersAfter =
            await MapConquestSeasonService.getRegionalWonders();
        final cleanerAfter = wondersAfter.firstWhere(
          (w) => w.id == 'wonder_atmospheric_cleaner',
        );
        expect(cleanerAfter.isCompleted, isTrue);
        expect(cleanerAfter.completedAt, isNotNull);
        expect(cleanerAfter.currentDistanceKm, 100.0);
        expect(cleanerAfter.currentElevationM, 1000.0);
      },
    );

    test(
      'MapConquestSeasonService investInWonder checks crystals, advances progress and completes wonder if targets met',
      () async {
        SharedPreferences.setMockInitialValues({});
        await (await SharedPreferences.getInstance()).clear();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('conquest_nano_crystals_v1', 50);

        // Attempt invest with 50 crystals (< 200 needed) -> fails
        final failResult = await MapConquestSeasonService.investInWonder(
          'wonder_hydro_aqueduct',
        );
        expect(failResult['success'], isFalse);
        expect(failResult['reason'], contains('Nedostatek nanokrystalů'));

        // Add 400 crystals -> 450 total
        await MapConquestSeasonService.addNanoCrystals(400);

        // Invest 200 crystals
        final successResult = await MapConquestSeasonService.investInWonder(
          'wonder_hydro_aqueduct',
        );
        expect(successResult['success'], isTrue);
        expect(successResult['wonderTitle'], contains('Akvadukt'));
        expect(successResult['newDistanceKm'], 75.0);

        final balance = await MapConquestSeasonService.getNanoCrystals();
        expect(balance, 250);

        final wondersAfter =
            await MapConquestSeasonService.getRegionalWonders();
        final aqueductAfter = wondersAfter.firstWhere(
          (w) => w.id == 'wonder_hydro_aqueduct',
        );
        expect(aqueductAfter.currentDistanceKm, 75.0);
        expect(aqueductAfter.crystalsInvested, 200);
      },
    );

    test(
      'MapConquestSeasonSnapshot integrates regional wonders and computes getters correctly',
      () {
        final wonders = <ConquestRegionalWonder>[
          const ConquestRegionalWonder(
            id: 'w1',
            title: 'Div 1',
            districtId: 'd1',
            districtName: 'Okres 1',
            iconEmoji: '🏛️',
            targetDistanceKm: 100.0,
            currentDistanceKm: 100.0,
            isCompleted: true,
            passivePerkDescription: 'Perk 1',
          ),
          const ConquestRegionalWonder(
            id: 'w2',
            title: 'Div 2',
            districtId: 'd2',
            districtName: 'Okres 2',
            iconEmoji: '🗼',
            targetDistanceKm: 100.0,
            currentDistanceKm: 50.0,
            isCompleted: false,
            passivePerkDescription: 'Perk 2',
          ),
          const ConquestRegionalWonder(
            id: 'w3',
            title: 'Div 3',
            districtId: 'd3',
            districtName: 'Okres 3',
            iconEmoji: '🚀',
            targetDistanceKm: 100.0,
            currentDistanceKm: 100.0,
            isCompleted: false,
            passivePerkDescription: 'Perk 3',
          ),
        ];

        final snapshot = MapConquestSeasonService().build(
          routes: const [],
          scopeLabel: 'Test',
          regionalWonders: wonders,
        );

        expect(snapshot.regionalWonders.length, 3);
        expect(snapshot.completedWondersCount, 1);
        expect(snapshot.underConstructionWondersCount, 2);
        expect(snapshot.hasAnyWonderCompleted, isTrue);
        expect(snapshot.hasWonderReadyToComplete, isTrue);
        expect(snapshot.primaryRegionalWonder?.id, 'w3');
      },
    );

    test(
      'ConquestChronoRift model properties, serialization, and status getters',
      () {
        final now = DateTime.now();
        final activeRift = ConquestChronoRift(
          id: 'r1',
          title: 'Tachyonová Trhlina',
          sectorId: 'alfa',
          sectorName: 'Sektor Alfa',
          description: 'Bleskový běh',
          temporalDistortionLore: 'Dilatační vlna',
          iconEmoji: '⚡',
          themeColorHex: '#38BDF8',
          requirementType: ChronoRiftRequirementType.paceUnderThreshold,
          requirementValue: 4.75,
          requirementDescription: 'Tempo pod 4:45 min/km',
          crystalReward: 350,
          temporalPerkDescription: '+50% paliva',
          expiresAt: now.add(const Duration(hours: 10)),
          isStabilized: false,
        );

        expect(activeRift.isActive, isTrue);
        expect(activeRift.isExpired, isFalse);
        expect(activeRift.hoursRemaining.round(), 10);
        expect(activeRift.statusBadgeText, contains('AKTIVNÍ'));
        expect(activeRift.statusColorHex, '#38BDF8');

        // JSON serialization
        final json = activeRift.toJson();
        final fromJson = ConquestChronoRift.fromJson(json);
        expect(fromJson.id, 'r1');
        expect(
          fromJson.requirementType,
          ChronoRiftRequirementType.paceUnderThreshold,
        );
        expect(fromJson.bonusRewardCrystals, 350);

        // Stabilized rift
        final stabilizedRift = activeRift.copyWith(
          isStabilized: true,
          stabilizedAt: now,
        );
        expect(stabilizedRift.isActive, isFalse);
        expect(stabilizedRift.statusBadgeText, 'STABILIZOVÁNO');
        expect(stabilizedRift.statusColorHex, '#10B981');

        // Expired rift
        final expiredRift = activeRift.copyWith(
          expiresAt: now.subtract(const Duration(hours: 2)),
        );
        expect(expiredRift.isActive, isFalse);
        expect(expiredRift.isExpired, isTrue);
        expect(expiredRift.statusBadgeText, 'KOLAPS TRHLINY');
        expect(expiredRift.statusColorHex, '#EF4444');
      },
    );

    test(
      'Chrono-Rift service lifecycle: defaults, reopening with crystals',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 50,
        });

        // 1. Initially loads 4 default rifts
        final rifts = await MapConquestSeasonService.getChronoRifts();
        expect(rifts.length, 4);
        expect(rifts.first.id, 'rift_tachyon_warp');
        expect(rifts.first.isActive, isTrue);

        // 2. Cannot reopen active rift
        final reopenActive = await MapConquestSeasonService.reopenChronoRift(
          'rift_tachyon_warp',
        );
        expect(reopenActive['success'], isFalse);
        expect(reopenActive['reason'], 'Tato trhlina je již aktivní');

        // 3. Mark rift as expired
        final expiredRifts = List<ConquestChronoRift>.from(rifts);
        expiredRifts[0] = expiredRifts[0].copyWith(
          expiresAt: DateTime.now().subtract(const Duration(hours: 5)),
        );
        await MapConquestSeasonService.saveChronoRifts(expiredRifts);

        // 4. Cannot reopen when insufficient crystals (has 50, needs 150)
        final reopenFailedLowCrystals =
            await MapConquestSeasonService.reopenChronoRift(
              'rift_tachyon_warp',
            );
        expect(reopenFailedLowCrystals['success'], isFalse);
        expect(
          reopenFailedLowCrystals['reason'],
          contains('Nedostatek nanokrystalů'),
        );

        // 5. Add crystals and reopen successfully
        await MapConquestSeasonService.addNanoCrystals(
          200,
        ); // balance becomes 250
        final reopenSuccess = await MapConquestSeasonService.reopenChronoRift(
          'rift_tachyon_warp',
        );
        expect(reopenSuccess['success'], isTrue);
        expect(reopenSuccess['riftTitle'], 'Tachyonová Dilatační Trhlina');

        final balanceAfter = await MapConquestSeasonService.getNanoCrystals();
        expect(balanceAfter, 100); // 250 - 150 = 100

        final updatedRifts = await MapConquestSeasonService.getChronoRifts();
        expect(updatedRifts.first.isActive, isTrue);
        expect(updatedRifts.first.isStabilized, isFalse);
      },
    );

    test(
      'Chrono-Rift workout stabilization awards crystals and debrief report',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 100,
        });

        // Reset to default rifts
        final rifts = await MapConquestSeasonService.getChronoRifts();
        await MapConquestSeasonService.saveChronoRifts(rifts);

        // Fast workout: 2.0 km in 480s (8 min) => pace 4.0 min/km (satisfies paceUnderThreshold <= 4.75)
        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 2.0,
          durationSeconds: 480, // 8 min => 4.0 min/km
          elevationGainM: 20.0,
          workoutTimestamp: DateTime.now(),
        );

        expect(debrief.hasChronoRiftStabilized, isTrue);
        expect(
          debrief.stabilizedChronoRiftTitle,
          'Tachyonová Dilatační Trhlina',
        );
        expect(debrief.chronoRiftRewardCrystals, 350);
        expect(
          debrief.celebratoryMessage,
          contains('CHRONO-TRHLINA STABILIZOVÁNA'),
        );

        final updatedRifts = await MapConquestSeasonService.getChronoRifts();
        final tachyonRift = updatedRifts.firstWhere(
          (r) => r.id == riftTachyonWarpId,
        );
        expect(tachyonRift.isStabilized, isTrue);
        expect(tachyonRift.isActive, isFalse);

        // Next workout: Mountain workout with elevation 180m => satisfies elevationClimb >= 150m
        final mountainDebrief =
            await MapConquestSeasonService.processOfflineWorkout(
              distanceKm: 4.0,
              durationSeconds: 1800, // slower pace (7.5 min/km), but 180m climb
              elevationGainM: 180.0,
              workoutTimestamp: DateTime.now(),
            );

        expect(mountainDebrief.hasChronoRiftStabilized, isTrue);
        expect(
          mountainDebrief.stabilizedChronoRiftTitle,
          'Gravitační Singularita Horizontu',
        );
        expect(mountainDebrief.chronoRiftRewardCrystals, 400);
      },
    );

    test('MapConquestSeasonSnapshot Chrono-Rift getters integration', () {
      final now = DateTime.now();
      final rifts = <ConquestChronoRift>[
        ConquestChronoRift(
          id: 'r1',
          title: 'Trhlina 1',
          sectorId: 's1',
          sectorName: 'Sektor 1',
          description: 'Popis 1',
          temporalDistortionLore: 'Lore 1',
          iconEmoji: '⚡',
          themeColorHex: '#38BDF8',
          requirementType: ChronoRiftRequirementType.paceUnderThreshold,
          requirementValue: 4.5,
          requirementDescription: 'Tempo',
          crystalReward: 350,
          temporalPerkDescription: 'Bonus 1',
          expiresAt: now.add(const Duration(hours: 12)),
          isStabilized: false,
        ),
        ConquestChronoRift(
          id: 'r2',
          title: 'Trhlina 2',
          sectorId: 's2',
          sectorName: 'Sektor 2',
          description: 'Popis 2',
          temporalDistortionLore: 'Lore 2',
          iconEmoji: '⛰️',
          themeColorHex: '#A855F7',
          requirementType: ChronoRiftRequirementType.elevationClimb,
          requirementValue: 100.0,
          requirementDescription: 'Výška',
          crystalReward: 400,
          temporalPerkDescription: 'Bonus 2',
          expiresAt: now.subtract(const Duration(hours: 1)),
          isStabilized: true,
        ),
      ];

      final snapshot = MapConquestSeasonService().build(
        routes: const [],
        scopeLabel: 'Test',
        chronoRifts: rifts,
      );

      expect(snapshot.chronoRifts.length, 2);
      expect(snapshot.activeChronoRiftsCount, 1);
      expect(snapshot.stabilizedChronoRiftsCount, 1);
      expect(snapshot.hasActiveChronoRift, isTrue);
      expect(snapshot.primaryChronoRift?.id, 'r1');
    });

    test('ConquestExoModule model: serialization, progress, and getters', () {
      const module = ConquestExoModule(
        id: 'module_test',
        name: 'Testovací Kinetický Píst',
        iconEmoji: '⛰️',
        description: 'Zvyšuje výkon.',
        level: 2,
        calibrationXp: 150,
        calibrationTargetXp: 300,
        bonusPerkDescription: '+30% kinetické síly',
        colorHex: '#38BDF8',
      );

      expect(module.isMaxLevel, isFalse);
      expect(module.calibrationProgress, closeTo(0.5, 0.001));
      expect(module.upgradeCostCrystals, 360);
      expect(module.levelBadgeText, 'ÚROVEŇ 2 / 5');

      final json = module.toJson();
      final fromJson = ConquestExoModule.fromJson(json);

      expect(fromJson.id, module.id);
      expect(fromJson.name, module.name);
      expect(fromJson.level, 2);
      expect(fromJson.calibrationXp, 150);
      expect(fromJson.calibrationTargetXp, 300);
      expect(fromJson.bonusPerkDescription, module.bonusPerkDescription);
      expect(fromJson.colorHex, '#38BDF8');

      final maxed = module.copyWith(level: 5, calibrationXp: 1000);
      expect(maxed.isMaxLevel, isTrue);
      expect(maxed.calibrationProgress, 1.0);
      expect(maxed.levelBadgeText, 'ÚROVEŇ 5 / 5');
    });

    test(
      'ConquestExoChassis model: serialization, tier ascension, and Overdrive state',
      () {
        final now = DateTime.now();
        final chassis = ConquestExoChassis(
          id: 'chassis_prime',
          name: 'Kinetický Bio-Mech Exoskeleton',
          tier: 1,
          modules: const [
            ConquestExoModule(
              id: 'm1',
              name: 'Píst 1',
              iconEmoji: '⚡',
              description: 'D1',
              level: 2,
              calibrationXp: 50,
              calibrationTargetXp: 200,
              bonusPerkDescription: 'B1',
            ),
            ConquestExoModule(
              id: 'm2',
              name: 'Píst 2',
              iconEmoji: '🌀',
              description: 'D2',
              level: 3,
              calibrationXp: 100,
              calibrationTargetXp: 400,
              bonusPerkDescription: 'B2',
            ),
          ],
          plasmaCoresInstalled: 1,
          overdriveActivationsCount: 2,
          isOverdriveActive: true,
          overdriveExpiresAt: now.add(const Duration(hours: 12)),
        );

        expect(chassis.tierTitle, 'Apex-Scout Mk.I');
        expect(chassis.totalModuleLevels, 5);
        expect(chassis.averageModuleLevel, 2.5);
        expect(chassis.canAscendTier, isTrue);
        expect(chassis.isOverdriveCurrentlyActive, isTrue);
        expect(chassis.tierColorHex, '#38BDF8');
        expect(chassis.statusBadgeText, '⚡ OVERDRIVE AKTIVNÍ');

        final json = chassis.toJson();
        final fromJson = ConquestExoChassis.fromJson(json);

        expect(fromJson.id, chassis.id);
        expect(fromJson.tier, 1);
        expect(fromJson.modules.length, 2);
        expect(fromJson.plasmaCoresInstalled, 1);
        expect(fromJson.overdriveActivationsCount, 2);
        expect(fromJson.isOverdriveActive, isTrue);
        expect(fromJson.isOverdriveCurrentlyActive, isTrue);

        final expiredChassis = chassis.copyWith(
          overdriveExpiresAt: now.subtract(const Duration(hours: 1)),
        );
        expect(expiredChassis.isOverdriveCurrentlyActive, isFalse);
        expect(expiredChassis.statusBadgeText, 'Apex-Scout Mk.I');
      },
    );

    test(
      'MapConquestSeasonService: Exo-Chassis defaults, module upgrading, and tier ascension',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 1000,
        });

        final initialChassis = await MapConquestSeasonService.getExoChassis();
        expect(initialChassis.tier, 1);
        expect(initialChassis.modules.length, 4);
        expect(initialChassis.modules.every((m) => m.level == 1), isTrue);
        expect(initialChassis.totalModuleLevels, 4);

        final result = await MapConquestSeasonService.upgradeExoModule(
          'module_hill_pistons',
        );
        expect(result['success'], isTrue);
        expect(result['newLevel'], 2);

        final crystalsAfter = await MapConquestSeasonService.getNanoCrystals();
        expect(crystalsAfter, 1000 - 180);

        final chassisAfter = await MapConquestSeasonService.getExoChassis();
        expect(chassisAfter.totalModuleLevels, 5);
        expect(chassisAfter.tier, 2);
        expect(chassisAfter.tierTitle, 'Titan-Stryder Mk.II');
      },
    );

    test(
      'MapConquestSeasonService: upgrades module using Precursor Plasma Core from geothermal drills',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 50,
          'conquest_geothermal_drills_v1': jsonEncode([
            {
              'id': 'drill_vulcan_core',
              'name': 'Hlubinný vrt',
              'sectorId': 'gamma',
              'sectorName': 'Sektor Gamma',
              'currentDepthMeters': 600.0,
              'targetDepthMeters': 1200.0,
              'tier': 2,
              'coreTemperatureCelsius': 400.0,
              'plasmaCoresExtracted': 2,
              'dailyYieldNanoCrystals': 120,
              'isOverheated': false,
              'bonusDescription': 'Test drill',
            },
          ]),
        });

        final result = await MapConquestSeasonService.upgradeExoModule(
          'module_aero_fairing',
          usePlasmaCore: true,
        );

        expect(result['success'], isTrue);
        expect(result['newLevel'], 2);

        final chassis = await MapConquestSeasonService.getExoChassis();
        expect(chassis.plasmaCoresInstalled, 1);

        final drills = await MapConquestSeasonService.getGeothermalDrills();
        expect(drills.first.plasmaCoresExtracted, 1);
      },
    );

    test(
      'MapConquestSeasonService: triggers Overdrive and deducts crystals',
      () async {
        SharedPreferences.setMockInitialValues({
          'conquest_nano_crystals_v1': 300,
        });

        final result = await MapConquestSeasonService.triggerExoOverdrive();
        expect(result['success'], isTrue);

        final chassis = await MapConquestSeasonService.getExoChassis();
        expect(chassis.isOverdriveActive, isTrue);
        expect(chassis.isOverdriveCurrentlyActive, isTrue);
        expect(chassis.overdriveActivationsCount, 1);

        final crystals = await MapConquestSeasonService.getNanoCrystals();
        expect(crystals, 300 - 120);

        final retryResult =
            await MapConquestSeasonService.triggerExoOverdrive();
        expect(retryResult['success'], isFalse);
        expect(retryResult['reason'], contains('již aktivní'));
      },
    );

    test(
      'MapConquestSeasonService: processOfflineWorkout accumulates calibration XP and triggers Overdrive',
      () async {
        SharedPreferences.setMockInitialValues({});

        final debrief = await MapConquestSeasonService.processOfflineWorkout(
          distanceKm: 10.5,
          durationSeconds: (10.5 * 4.33 * 60).round(),
          elevationGainM: 160.0,
          workoutTimestamp: DateTime(2026, 6, 15, 8, 30),
        );

        expect(debrief.hasExoChassisProgress, isTrue);
        expect(debrief.exoChassisXpGained, greaterThan(100));
        expect(debrief.isExoOverdriveTriggered, isTrue);

        final chassis = await MapConquestSeasonService.getExoChassis();
        expect(chassis.isOverdriveActive, isTrue);

        final hillPistons = chassis.modules.firstWhere(
          (m) => m.id == 'module_hill_pistons',
        );
        expect(hillPistons.calibrationXp, greaterThan(0));
      },
    );

    test(
      'MapConquestSeasonSnapshot integrates Exo-Chassis metrics properly',
      () {
        const chassis = ConquestExoChassis(
          id: 'c1',
          name: 'Suit Mk.3',
          tier: 3,
          modules: [
            ConquestExoModule(
              id: 'm1',
              name: 'M1',
              iconEmoji: '⚡',
              description: 'D1',
              level: 3,
              calibrationXp: 100,
              calibrationTargetXp: 600,
              bonusPerkDescription: 'P1',
            ),
            ConquestExoModule(
              id: 'm2',
              name: 'M2',
              iconEmoji: '🌀',
              description: 'D2',
              level: 4,
              calibrationXp: 200,
              calibrationTargetXp: 800,
              bonusPerkDescription: 'P2',
            ),
          ],
          plasmaCoresInstalled: 3,
          isOverdriveActive: false,
        );

        final snapshot = MapConquestSeasonService().build(
          routes: const [],
          scopeLabel: 'Test',
          exoChassis: chassis,
        );

        expect(snapshot.exoChassisTier, 3);
        expect(snapshot.exoChassisTierTitle, 'Chronos-Vanguard Mk.III');
        expect(snapshot.hasExoOverdriveActive, isFalse);
        expect(snapshot.installedPlasmaCoresCount, 3);
        expect(snapshot.totalExoModuleLevels, 7);
      },
    );

    group(
      'Offline Gameplay Systems (Mario Kart Gadgets, Hades Perks Draft, World Events, Sunday Grand Prix)',
      () {
        test(
          'tactical gadgets default library, purchase with nanocrystals and activation with expiry',
          () async {
            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 500,
            });

            final gadgets = await MapConquestSeasonService.getTacticalGadgets();
            expect(gadgets.length, 4);
            expect(gadgets.any((g) => g.type == 'emp_jammer'), isTrue);
            expect(gadgets.any((g) => g.type == 'tachyon_nitro'), isTrue);
            expect(gadgets.any((g) => g.type == 'kinetic_siphon'), isTrue);
            expect(gadgets.any((g) => g.type == 'decoy_flare'), isTrue);

            final result = await MapConquestSeasonService.buyAndActivateGadget(
              'gadget_emp_jammer',
              targetRivalId: 'rival_speed',
              targetRivalName: 'Viktor "Blesk" Kovář',
            );
            expect(result['success'], isTrue);
            expect(result['gadgetName'], 'EMP Rušička');

            final updated = await MapConquestSeasonService.getTacticalGadgets();
            final emp = updated.firstWhere((g) => g.id == 'gadget_emp_jammer');
            expect(emp.isActive, isTrue);
            expect(emp.isCurrentlyActive, isTrue);
            expect(emp.targetRivalId, 'rival_speed');

            final crystals = await MapConquestSeasonService.getNanoCrystals();
            expect(crystals, 350);
          },
        );

        test(
          'roguelite perk cards draft generation, deck management and cap at 4 cards',
          () async {
            SharedPreferences.setMockInitialValues({});

            final initial = await MapConquestSeasonService.getActivePerkCards();
            expect(initial.length, 3);

            final draft = MapConquestSeasonService.generatePerkDraft(seed: 42);
            expect(draft.length, 3);
            for (final card in draft) {
              expect(card.title, isNotEmpty);
              expect(card.bonusMultiplier, greaterThan(1.0));
            }

            final res1 = await MapConquestSeasonService.draftPerkCard(draft[0]);
            expect(res1['success'], isTrue);

            final res2 = await MapConquestSeasonService.draftPerkCard(draft[1]);
            expect(res2['success'], isTrue);

            final deck = await MapConquestSeasonService.getActivePerkCards();
            expect(deck.length, 4);
          },
        );

        test(
          'offline GPS world events proximity detection and reward collection on real route',
          () async {
            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 100,
            });

            final route = _loopRoute(
              'r1',
              DateTime(2026, 6, 1),
              50.0755,
              14.4378,
            );
            final events = await MapConquestSeasonService.getWorldEvents([
              route,
            ]);
            expect(events.isNotEmpty, isTrue);

            final targetEvent = events.first;
            expect(targetEvent.isCollected, isFalse);

            final passingPoints = [
              ll.LatLng(targetEvent.latitude, targetEvent.longitude),
            ];

            final collected =
                await MapConquestSeasonService.checkAndCollectWorldEvents(
                  passingPoints,
                  routes: [route],
                );
            expect(collected.length, 1);
            expect(collected.first.id, targetEvent.id);
            expect(collected.first.isCollected, isTrue);

            final crystals = await MapConquestSeasonService.getNanoCrystals();
            expect(crystals, 100 + targetEvent.rewardCrystals);
          },
        );

        test(
          'Sunday Grand Prix evaluates weekly leaderboard and coronation ceremony',
          () async {
            SharedPreferences.setMockInitialValues({});
            final service = MapConquestSeasonService();
            final snapshot = service.build(
              routes: const <GpsRoute>[],
              scopeLabel: 'Running',
            );

            final sundayEvening = DateTime(2026, 6, 7, 18, 30);
            final gpState =
                await MapConquestSeasonService.getSundayGrandPrixState(
                  snapshot.localRivals,
                  sundayEvening,
                );
            expect(gpState.isActive, isTrue);
            expect(
              gpState.getHoursRemaining(sundayEvening),
              greaterThanOrEqualTo(5),
            );
            expect(gpState.currentRank, inInclusiveRange(1, 4));

            final ceremony =
                await MapConquestSeasonService.claimGrandPrixCeremony();
            expect(ceremony['success'], isTrue);
            expect(ceremony['rewardCrystals'], greaterThan(0));
          },
        );

        test(
          'processOfflineWorkout integrates gadgets, perk draft, world events and Sunday GP bonus',
          () async {
            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 300,
            });

            final route = _loopRoute(
              'r1',
              DateTime(2026, 6, 1),
              50.0755,
              14.4378,
            );
            final events = await MapConquestSeasonService.getWorldEvents([
              route,
            ]);
            final targetEvent = events.first;

            final debrief =
                await MapConquestSeasonService.processOfflineWorkout(
                  distanceKm: 5.0,
                  durationSeconds: 1500,
                  workoutTimestamp: DateTime(2026, 6, 7, 19, 0),
                  routePoints: [
                    ll.LatLng(targetEvent.latitude, targetEvent.longitude),
                  ],
                );

            expect(debrief.distanceKm, 5.0);
            expect(debrief.hasSundayGrandPrixBonus, isTrue);
            expect(debrief.availablePerkDraft.length, 3);
            expect(
              debrief.collectedWorldEventTitles,
              contains(targetEvent.title),
            );
            expect(debrief.worldEventBonusCrystals, targetEvent.rewardCrystals);
            expect(debrief.celebratoryMessage, isNotEmpty);
          },
        );

        test(
          'ConquestKineticComboState model serialization, level names and flame colors',
          () {
            final now = DateTime.now();
            final combo = ConquestKineticComboState(
              currentStreakDays: 7,
              multiplier: 2.0,
              lastWorkoutDate: now,
              comboExpiresAt: now.add(const Duration(hours: 40)),
              freezeShieldsAvailable: 2,
              totalCombosCompleted: 4,
            );

            expect(combo.isComboActive, isTrue);
            expect(combo.comboLevelName, contains('Plazmové'));
            expect(combo.bonusPercentage, 100);
            expect(combo.flameEmoji, contains('🔥'));
            expect(combo.flameColorHex, '#A855F7');
            expect(combo.hoursRemainingToKeepCombo, greaterThanOrEqualTo(0));

            final json = combo.toJson();
            final decoded = ConquestKineticComboState.fromJson(json);
            expect(decoded.currentStreakDays, 7);
            expect(decoded.multiplier, 2.0);
            expect(decoded.freezeShieldsAvailable, 2);
            expect(decoded.totalCombosCompleted, 4);
          },
        );

        test('ConquestSectorBiomeAnomaly model serialization and getters', () {
          final now = DateTime.now();
          final anomaly = ConquestSectorBiomeAnomaly(
            id: 'test_anomaly',
            sectorId: 'sector_central',
            sectorName: 'Metropolitní distrikt',
            biomeType: 'Iontová bouře',
            title: 'Iontový výboj',
            description: 'Vysoké napětí v ulicích.',
            bonusEffectDescription: '+35% bonus Nanokrystalů',
            iconEmoji: '⚡',
            themeColorHex: '#F59E0B',
            modifierValue: 1.35,
            expiresAt: now.add(const Duration(hours: 24)),
          );

          expect(anomaly.isExpired, isFalse);
          expect(anomaly.isActive, isTrue);
          expect(anomaly.timeRemainingFormatted, contains('h'));

          final json = anomaly.toJson();
          final decoded = ConquestSectorBiomeAnomaly.fromJson(json);
          expect(decoded.id, 'test_anomaly');
          expect(decoded.biomeType, 'Iontová bouře');
          expect(decoded.modifierValue, 1.35);
        });

        test(
          'freeze shield purchase and activation protects streak for 24h',
          () async {
            final now = DateTime(2026, 6, 1, 12, 0);
            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 200,
              'conquest_kinetic_combo_state_v1': jsonEncode(
                ConquestKineticComboState(
                  currentStreakDays: 3,
                  multiplier: 1.5,
                  lastWorkoutDate: now.subtract(const Duration(hours: 10)),
                  comboExpiresAt: now.add(const Duration(hours: 30)),
                  freezeShieldsAvailable: 0,
                ).toJson(),
              ),
            });

            // 1. Purchase freeze shield using crystals (80 crystals)
            final res =
                await MapConquestSeasonService.buyAndActivateComboFreezeShield(
                  now,
                );
            expect(res['success'], isTrue);
            expect(res['message'], contains('zakoupena'));

            final remainingCrystals =
                await MapConquestSeasonService.getNanoCrystals();
            expect(remainingCrystals, 120); // 200 - 80

            final updatedCombo =
                await MapConquestSeasonService.getKineticComboState(now);
            expect(
              updatedCombo.comboExpiresAt,
              now.add(const Duration(hours: 54)),
            ); // 30h + 24h
          },
        );

        test(
          'freeze shield activates from inventory stash without crystal deduction',
          () async {
            final now = DateTime(2026, 6, 1, 12, 0);
            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 100,
              'conquest_kinetic_combo_state_v1': jsonEncode(
                ConquestKineticComboState(
                  currentStreakDays: 4,
                  multiplier: 1.75,
                  lastWorkoutDate: now.subtract(const Duration(hours: 8)),
                  comboExpiresAt: now.add(const Duration(hours: 32)),
                  freezeShieldsAvailable: 2,
                ).toJson(),
              ),
            });

            final res =
                await MapConquestSeasonService.buyAndActivateComboFreezeShield(
                  now,
                );
            expect(res['success'], isTrue);
            expect(res['message'], contains('ze zásob'));

            final crystals = await MapConquestSeasonService.getNanoCrystals();
            expect(crystals, 100); // Unchanged

            final updated = await MapConquestSeasonService.getKineticComboState(
              now,
            );
            expect(updated.freezeShieldsAvailable, 1);
            expect(
              updated.comboExpiresAt,
              now.add(const Duration(hours: 56)),
            ); // 32h + 24h
          },
        );

        test(
          'getSectorBiomeAnomalies provides 4 default atmospheric biomes and persists correctly',
          () async {
            SharedPreferences.setMockInitialValues({});
            final anomalies =
                await MapConquestSeasonService.getSectorBiomeAnomalies();
            expect(anomalies.length, 4);
            expect(
              anomalies.any((a) => a.biomeType == 'Iontová bouře'),
              isTrue,
            );
            expect(
              anomalies.any((a) => a.biomeType == 'Kryogenní mlha'),
              isTrue,
            );
            expect(
              anomalies.any((a) => a.biomeType == 'Gravitační anomálie'),
              isTrue,
            );
            expect(
              anomalies.any((a) => a.biomeType == 'Solární erupce'),
              isTrue,
            );
          },
        );

        test(
          'MapConquestSeasonSnapshot integrates combo and anomaly getters properly',
          () {
            final now = DateTime.now();
            final service = MapConquestSeasonService();
            final snapshot = service.build(
              routes: const <GpsRoute>[],
              scopeLabel: 'Running',
              referenceDate: now,
              kineticComboState: ConquestKineticComboState(
                currentStreakDays: 4,
                multiplier: 1.75,
                comboExpiresAt: now.add(const Duration(hours: 36)),
              ),
              sectorAnomalies: [
                ConquestSectorBiomeAnomaly(
                  id: 'anom_live',
                  sectorId: 's1',
                  sectorName: 'Distrikt 1',
                  biomeType: 'Iontová bouře',
                  title: 'Bouře',
                  description: 'Popis',
                  bonusEffectDescription: 'Bonus',
                  iconEmoji: '⚡',
                  expiresAt: now.add(const Duration(hours: 24)),
                ),
              ],
            );

            expect(snapshot.hasActiveKineticCombo, isTrue);
            expect(snapshot.currentKineticStreakDays, 4);
            expect(snapshot.kineticComboMultiplier, 1.75);
            expect(snapshot.activeSectorAnomaliesCount, greaterThan(0));
            expect(snapshot.liveSectorAnomalies.isNotEmpty, isTrue);
          },
        );

        test(
          'processOfflineWorkout advances kinetic combo and applies biome anomaly bonuses',
          () async {
            final day1 = DateTime(2026, 6, 1, 8, 0);
            final day2 = DateTime(2026, 6, 2, 8, 30);

            SharedPreferences.setMockInitialValues({
              'conquest_nano_crystals_v1': 500,
              'conquest_kinetic_combo_state_v1': jsonEncode(
                ConquestKineticComboState(
                  currentStreakDays: 1,
                  multiplier: 1.0,
                  lastWorkoutDate: day1,
                  comboExpiresAt: day1.add(const Duration(hours: 40)),
                ).toJson(),
              ),
            });

            // Run workout on day 2 within grace period
            final debrief =
                await MapConquestSeasonService.processOfflineWorkout(
                  distanceKm: 6.0,
                  elevationGainM: 50.0,
                  workoutTimestamp: day2,
                );

            expect(debrief.kineticStreakDays, 2);
            expect(debrief.kineticStreakMultiplier, 1.25);
            expect(debrief.hasKineticStreakBonus, isTrue);
            expect(debrief.appliedBiomeAnomalies.isNotEmpty, isTrue);
            expect(debrief.biomeBonusCrystals, greaterThan(0));
            expect(debrief.celebratoryMessage, isNotEmpty);

            final updatedCombo =
                await MapConquestSeasonService.getKineticComboState(day2);
            expect(updatedCombo.currentStreakDays, 2);
            expect(updatedCombo.multiplier, 1.25);
          },
        );
      },
    );

    group('Bounty Contracts and District Belts Systems', () {
      test('ConquestBountyContract serialization and properties', () {
        final now = DateTime.now();
        final bounty = ConquestBountyContract(
          id: 'bounty_test_1',
          targetName: 'Valerie Stín',
          targetAlias: 'Velitelka infiltrátorů',
          factionName: 'Černí Panteři',
          targetSectorId: 'sector_alpha',
          sectorName: 'Metropolitní sektor',
          description: 'Sabotuje přenosové věže',
          requirementDescription: 'Uběhni noční běh po 21:00',
          iconEmoji: '🐆',
          bountyType: 'night_op',
          targetValue: 1.0,
          currentValue: 0.5,
          rewardCrystals: 150,
          rewardWarChestCharge: 20,
          difficulty: 'Elitní',
          expiresAt: now.add(const Duration(hours: 12)),
          isCompleted: false,
          isClaimed: false,
        );

        expect(bounty.isExpiredAt(now), isFalse);
        expect(bounty.isExpired, isFalse);
        expect(bounty.isActive, isTrue);
        expect(bounty.progressRatio, closeTo(0.5, 0.001));
        expect(bounty.difficultyColorHex, '#F59E0B');
        expect(bounty.timeRemainingFormatted, contains('h'));

        final json = bounty.toJson();
        final deserialized = ConquestBountyContract.fromJson(json);
        expect(deserialized.id, bounty.id);
        expect(deserialized.targetName, bounty.targetName);
        expect(deserialized.rewardCrystals, 150);
        expect(deserialized.bountyType, 'night_op');
      });

      test('ConquestDistrictBelt serialization and dividend eligibility', () {
        final now = DateTime(2026, 6, 1, 12, 0);
        final belt = ConquestDistrictBelt(
          id: 'belt_test_1',
          sectorId: 'sector_bravo',
          sectorName: 'Vítkovská výšina',
          beltTitle: 'Pás Horského Titána',
          category: 'hill_climb_m',
          iconEmoji: '⛰️',
          holderName: 'Horský Běžec Vlk',
          isPlayerHolder: false,
          playerRecord: 120.0,
          rivalRecord: 150.0,
          rivalHolderName: 'Tamara Stín',
          dailyDividendCrystals: 25,
          beltTier: 'apex',
          description: 'Největší nastoupané metry',
        );

        expect(belt.canClaimDividend(now), isFalse); // not player held
        expect(belt.recordUnit, 'm');
        expect(belt.formattedRivalRecord, '150.0 m');
        expect(belt.formattedPlayerRecord, '120.0 m');
        expect(belt.tierColorHex, '#EC4899');

        final playerBelt = belt.copyWith(
          isPlayerHolder: true,
          lastClaimedDividendAt: now.subtract(const Duration(hours: 25)),
        );
        expect(playerBelt.canClaimDividend(now), isTrue);

        final claimedRecent = playerBelt.copyWith(
          lastClaimedDividendAt: now.subtract(const Duration(hours: 2)),
        );
        expect(claimedRecent.canClaimDividend(now), isFalse);

        final json = playerBelt.toJson();
        final deserialized = ConquestDistrictBelt.fromJson(json);
        expect(deserialized.id, belt.id);
        expect(deserialized.isPlayerHolder, isTrue);
        expect(deserialized.dailyDividendCrystals, 25);
      });

      test(
        'MapConquestSeasonService retrieves default bounties and belts',
        () async {
          SharedPreferences.setMockInitialValues({});
          final now = DateTime(2026, 6, 1, 10, 0);

          final bounties = await MapConquestSeasonService.getBountyContracts(
            now,
          );
          expect(bounties.length, 3);
          expect(bounties.any((b) => b.targetName.contains('Voronin')), isTrue);
          expect(bounties.any((b) => b.targetName.contains('Valkýra')), isTrue);
          expect(bounties.any((b) => b.targetName.contains('Přízrak')), isTrue);

          final belts = await MapConquestSeasonService.getDistrictBelts(now);
          expect(belts.length, 4);
          expect(belts.any((b) => b.id == 'belt_metropolitan_km'), isTrue);
          expect(belts.any((b) => b.id == 'belt_vitkov_elevation'), isTrue);
        },
      );

      test(
        'MapConquestSeasonService claims bounty reward successfully',
        () async {
          final now = DateTime(2026, 6, 1, 10, 0);
          final bounty = ConquestBountyContract(
            id: 'test_bounty_claim',
            targetName: 'Test Target',
            targetAlias: 'Rival',
            factionName: 'Rival Faction',
            targetSectorId: 's1',
            sectorName: 'Sector 1',
            description: 'Test desc',
            requirementDescription: 'Běž 5 km',
            iconEmoji: '🎯',
            bountyType: 'distance_km',
            targetValue: 5.0,
            currentValue: 5.0,
            rewardCrystals: 120,
            rewardWarChestCharge: 25,
            difficulty: 'Standard',
            expiresAt: now.add(const Duration(days: 2)),
            isCompleted: true,
            isClaimed: false,
          );

          SharedPreferences.setMockInitialValues({
            'conquest_nano_crystals_v1': 100,
            'conquest_war_chest_charge_v1': 10,
            'conquest_bounty_contracts_v1': jsonEncode([bounty.toJson()]),
          });

          final result = await MapConquestSeasonService.claimBountyReward(
            'test_bounty_claim',
            now,
          );

          expect(result['success'], isTrue);

          final updatedCrystals =
              await MapConquestSeasonService.getNanoCrystals();
          expect(updatedCrystals, 220); // 100 + 120

          final updatedChest =
              await MapConquestSeasonService.getWarChestCharge();
          expect(updatedChest, 35); // 10 + 25

          // Second claim attempt should fail
          final secondClaim = await MapConquestSeasonService.claimBountyReward(
            'test_bounty_claim',
            now,
          );
          expect(secondClaim['success'], isFalse);
        },
      );

      test(
        'MapConquestSeasonService claims district belt daily dividend',
        () async {
          final now = DateTime(2026, 6, 1, 12, 0);
          final belt = ConquestDistrictBelt(
            id: 'belt_metropolitan_km',
            sectorId: 'sector_central',
            sectorName: 'Metropolitní distrikt',
            beltTitle: 'Pás Vytrvalce Metropole',
            category: 'endurance_km',
            iconEmoji: '👑',
            holderName: 'Ty (Šampión)',
            isPlayerHolder: true,
            playerRecord: 10.0,
            rivalRecord: 8.5,
            rivalHolderName: 'Viktor Vor',
            dailyDividendCrystals: 25,
            beltTier: 'gold',
            description: 'Nejdelší běh v distriktu',
            lastClaimedDividendAt: now.subtract(const Duration(hours: 26)),
          );

          SharedPreferences.setMockInitialValues({
            'conquest_nano_crystals_v1': 50,
            'conquest_district_belts_v1': jsonEncode([belt.toJson()]),
          });

          final result = await MapConquestSeasonService.claimBeltDividend(
            'belt_metropolitan_km',
            now,
          );

          expect(result['success'], isTrue);

          final updatedCrystals =
              await MapConquestSeasonService.getNanoCrystals();
          expect(updatedCrystals, 75);

          // Immediate subsequent claim should be rejected on cooldown
          final cooldownResult =
              await MapConquestSeasonService.claimBeltDividend(
                'belt_metropolitan_km',
                now,
              );
          expect(cooldownResult['success'], isFalse);
        },
      );

      test(
        'processOfflineWorkout fulfills bounty and snatches championship belt',
        () async {
          final now = DateTime(2026, 6, 1, 22, 30); // 22:30 night workout!

          final bountyNight = ConquestBountyContract(
            id: 'bounty_phantom',
            targetName: 'Přízrak Noci (Sub-Zero)',
            targetAlias: 'Noční lovec senzorů',
            factionName: 'Vortex Syndikát',
            targetSectorId: 'sector_north',
            sectorName: 'Nábřežní koridor',
            description: 'Noční narušování',
            requirementDescription: 'Noční mise',
            iconEmoji: '👁️',
            bountyType: 'night_op',
            targetValue: 2.5,
            currentValue: 0.0,
            rewardCrystals: 180,
            rewardWarChestCharge: 30,
            difficulty: 'Legenda',
            expiresAt: now.add(const Duration(days: 1)),
            isCompleted: false,
            isClaimed: false,
          );

          final beltMetropole = ConquestDistrictBelt(
            id: 'belt_metropolitan_km',
            sectorId: 'sector_central',
            sectorName: 'Metropolitní distrikt',
            beltTitle: 'Pás Vytrvalce Metropole',
            category: 'endurance_km',
            iconEmoji: '👑',
            holderName: 'Viktor Vor',
            isPlayerHolder: false,
            playerRecord: 5.0,
            rivalRecord: 8.5, // 8.5 km to beat
            rivalHolderName: 'Viktor Vor',
            dailyDividendCrystals: 25,
            beltTier: 'gold',
            description: 'Nejdelší běh v distriktu',
          );

          SharedPreferences.setMockInitialValues({
            'conquest_nano_crystals_v1': 0,
            'conquest_war_chest_charge_v1': 0,
            'conquest_bounty_contracts_v1': jsonEncode([bountyNight.toJson()]),
            'conquest_district_belts_v1': jsonEncode([beltMetropole.toJson()]),
          });

          // Run 9.5 km at night with 5:00 min/km pace
          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 9.5,
            duration: const Duration(minutes: 47, seconds: 30),
            elevationGainM: 30.0,
            workoutTimestamp: now,
          );

          // Verify bounty was completed & claimed
          expect(debrief.hasClaimedBounties, isTrue);
          expect(
            debrief.claimedBountyTitles.any((t) => t.contains('Přízrak Noci')),
            isTrue,
          );
          expect(debrief.bountyBonusCrystals, 180);

          // Verify belt was snatched from rival
          expect(debrief.hasSnatchedBelts, isTrue);
          expect(
            debrief.snatchedBeltTitles.any(
              (t) => t.contains('Pás Vytrvalce Metropole'),
            ),
            isTrue,
          );
          expect(debrief.celebratoryMessage, isNotEmpty);

          // Verify persisted belt state
          final updatedBelts = await MapConquestSeasonService.getDistrictBelts(
            now,
          );
          final snatchedBelt = updatedBelts.firstWhere(
            (b) => b.id == 'belt_metropolitan_km',
          );
          expect(snatchedBelt.isPlayerHolder, isTrue);
          expect(snatchedBelt.playerRecord, 9.5);
        },
      );

      test(
        'snapshot factory builds and surfaces active bounties and belts',
        () {
          final service = MapConquestSeasonService();
          final now = DateTime.now();

          final bounty = ConquestBountyContract(
            id: 'b1',
            targetName: 'Target A',
            targetAlias: 'Title A',
            factionName: 'Faction A',
            targetSectorId: 's1',
            sectorName: 'Sector 1',
            description: 'Desc',
            requirementDescription: 'Req',
            iconEmoji: '🎯',
            bountyType: 'distance_km',
            targetValue: 5.0,
            currentValue: 2.0,
            rewardCrystals: 100,
            rewardWarChestCharge: 10,
            difficulty: 'Standard',
            expiresAt: now.add(const Duration(days: 1)),
          );

          final belt = ConquestDistrictBelt(
            id: 'b1',
            sectorId: 's1',
            sectorName: 'Sector 1',
            beltTitle: 'Belt A',
            category: 'endurance_km',
            iconEmoji: '👑',
            holderName: 'Ty (Šampión)',
            isPlayerHolder: true,
            playerRecord: 10.0,
            rivalRecord: 8.0,
            rivalHolderName: 'Rival A',
            dailyDividendCrystals: 20,
            beltTier: 'gold',
            description: 'Desc',
            lastClaimedDividendAt: now.subtract(const Duration(hours: 30)),
          );

          final snapshot = service.build(
            routes: const <GpsRoute>[],
            scopeLabel: 'All',
            referenceDate: now,
            activeBounties: [bounty],
            districtBelts: [belt],
          );

          expect(snapshot.availableBountiesCount, 1);
          expect(snapshot.liveBounties.length, 1);
          expect(snapshot.playerHeldBeltsCount, 1);
          expect(snapshot.totalDistrictBeltsCount, 1);
          expect(snapshot.playerBelts.length, 1);
          expect(snapshot.hasClaimableBeltDividends, isTrue);
        },
      );
    });

    group('Tactical Cyber-Companion & Faction Outpost Sabotage System', () {
      test(
        'ConquestCompanion model serialization, copyWith, getters and level up calculations',
        () {
          const companion = ConquestCompanion(
            id: 'comp_test',
            name: 'A.E.G.I.S. Guardian',
            callsign: 'Obránce',
            archetype: 'guardian',
            iconEmoji: '🛡️',
            level: 2,
            currentXp: 150,
            xpToNextLevel: 300,
            batteryPercent: 15,
            isActive: true,
            accentColorHex: '#38BDF8',
            description: 'Obranný taktický dron.',
            traitDescription: '+20% odolnost',
            unlockedPerks: ['Radarový zesilovač'],
          );

          expect(companion.progressRatio, 0.5);
          expect(companion.isMaxLevel, isFalse);
          expect(companion.isBatteryLow, isTrue);

          final json = companion.toJson();
          final fromJson = ConquestCompanion.fromJson(json);

          expect(fromJson.id, 'comp_test');
          expect(fromJson.name, 'A.E.G.I.S. Guardian');
          expect(fromJson.level, 2);
          expect(fromJson.currentXp, 150);
          expect(fromJson.batteryPercent, 15);
          expect(fromJson.isActive, isTrue);
          expect(fromJson.unlockedPerks, contains('Radarový zesilovač'));

          final copy = companion.copyWith(
            level: 10,
            batteryPercent: 90,
            isActive: false,
          );
          expect(copy.isMaxLevel, isTrue);
          expect(copy.isBatteryLow, isFalse);
          expect(copy.isActive, isFalse);
        },
      );

      test(
        'ConquestSabotageTarget model serialization, copyWith and formatting getters',
        () {
          const target = ConquestSabotageTarget(
            id: 'sab_test_1',
            sectorId: 'sector_alfa',
            sectorName: 'Sektor Alfa',
            factionName: 'Vortex Syndicate',
            structureType: 'jammer',
            structureName: 'Vortexová Rušička Signálu',
            description: 'Ruší signál.',
            iconEmoji: '📡',
            objectiveType: 'distance_km',
            targetRequirement: 5.0,
            currentProgress: 2.5,
            rewardCrystals: 160,
            rewardWarChestCharge: 25,
            isDemolished: false,
          );

          expect(target.progressRatio, 0.5);
          expect(target.formattedRequirement, '5.0 km');
          expect(target.formattedProgress, '2.5 km');

          const elevTarget = ConquestSabotageTarget(
            id: 'sab_test_2',
            sectorId: 'sector_beta',
            sectorName: 'Sektor Beta',
            factionName: 'Iron Legion',
            structureType: 'turret',
            structureName: 'Automatická Plazmová Věž',
            description: 'Obranná věž.',
            iconEmoji: '🗼',
            objectiveType: 'elevation_m',
            targetRequirement: 120.0,
            currentProgress: 60.0,
          );
          expect(elevTarget.formattedRequirement, '+120 m');
          expect(elevTarget.formattedProgress, '+60 m');

          const paceTarget = ConquestSabotageTarget(
            id: 'sab_test_3',
            sectorId: 'sector_gamma',
            sectorName: 'Sektor Gamma',
            factionName: 'Shadow Runners',
            structureType: 'depot',
            structureName: 'Muniční Sklad',
            description: 'Sklad munice.',
            iconEmoji: '📦',
            objectiveType: 'fast_pace',
            targetRequirement: 4.5,
            currentProgress: 4.5,
          );
          expect(paceTarget.formattedRequirement, '4:30 /km');
          expect(paceTarget.formattedProgress, '4:30 /km');

          final json = target.toJson();
          final copy = ConquestSabotageTarget.fromJson(json);
          expect(copy.id, target.id);
          expect(copy.structureName, target.structureName);
          expect(copy.rewardCrystals, 160);
        },
      );

      test(
        'MapConquestSeasonSnapshot integrates companions and sabotage targets',
        () {
          final now = DateTime.now();
          const companion = ConquestCompanion(
            id: 'comp_active',
            name: 'V.O.R.T.E.X. Scavenger',
            callsign: 'Mrchožrout',
            archetype: 'scavenger',
            iconEmoji: '🦅',
            level: 3,
            currentXp: 100,
            xpToNextLevel: 350,
            batteryPercent: 80,
            isActive: true,
            accentColorHex: '#10B981',
            description: 'Scavenger.',
            traitDescription: 'Loot',
          );

          const sabotage = ConquestSabotageTarget(
            id: 'sab_1',
            sectorId: 's1',
            sectorName: 'S1',
            factionName: 'F1',
            structureType: 'jammer',
            structureName: 'Rušička',
            description: 'Desc',
            iconEmoji: '📡',
            objectiveType: 'distance_km',
            targetRequirement: 3.0,
            currentProgress: 1.0,
            isDemolished: false,
          );

          const demolishedSabotage = ConquestSabotageTarget(
            id: 'sab_2',
            sectorId: 's2',
            sectorName: 'S2',
            factionName: 'F2',
            structureType: 'turret',
            structureName: 'Věž',
            description: 'Desc',
            iconEmoji: '🗼',
            objectiveType: 'elevation_m',
            targetRequirement: 100.0,
            currentProgress: 100.0,
            isDemolished: true,
          );

          final snapshot = MapConquestSeasonService().build(
            routes: const <GpsRoute>[],
            scopeLabel: 'All',
            referenceDate: now,
            companions: [companion],
            sabotageTargets: [sabotage, demolishedSabotage],
          );

          expect(snapshot.companions.length, 1);
          expect(snapshot.activeCompanion?.id, 'comp_active');
          expect(snapshot.activeCompanionsCount, 1);
          expect(snapshot.sabotageTargets.length, 2);
          expect(snapshot.activeSabotageCount, 1);
          expect(snapshot.liveSabotageTargets.length, 1);
          expect(snapshot.demolishedSabotageCount, 1);
        },
      );

      test(
        'MapConquestSeasonService setActiveCompanion and rechargeCompanionBattery',
        () async {
          final companions = await MapConquestSeasonService.getCompanions();
          expect(companions.isNotEmpty, isTrue);

          final firstId = companions.first.id;
          final secondId = companions.length > 1 ? companions[1].id : firstId;

          // Set active
          final activated = await MapConquestSeasonService.setActiveCompanion(
            secondId,
          );
          expect(activated, isTrue);

          final afterActivation =
              await MapConquestSeasonService.getCompanions();
          final activeOne = afterActivation.firstWhere((c) => c.isActive);
          expect(activeOne.id, secondId);

          // Recharge battery
          await MapConquestSeasonService.addNanoCrystals(100);
          final drainedCompanions = afterActivation
              .map((c) => c.id == secondId ? c.copyWith(batteryPercent: 20) : c)
              .toList();
          await MapConquestSeasonService.saveCompanions(drainedCompanions);

          final rechargeResult =
              await MapConquestSeasonService.rechargeCompanionBattery(
                secondId,
                30,
              );
          expect(rechargeResult['success'], isTrue);

          final afterRecharge = await MapConquestSeasonService.getCompanions();
          final rechargedOne = afterRecharge.firstWhere(
            (c) => c.id == secondId,
          );
          expect(rechargedOne.batteryPercent, 100);
        },
      );

      test(
        'processOfflineWorkout levels up companion and demolishes sabotage target',
        () async {
          final now = DateTime.now();
          await MapConquestSeasonService.saveSpecialOperations([]);
          final gov = await MapConquestSeasonService.getDistrictGovernor(
            null,
            now,
          );
          await MapConquestSeasonService.saveDistrictGovernor(
            gov.copyWith(
              isGovernor: true,
              hoursUntilCoup: 48.0,
              lastSuppressedDate: now,
            ),
          );
          // Setup companion with close to level-up XP
          const testCompanion = ConquestCompanion(
            id: 'drone_test_runner',
            name: 'V.O.R.T.E.X. Scavenger',
            callsign: 'Běžec',
            archetype: 'scavenger',
            iconEmoji: '🦅',
            level: 2,
            currentXp: 240,
            xpToNextLevel: 250,
            batteryPercent: 90,
            isActive: true,
            accentColorHex: '#10B981',
            description: 'Taktický dron.',
            traitDescription: '+15 💎 bonus',
          );
          await MapConquestSeasonService.saveCompanions([testCompanion]);

          // Setup sabotage target requiring 4.0 km
          const testSabotage = ConquestSabotageTarget(
            id: 'sab_test_demolish',
            sectorId: 'sector_alfa',
            sectorName: 'Sektor Alfa',
            factionName: 'Vortex Syndicate',
            structureType: 'jammer',
            structureName: 'Vortexová Rušička Signálu',
            description: 'Rušička',
            iconEmoji: '📡',
            objectiveType: 'distance_km',
            targetRequirement: 4.0,
            currentProgress: 2.0,
            rewardCrystals: 150,
            rewardWarChestCharge: 25,
            isDemolished: false,
          );
          await MapConquestSeasonService.saveSabotageTargets([testSabotage]);

          // Process a 5 km run
          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 5.0,
            duration: const Duration(minutes: 25),
            elevationGainM: 50.0,
            workoutDate: now,
          );

          // Companion assertions
          expect(debrief.hasCompanionProgress, isTrue);
          expect(debrief.companionLeveledUp, isTrue);
          expect(debrief.companionName, 'V.O.R.T.E.X. Scavenger');
          expect(debrief.companionLevel, 3);
          expect(debrief.companionBonusCrystals, greaterThan(0));

          // Sabotage demolition assertions
          expect(debrief.hasDemolishedSabotage, isTrue);
          expect(debrief.demolishedSabotageTitles.isNotEmpty, isTrue);
          expect(
            debrief.demolishedSabotageTitles.first,
            contains('Vortexová Rušička Signálu'),
          );
          expect(debrief.sabotageRewardCrystals, 150);

          // Celebratory message contains demolition or level up
          expect(debrief.celebratoryMessage, contains('FRAKČNÍ SABOTÁŽ'));

          // Verify storage persisted demolition
          final storedTargets =
              await MapConquestSeasonService.getSabotageTargets(now);
          final demolishedTarget = storedTargets.firstWhere(
            (t) => t.id == 'sab_test_demolish',
          );
          expect(demolishedTarget.isDemolished, isTrue);
        },
      );
    });

    group('Quantum Decryption Terminal & Encrypted Data Disks System', () {
      setUp(() {
        SharedPreferences.setMockInitialValues({});
      });

      test(
        'ConquestDecryptionDisk serialization, copyWith and formatting getters',
        () {
          const disk = ConquestDecryptionDisk(
            id: 'test_disk',
            name: 'Disk Test',
            rarity: 'epic',
            iconEmoji: '💾',
            description: 'Testovací disk',
            passiveBuffDescription: '+15% bonus',
            computingRequirementType: 'distance_km',
            targetFlops: 8.0,
            currentFlops: 4.0,
            isSlotActive: true,
            rewardCrystals: 300,
            rewardWarChestCharge: 30,
          );

          expect(disk.progressRatio, 0.5);
          expect(disk.isFullyDecrypted, isFalse);
          expect(disk.formattedRequirement, '8.0 km vzdálenost');
          expect(disk.formattedProgress, '4.0 / 8.0 km');
          expect(disk.rarityColorHex, '#8B5CF6');
          expect(disk.rarityLabel, 'Epický');

          final json = disk.toJson();
          final fromJson = ConquestDecryptionDisk.fromJson(json);
          expect(fromJson.id, disk.id);
          expect(fromJson.name, disk.name);
          expect(fromJson.targetFlops, 8.0);
          expect(fromJson.currentFlops, 4.0);
          expect(fromJson.isSlotActive, isTrue);

          final updated = disk.copyWith(currentFlops: 8.0, isDecrypted: true);
          expect(updated.progressRatio, 1.0);
          expect(updated.isFullyDecrypted, isTrue);
        },
      );

      test(
        'ConquestDecryptionTerminalState overclocking and countdown getters',
        () {
          final now = DateTime.now();
          final activeState = ConquestDecryptionTerminalState(
            isOverclocked: true,
            overclockExpiresAt: now.add(const Duration(hours: 12, minutes: 30)),
            totalDisksDecrypted: 3,
            totalFlopsGenerated: 45.5,
          );

          expect(activeState.isOverclockActive(now), isTrue);
          expect(
            activeState.formattedOverclockCountdown(now),
            contains('12 h'),
          );

          final expiredState = ConquestDecryptionTerminalState(
            isOverclocked: true,
            overclockExpiresAt: now.subtract(const Duration(minutes: 5)),
          );
          expect(expiredState.isOverclockActive(now), isFalse);
          expect(expiredState.formattedOverclockCountdown(now), 'Neaktivní');

          final json = activeState.toJson();
          final fromJson = ConquestDecryptionTerminalState.fromJson(json);
          expect(fromJson.isOverclocked, isTrue);
          expect(fromJson.totalDisksDecrypted, 3);
          expect(fromJson.totalFlopsGenerated, 45.5);
        },
      );

      test(
        'MapConquestSeasonSnapshot integrates decryption disks and terminal getters',
        () {
          const disk1 = ConquestDecryptionDisk(
            id: 'd1',
            name: 'Disk 1',
            rarity: 'rare',
            iconEmoji: '💾',
            description: 'D1',
            passiveBuffDescription: 'Buff 1',
            computingRequirementType: 'distance_km',
            targetFlops: 5.0,
            currentFlops: 5.0,
            isDecrypted: true,
            isSlotActive: false,
          );
          const disk2 = ConquestDecryptionDisk(
            id: 'd2',
            name: 'Disk 2',
            rarity: 'epic',
            iconEmoji: '💿',
            description: 'D2',
            passiveBuffDescription: 'Buff 2',
            computingRequirementType: 'distance_km',
            targetFlops: 6.0,
            currentFlops: 2.0,
            isDecrypted: false,
            isSlotActive: true,
          );

          final service = MapConquestSeasonService();
          final snapshot = service.build(
            routes: const [],
            scopeLabel: 'Test District',
            decryptionDisks: [disk1, disk2],
            decryptionTerminal: ConquestDecryptionTerminalState(
              isOverclocked: true,
              overclockExpiresAt: DateTime.now().add(const Duration(hours: 5)),
            ),
          );

          expect(snapshot.decryptionDisks.length, 2);
          expect(snapshot.activeDecryptionDisk?.id, 'd2');
          expect(snapshot.decryptedDisksCount, 1);
          expect(snapshot.pendingDisksCount, 1);
          expect(snapshot.unlockedPassiveBuffs, contains('Buff 1'));
          expect(snapshot.isTerminalOverclocked(), isTrue);
        },
      );

      test(
        'service methods: getDecryptionDisks, slotDecryptionDisk, overclockDecryptionTerminal',
        () async {
          final initialDisks =
              await MapConquestSeasonService.getDecryptionDisks();
          expect(initialDisks.length, 4);
          expect(
            initialDisks.any((d) => d.id == 'disk_quantum_magnet'),
            isTrue,
          );

          // Slot second disk
          final slotSuccess = await MapConquestSeasonService.slotDecryptionDisk(
            'disk_drone_subprocessor',
          );
          expect(slotSuccess, isTrue);

          final afterSlot = await MapConquestSeasonService.getDecryptionDisks();
          final slotted = afterSlot.firstWhere(
            (d) => d.id == 'disk_drone_subprocessor',
          );
          expect(slotted.isSlotActive, isTrue);
          final unslotted = afterSlot.firstWhere(
            (d) => d.id == 'disk_quantum_magnet',
          );
          expect(unslotted.isSlotActive, isFalse);

          // Overclock terminal with crystals
          await MapConquestSeasonService.addNanoCrystals(100);
          final overclockRes =
              await MapConquestSeasonService.overclockDecryptionTerminal(
                costCrystals: 60,
              );
          expect(overclockRes['success'], isTrue);

          final terminal =
              await MapConquestSeasonService.getDecryptionTerminal();
          expect(terminal.isOverclocked, isTrue);
          expect(terminal.isOverclockActive(), isTrue);
        },
      );

      test(
        'processOfflineWorkout generates FLOPS, decrypts disk, and awards rewards',
        () async {
          final now = DateTime.now();
          await MapConquestSeasonService.saveSpecialOperations([]);
          final gov = await MapConquestSeasonService.getDistrictGovernor(
            null,
            now,
          );
          await MapConquestSeasonService.saveDistrictGovernor(
            gov.copyWith(
              isGovernor: true,
              hoursUntilCoup: 48.0,
              lastSuppressedDate: now,
            ),
          );
          await MapConquestSeasonService.saveDecryptionTerminal(
            const ConquestDecryptionTerminalState(),
          );

          // Setup test disk needing 4.0 km with 2.5 km progress
          const testDisk = ConquestDecryptionDisk(
            id: 'test_drive_quick',
            name: 'Disk Rychlého Průzkumu',
            rarity: 'rare',
            iconEmoji: '💾',
            description: 'Rychlé dešifrování',
            passiveBuffDescription:
                '+10% stálý bonus k zisku nanokrystalů z tréninků',
            computingRequirementType: 'distance_km',
            targetFlops: 4.0,
            currentFlops: 2.5,
            isSlotActive: true,
            isDecrypted: false,
            rewardCrystals: 250,
            rewardWarChestCharge: 25,
          );
          await MapConquestSeasonService.saveDecryptionDisks([testDisk]);

          // Process a 3.0 km workout (2.5 + 3.0 = 5.5 >= 4.0 => decrypted!)
          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 3.0,
            duration: const Duration(minutes: 18),
            elevationGainM: 20.0,
            workoutDate: now,
          );

          expect(debrief.hasDecryptionProgress, isTrue);
          expect(debrief.diskDecryptedThisWorkout, isTrue);
          expect(debrief.hasDecryptedDisk, isTrue);
          expect(
            debrief.decryptedDiskTitle,
            contains('Disk Rychlého Průzkumu'),
          );
          expect(debrief.decryptedDiskRewardCrystals, 250);
          expect(debrief.flopsGenerated, 3.0);
          expect(debrief.celebratoryMessage, contains('ŠIFRA PROLOMENA'));

          // Verify disk is persisted as decrypted
          final storedDisks =
              await MapConquestSeasonService.getDecryptionDisks();
          final finishedDisk = storedDisks.firstWhere(
            (d) => d.id == 'test_drive_quick',
          );
          expect(finishedDisk.isFullyDecrypted, isTrue);
          expect(finishedDisk.isSlotActive, isFalse);
          expect(finishedDisk.decryptedAt, isNotNull);
        },
      );
    });

    group('Syndicate Black Market & Smuggler Outposts System', () {
      setUp(() {
        SharedPreferences.setMockInitialValues({});
      });

      test(
        'ConquestBlackMarketItem and ConquestSmugglerContract serialization, copyWith and getters',
        () {
          const item = ConquestBlackMarketItem(
            id: 'test_item',
            title: 'Zkušební Kvantový Čip',
            description: 'Popis testovacího předmětu',
            iconEmoji: '🧪',
            rarity: 'epic',
            tokenCost: 3,
            crystalCost: 150,
            effectType: 'speed_injector',
            effectValue: 1.25,
            isPurchased: false,
          );

          expect(item.rarityLabel, 'Epické');
          expect(item.rarityColorHex, 0xFFA855F7);

          final itemJson = item.toJson();
          final fromJsonItem = ConquestBlackMarketItem.fromJson(itemJson);
          expect(fromJsonItem.id, 'test_item');
          expect(fromJsonItem.tokenCost, 3);
          expect(fromJsonItem.crystalCost, 150);
          expect(fromJsonItem.effectType, 'speed_injector');

          const contract = ConquestSmugglerContract(
            id: 'test_contract',
            title: 'Pašerácký Běh',
            description: 'Testovací kontrakt',
            iconEmoji: '📦',
            targetType: 'distance_km',
            targetRequirement: 5.0,
            currentProgress: 2.5,
            isCompleted: false,
            rewardTokens: 2,
            rewardCrystals: 120,
            rewardWarChestCharge: 15,
          );

          expect(contract.progressRatio, 0.5);
          expect(contract.formattedRequirement, '5.0 km běh');
          expect(contract.formattedProgress, '2.5 / 5.0 km');

          final contractJson = contract.toJson();
          final fromJsonContract = ConquestSmugglerContract.fromJson(
            contractJson,
          );
          expect(fromJsonContract.id, 'test_contract');
          expect(fromJsonContract.targetRequirement, 5.0);
          expect(fromJsonContract.rewardTokens, 2);

          final state = ConquestBlackMarketState(
            outpostLevel: 2,
            blackTokens: 7,
            totalPurchases: 4,
            totalContractsCompleted: 2,
            items: [item],
            contracts: [contract],
          );

          expect(state.outpostLevelName, 'Tajné Skladiště');
          expect(state.upgradeCostCrystals, 350);
          expect(state.isMaxLevel, isFalse);

          final stateJson = state.toJson();
          final fromJsonState = ConquestBlackMarketState.fromJson(stateJson);
          expect(fromJsonState.outpostLevel, 2);
          expect(fromJsonState.blackTokens, 7);
          expect(fromJsonState.items.length, 1);
          expect(fromJsonState.contracts.length, 1);
        },
      );

      test(
        'MapConquestSeasonSnapshot integrates black market and smuggler getters',
        () {
          const item1 = ConquestBlackMarketItem(
            id: 'i1',
            title: 'Item 1',
            description: 'Desc',
            iconEmoji: '⚡',
            rarity: 'rare',
            tokenCost: 2,
            crystalCost: 100,
            effectType: 'crypto_inject',
            isPurchased: false,
          );
          const item2 = ConquestBlackMarketItem(
            id: 'i2',
            title: 'Item 2',
            description: 'Desc',
            iconEmoji: '🔋',
            rarity: 'legendary',
            tokenCost: 4,
            crystalCost: 200,
            effectType: 'battery_recharge',
            isPurchased: true,
          );
          const contract1 = ConquestSmugglerContract(
            id: 'c1',
            title: 'Contract 1',
            description: 'Desc',
            iconEmoji: '🚛',
            targetType: 'distance_km',
            targetRequirement: 6.0,
            currentProgress: 3.0,
            isCompleted: false,
            rewardTokens: 3,
            rewardCrystals: 200,
          );

          final service = MapConquestSeasonService();
          final snapshot = service.build(
            routes: const [],
            scopeLabel: 'Smuggler Sector',
            blackMarket: ConquestBlackMarketState(
              outpostLevel: 1,
              blackTokens: 5,
              items: [item1, item2],
              contracts: [contract1],
            ),
          );

          expect(snapshot.blackMarketTokens, 5);
          expect(snapshot.blackMarketOutpostLevel, 1);
          expect(snapshot.blackMarketOutpostName, 'Stoka & Úkryt');
          expect(snapshot.availableBlackMarketItemsCount, 1);
          expect(snapshot.activeSmugglerContractsCount, 1);
          expect(snapshot.liveBlackMarketItems.length, 2);
          expect(snapshot.liveSmugglerContracts.length, 1);
        },
      );

      test(
        'service methods: getBlackMarketState, exchange, reroll, upgrade and purchase',
        () async {
          // Initial state
          final initialState =
              await MapConquestSeasonService.getBlackMarketState();
          expect(initialState.outpostLevel, 1);
          expect(initialState.blackTokens, 5);
          expect(initialState.items.length, 4);
          expect(initialState.contracts.length, 3);

          // Exchange crystals for black tokens
          await MapConquestSeasonService.addNanoCrystals(200);
          final exchangeRes =
              await MapConquestSeasonService.exchangeCrystalsForBlackTokens(
                crystals: 100,
              );
          expect(exchangeRes['success'], isTrue);
          expect(exchangeRes['tokensGained'], 2);

          var state = await MapConquestSeasonService.getBlackMarketState();
          expect(state.blackTokens, 7);

          // Reroll stock
          await MapConquestSeasonService.addNanoCrystals(100);
          final rerollRes =
              await MapConquestSeasonService.rerollBlackMarketStock(
                costCrystals: 30,
              );
          expect(rerollRes['success'], isTrue);

          // Purchase item with tokens
          final firstItem = state.items.first;
          final purchaseRes =
              await MapConquestSeasonService.purchaseBlackMarketItem(
                firstItem.id,
              );
          expect(purchaseRes['success'], isTrue);

          state = await MapConquestSeasonService.getBlackMarketState();
          expect(state.totalPurchases, 1);
          final purchasedItem = state.items.firstWhere(
            (i) => i.id == firstItem.id,
          );
          expect(purchasedItem.isPurchased, isTrue);

          // Upgrade outpost
          await MapConquestSeasonService.addNanoCrystals(300);
          final upgradeRes =
              await MapConquestSeasonService.upgradeBlackMarketOutpost();
          expect(upgradeRes['success'], isTrue);
          expect(upgradeRes['newLevel'], 2);

          state = await MapConquestSeasonService.getBlackMarketState();
          expect(state.outpostLevel, 2);
          expect(state.items.length, 5); // Unlocks diamond shield at level 2
        },
      );

      test(
        'processOfflineWorkout harvests contraband tokens and completes contracts',
        () async {
          final now = DateTime.now();
          await MapConquestSeasonService.saveSpecialOperations([]);
          await MapConquestSeasonService.saveHyperloopLines([]);
          await MapConquestSeasonService.saveRegionalWonders([]);
          await MapConquestSeasonService.saveChronoRifts([]);
          await MapConquestSeasonService.saveSupplyConvoys([]);
          final disks = (await MapConquestSeasonService.getDecryptionDisks())
              .map((d) => d.copyWith(isSlotActive: false))
              .toList();
          await MapConquestSeasonService.saveDecryptionDisks(disks);
          final targets = (await MapConquestSeasonService.getSabotageTargets(
            now,
          )).map((t) => t.copyWith(isDemolished: true)).toList();
          await MapConquestSeasonService.saveSabotageTargets(targets);
          final gov = await MapConquestSeasonService.getDistrictGovernor(
            null,
            now,
          );
          await MapConquestSeasonService.saveDistrictGovernor(
            gov.copyWith(
              isGovernor: true,
              hoursUntilCoup: 48.0,
              lastSuppressedDate: now,
            ),
          );

          // Initial state with a test contract
          const testContract = ConquestSmugglerContract(
            id: 'test_fast_evasion',
            title: 'Únik před Hlídkou',
            description: 'Uteč v rychlém tempu',
            iconEmoji: '⚡',
            targetType: 'pace_fast',
            targetRequirement: 3.0,
            currentProgress: 1.0,
            isCompleted: false,
            rewardTokens: 3,
            rewardCrystals: 200,
            rewardWarChestCharge: 25,
          );

          final initialBM = ConquestBlackMarketState(
            outpostLevel: 1,
            blackTokens: 5,
            contracts: [testContract],
          );
          await MapConquestSeasonService.saveBlackMarketState(initialBM);

          // Process a workout: 5.5 km, 22 mins (~4.0 min/km pace <= 5.25), 65m elevation
          // Criteria met:
          // - pace <= 5.25: +2 tokens
          // - distance >= 5.0 km: +3 tokens
          // - elevation >= 60m: +2 tokens
          // Total base contraband: 7 tokens!
          // Also: pace_fast contract advances by 5.5 km (1.0 + 5.5 = 6.5 >= 3.0 => completed!)
          // Contract reward: +3 tokens, +200 crystals, +25 war chest!
          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 5.5,
            duration: const Duration(minutes: 22),
            elevationGainM: 65.0,
            workoutDate: now,
          );

          expect(debrief.hasContrabandHarvested, isTrue);
          expect(debrief.contrabandHarvestedCount, greaterThanOrEqualTo(7));
          expect(debrief.hasCompletedSmugglerContract, isTrue);
          expect(
            debrief.completedSmugglerContractTitle,
            contains('Únik před Hlídkou'),
          );
          expect(debrief.blackMarketRewardCrystals, 200);
          expect(
            debrief.celebratoryMessage,
            contains('PAŠERÁCKÁ ZAKÁZKA DOKONČENA'),
          );

          // Check persisted state
          final updatedBM =
              await MapConquestSeasonService.getBlackMarketState();
          expect(updatedBM.totalContractsCompleted, 1);
          expect(
            updatedBM.blackTokens,
            greaterThanOrEqualTo(10),
          ); // 5 initial + 7 base + 3 contract
          final finishedContract = updatedBM.contracts.firstWhere(
            (c) => c.id == 'test_fast_evasion',
          );
          expect(finishedContract.isCompleted, isTrue);
        },
      );
    });

    group('Faction Sky Dreadnought & War Council System', () {
      test(
        'serializes and deserializes ConquestDreadnoughtModule, ConquestSkyDreadnought, ConquestWarDirective, and ConquestWarCouncilState',
        () {
          const module = ConquestDreadnoughtModule(
            id: 'mod_plasma',
            name: 'Plazmové Dělo',
            type: 'cannons',
            level: 2,
            upgradeCostCrystals: 250,
            bonusDescription: '+100 poškození',
            iconEmoji: '💥',
          );

          expect(module.tier, 2);
          expect(module.upgradeCostCrystals, 250);

          final modJson = module.toJson();
          final modRoundTrip = ConquestDreadnoughtModule.fromJson(modJson);
          expect(modRoundTrip.id, 'mod_plasma');
          expect(modRoundTrip.level, 2);

          final ship = ConquestSkyDreadnought(
            name: 'Aethelgard',
            level: 3,
            hullPercent: 85,
            fuelPercent: 60,
            stationedSectorId: 'gamma',
            isBombardmentReady: true,
            totalFlightKm: 145.5,
            modules: [module],
          );

          expect(ship.isAirCoverActive, isTrue);
          expect(ship.stationedSectorName, 'Sektor Gamma');
          expect(ship.bombardmentDamage, 400); // 300 + (2-1)*100
          expect(ship.levelTitle, 'Těžký Leviatan');

          final shipJson = ship.toJson();
          final shipRoundTrip = ConquestSkyDreadnought.fromJson(shipJson);
          expect(shipRoundTrip.name, 'Aethelgard');
          expect(shipRoundTrip.stationedSectorId, 'gamma');
          expect(shipRoundTrip.modules.length, 1);

          const directive = ConquestWarDirective(
            id: 'dir_test_1',
            title: 'Vzdušná Patrola',
            description: 'Hlídkuj 10 km',
            iconEmoji: '✈️',
            targetType: 'distance_km',
            targetRequirement: 10.0,
            currentProgress: 5.0,
            isCompleted: false,
            rewardCrystals: 200,
            rewardMedals: 2,
            phaseTier: 1,
          );

          expect(directive.progressRatio, 0.5);
          expect(directive.phaseTierLabel, 'Bronzová Směrnice');

          final dirJson = directive.toJson();
          final dirRoundTrip = ConquestWarDirective.fromJson(dirJson);
          expect(dirRoundTrip.id, 'dir_test_1');
          expect(dirRoundTrip.rewardCrystals, 200);

          final council = ConquestWarCouncilState(
            dreadnought: ship,
            directives: [directive],
            commandMedals: 5,
            militaryRankLevel: 3,
            totalDirectivesCompleted: 7,
            totalBombardmentsFired: 4,
          );

          expect(council.militaryRankTitle, 'Komandér Flotily');
          expect(council.medalsToNextRank, 10);
          expect(council.isMaxMilitaryRank, isFalse);
          expect(council.activeDirectivesCount, 1);
          expect(council.completedDirectivesCount, 0);
          expect(council.totalBombardmentsFired, 4);

          final councilJson = council.toJson();
          final councilRoundTrip = ConquestWarCouncilState.fromJson(
            councilJson,
          );
          expect(councilRoundTrip.commandMedals, 5);
          expect(councilRoundTrip.militaryRankLevel, 3);
          expect(councilRoundTrip.dreadnought.name, 'Aethelgard');
          expect(councilRoundTrip.totalBombardmentsFired, 4);
        },
      );

      test('integrates War Council into MapConquestSeasonSnapshot', () {
        const module = ConquestDreadnoughtModule(
          id: 'mod_cannons',
          name: 'Kinetická Děla',
          type: 'cannons',
          level: 1,
          bonusDescription: 'Základní zbraň',
          iconEmoji: '💥',
        );

        final ship = ConquestSkyDreadnought(
          name: 'Aethelgard',
          level: 1,
          hullPercent: 90,
          fuelPercent: 75,
          stationedSectorId: 'alfa',
          isBombardmentReady: true,
          modules: [module],
        );

        const directive = ConquestWarDirective(
          id: 'dir_1',
          title: 'Test Directiva',
          description: 'Test',
          iconEmoji: '🎖️',
          targetType: 'distance_km',
          targetRequirement: 5.0,
        );

        final council = ConquestWarCouncilState(
          dreadnought: ship,
          directives: [directive],
          commandMedals: 2,
          militaryRankLevel: 2,
        );

        final service = MapConquestSeasonService();
        final snapshot = service.build(
          routes: const [],
          scopeLabel: 'War Council Sector',
          warCouncil: council,
        );

        expect(snapshot.skyDreadnought.name, 'Aethelgard');
        expect(snapshot.dreadnoughtName, 'Aethelgard');
        expect(snapshot.dreadnoughtFuelPercent, 75);
        expect(snapshot.dreadnoughtHullPercent, 90);
        expect(snapshot.dreadnoughtStationedSector, 'alfa');
        expect(snapshot.dreadnoughtStationedSectorName, 'Sektor Alfa');
        expect(snapshot.isDreadnoughtAirCoverActive, isTrue);
        expect(snapshot.isDreadnoughtBombardmentReady, isTrue);
        expect(snapshot.dreadnoughtBombardmentDamage, 300);
        expect(snapshot.commandMedals, 2);
        expect(snapshot.militaryRankLevel, 2);
        expect(snapshot.militaryRankTitle, 'Kapitán Vzducholodi');
        expect(snapshot.activeWarDirectivesCount, 1);
        expect(snapshot.completedWarDirectivesCount, 0);
        expect(snapshot.liveWarDirectives.length, 1);
      });

      test(
        'manages Dreadnought stationing, kinetic bombardment, and modular upgrades',
        () async {
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();

          final initialCouncil =
              await MapConquestSeasonService.getWarCouncilState();
          expect(initialCouncil.dreadnought.name, 'SMS Borealis');
          expect(initialCouncil.dreadnought.stationedSectorId, 'alfa');
          expect(initialCouncil.dreadnought.modules.length, 4);

          // Station dreadnought to sector 'beta'
          final stationRes =
              await MapConquestSeasonService.stationDreadnoughtInSector('beta');
          expect(stationRes['success'], isTrue);
          expect(stationRes['sectorName'], contains('Beta'));

          var updated = await MapConquestSeasonService.getWarCouncilState();
          expect(updated.dreadnought.stationedSectorId, 'beta');
          expect(updated.dreadnought.fuelPercent, 70); // 80 - 10

          // Upgrade Cannons module
          await MapConquestSeasonService.addNanoCrystals(500);
          final upgradeRes =
              await MapConquestSeasonService.upgradeDreadnoughtModule(
                'mod_cannons',
              );
          expect(upgradeRes['success'], isTrue);
          expect(upgradeRes['newLevel'], 2);

          updated = await MapConquestSeasonService.getWarCouncilState();
          final cannonMod = updated.dreadnought.modules.firstWhere(
            (m) => m.id == 'mod_cannons',
          );
          expect(cannonMod.level, 2);
          expect(updated.dreadnought.bombardmentDamage, 400);

          // Bombardment
          await MapConquestSeasonService.saveWarCouncilState(
            updated.copyWith(
              dreadnought: updated.dreadnought.copyWith(
                isBombardmentReady: true,
              ),
            ),
          );
          final bombRes =
              await MapConquestSeasonService.fireDreadnoughtBombardment();
          expect(bombRes['success'], isTrue);
          expect(bombRes['damageDealt'], 400);

          updated = await MapConquestSeasonService.getWarCouncilState();
          expect(updated.dreadnought.isBombardmentReady, isFalse);
          expect(updated.totalBombardmentsFired, 1);
        },
      );

      test(
        'claims war directive reward, awards crystals/medals, and checks military rank promotion',
        () async {
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();

          final state = await MapConquestSeasonService.getWarCouncilState();
          final firstDir = state.directives.first;

          // Mark directive completed
          final completedDirectives = state.directives.map((d) {
            if (d.id == firstDir.id) {
              return d.copyWith(
                isCompleted: true,
                currentProgress: d.targetRequirement,
                rewardMedals: 5,
              );
            }
            return d;
          }).toList();

          await MapConquestSeasonService.saveWarCouncilState(
            state.copyWith(
              directives: completedDirectives,
              commandMedals: 0,
              militaryRankLevel: 1, // Poručík (next rank Kapitán at 3 medals)
            ),
          );

          final claimRes =
              await MapConquestSeasonService.claimWarDirectiveReward(
                firstDir.id,
              );
          expect(claimRes['success'], isTrue);
          expect(claimRes['crystalsGained'], firstDir.rewardCrystals);
          expect(claimRes['medalsGained'], 5);

          final updated = await MapConquestSeasonService.getWarCouncilState();
          expect(updated.commandMedals, 5);
          expect(updated.militaryRankLevel, 2); // Promoted to Kapitán!
          expect(updated.militaryRankTitle, 'Kapitán Vzducholodi');
          expect(updated.totalDirectivesCompleted, 1);
        },
      );

      test(
        'processOfflineWorkout updates dreadnought telemetry, air cover bonus, and directives',
        () async {
          final now = DateTime.now();
          await MapConquestSeasonService.saveSpecialOperations([]);
          await MapConquestSeasonService.saveHyperloopLines([]);
          await MapConquestSeasonService.saveRegionalWonders([]);
          await MapConquestSeasonService.saveChronoRifts([]);
          await MapConquestSeasonService.saveSupplyConvoys([]);
          final disks = (await MapConquestSeasonService.getDecryptionDisks())
              .map((d) => d.copyWith(isSlotActive: false))
              .toList();
          await MapConquestSeasonService.saveDecryptionDisks(disks);
          final targets = (await MapConquestSeasonService.getSabotageTargets(
            now,
          )).map((t) => t.copyWith(isDemolished: true)).toList();
          await MapConquestSeasonService.saveSabotageTargets(targets);
          final gov = await MapConquestSeasonService.getDistrictGovernor(
            null,
            now,
          );
          await MapConquestSeasonService.saveDistrictGovernor(
            gov.copyWith(
              isGovernor: true,
              hoursUntilCoup: 48.0,
              lastSuppressedDate: now,
            ),
          );
          await MapConquestSeasonService.saveBlackMarketState(
            const ConquestBlackMarketState(contracts: []),
          );

          // Setup war council state: Aethelgard stationed in sector with air cover active
          const testDirective = ConquestWarDirective(
            id: 'dir_test_dist',
            title: 'Strategická Vzdušná Patrola',
            description: 'Absolvuj 5 km trénink',
            iconEmoji: '🚀',
            targetType: 'distance_km',
            targetRequirement: 5.0,
            currentProgress: 2.0,
            rewardCrystals: 200,
            rewardMedals: 2,
          );

          final warCouncil = ConquestWarCouncilState(
            dreadnought: const ConquestSkyDreadnought(
              name: 'Aethelgard',
              level: 1,
              hullPercent: 60,
              fuelPercent: 50,
              stationedSectorId: 'alfa',
              isBombardmentReady: false,
            ),
            directives: [testDirective],
            commandMedals: 0,
            militaryRankLevel: 1,
          );
          await MapConquestSeasonService.saveWarCouncilState(warCouncil);

          // Workout: 5.0 km, 20 mins (pace 4.0 min/km <= 5.5 repairs hull!), elevation 40m
          // Telemetry generated:
          // - aero-fuel: 5.0 * 4.0 + 40 * 0.1 = 20.0 + 4.0 = 24.0%
          // - hull repair: +10% (from 60% to 70%)
          // - flight distance: 5.0 km
          // - air cover active: +100 crystals, flag = true
          // - directive progress: 2.0 + 5.0 = 7.0 >= 5.0 => completed!
          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 5.0,
            duration: const Duration(minutes: 20),
            elevationGainM: 40.0,
            workoutDate: now,
          );

          expect(debrief.hasDreadnoughtFlightUpdate, isTrue);
          expect(debrief.aeroFuelGained, greaterThan(20.0));
          expect(debrief.flightDistanceKm, 5.0);
          expect(debrief.dreadnoughtAirSupportTriggered, isTrue);
          expect(debrief.hasCompletedDirective, isTrue);
          expect(
            debrief.completedDirectiveTitle,
            contains('Strategická Vzdušná Patrola'),
          );
          expect(debrief.warCouncilRewardCrystals, 200);
          expect(
            debrief.celebratoryMessage,
            contains('SMĚRNICE VYSOKÉHO VELENÍ SPLNĚNA'),
          );

          final updatedCouncil =
              await MapConquestSeasonService.getWarCouncilState();
          expect(updatedCouncil.dreadnought.fuelPercent, greaterThan(70));
          expect(
            updatedCouncil.dreadnought.hullPercent,
            70,
          ); // repaired by fast pace
          expect(updatedCouncil.dreadnought.totalFlightKm, 5.0);
          expect(
            updatedCouncil.dreadnought.isBombardmentReady,
            isTrue,
          ); // charged by 5.0 km / 40m elev
          expect(updatedCouncil.commandMedals, 2);
          expect(updatedCouncil.totalDirectivesCompleted, 1);
        },
      );
    });

    group('Apex Expansion: Tech Tree, Coliseum & Titan Mech', () {
      test('Apex models: serialization, copyWith, and calculations', () {
        const node = ConquestTechNode(
          id: 'tech_test',
          title: 'Kvantový Rezonátor',
          branch: 'kinetics',
          branchTitle: 'Vojenská kinetika',
          description: 'Zvyšuje těžbu krystalů',
          rpCost: 150,
          currentRp: 75,
          iconEmoji: '🔬',
          passiveBuffDescription: '+20% RP',
        );

        expect(node.progress, 0.5);
        expect(node.remainingRp, 75);
        final nodeJson = node.toJson();
        final nodeCopy = ConquestTechNode.fromJson(nodeJson);
        expect(nodeCopy.id, node.id);
        expect(nodeCopy.title, node.title);
        expect(nodeCopy.progress, 0.5);

        const champ = ConquestArenaChampion(
          id: 'champ_test',
          name: 'Goran',
          title: 'Drtič',
          divisionTier: 2,
          avatarEmoji: '🥊',
          requiredDistanceKm: 6.0,
          requiredMaxPaceMinKm: 5.5,
          requiredElevationM: 40.0,
          rewardGlory: 200,
          rewardCrystals: 300,
          tacticalQuote: 'Běž nebo padni!',
        );

        final champJson = champ.toJson();
        final champCopy = ConquestArenaChampion.fromJson(champJson);
        expect(champCopy.name, 'Goran');
        expect(champCopy.divisionTier, 2);
        expect(champCopy.requiredDistanceKm, 6.0);

        const coliseum = ConquestColiseumState(
          gloryPoints: 350,
          currentDivisionTier: 2,
          champions: [champ],
          activeChallengerId: 'champ_test',
          trophiesCount: 1,
        );
        expect(coliseum.divisionTitle, contains('Stříbrná'));
        expect(coliseum.isMaxDivision, isFalse);
        expect(coliseum.activeChallenger?.id, 'champ_test');

        const module = ConquestMechModule(
          id: 'mod_laser',
          slotName: 'Right Arm',
          name: 'Laser Kanon',
          level: 2,
          maxLevel: 5,
          bonusType: 'attack',
          bonusValue: 20.0,
          upgradeCostCrystals: 200,
          upgradeCostRp: 60,
          iconEmoji: '🔥',
        );
        expect(module.isMaxLevel, isFalse);
        final modJson = module.toJson();
        final modCopy = ConquestMechModule.fromJson(modJson);
        expect(modCopy.name, 'Laser Kanon');
        expect(modCopy.bonusValue, 20.0);

        const mech = ConquestTitanMechState(
          name: 'Goliáš',
          powerCoreCharge: 100,
          isDeployed: true,
          deployedSectorId: 'alfa',
          deployedSectorName: 'Sektor Alfa',
          pilotCallsign: 'Blesk',
          modules: [module],
          totalDeployments: 4,
        );
        expect(mech.isOverdriveReady, isTrue);
        expect(mech.averageModuleLevel, 2.0);

        const apex = ConquestApexExpansionState(coliseum: coliseum, mech: mech);
        final apexJson = apex.toJson();
        final apexCopy = ConquestApexExpansionState.fromJson(apexJson);
        expect(apexCopy.coliseum.gloryPoints, 350);
        expect(apexCopy.mech.isOverdriveReady, isTrue);
      });

      test(
        'MapConquestSeasonSnapshot integrates Apex Expansion getters properly',
        () {
          const apexState = ConquestApexExpansionState(
            academy: ConquestResearchAcademyState(
              researchPoints: 120,
              nodes: [
                ConquestTechNode(
                  id: 'n1',
                  title: 'T1',
                  branch: 'kinetics',
                  branchTitle: 'Kinetika',
                  description: 'D1',
                  rpCost: 100,
                  currentRp: 100,
                  isUnlocked: true,
                  iconEmoji: '⚡',
                  passiveBuffDescription: 'B1',
                ),
              ],
              activeResearchNodeId: 'n1',
              totalTechsUnlocked: 1,
            ),
            coliseum: ConquestColiseumState(
              gloryPoints: 450,
              currentDivisionTier: 3,
              trophiesCount: 2,
            ),
            mech: ConquestTitanMechState(
              name: 'Předzvěstný Titán',
              powerCoreCharge: 85,
              isDeployed: true,
              deployedSectorName: 'Sektor Gama',
            ),
          );

          final snapshot = MapConquestSeasonService().build(
            routes: const [],
            scopeLabel: 'Apex Test',
            apexState: apexState,
          );

          expect(snapshot.researchPoints, 120);
          expect(snapshot.unlockedTechsCount, 1);
          expect(snapshot.activeResearchNode?.id, 'n1');
          expect(snapshot.coliseumGlory, 450);
          expect(snapshot.coliseumDivisionTier, 3);
          expect(snapshot.coliseumDivisionTitle, contains('Zlatá'));
          expect(snapshot.titanMechPowerCoreCharge, 85);
          expect(snapshot.isTitanMechDeployed, isTrue);
          expect(snapshot.titanMechDeployedSectorName, 'Sektor Gama');
          expect(snapshot.isTitanMechOverdriveReady, isFalse);
        },
      );

      test(
        'MapConquestSeasonService manages Apex service operations: tech research, arena challenges, mech upgrades',
        () async {
          SharedPreferences.setMockInitialValues({});

          // 1. Get default apex state
          final initial =
              await MapConquestSeasonService.getApexExpansionState();
          expect(initial.academy.nodes.isNotEmpty, isTrue);
          expect(initial.coliseum.champions.isNotEmpty, isTrue);
          expect(initial.mech.modules.length, 6);

          // 2. Start research on second node
          final startRes = await MapConquestSeasonService.startResearchTech(
            'tech_kin_2',
          );
          expect(startRes['success'], isTrue);
          final afterStart =
              await MapConquestSeasonService.getApexExpansionState();
          expect(afterStart.academy.activeResearchNodeId, 'tech_kin_2');
          expect(
            afterStart.academy.nodes
                .firstWhere((n) => n.id == 'tech_kin_2')
                .isResearching,
            isTrue,
          );

          // 3. Challenge an arena champion
          final challengeRes =
              await MapConquestSeasonService.challengeArenaChampion('champ_b2');
          expect(challengeRes['success'], isTrue);
          final afterChallenge =
              await MapConquestSeasonService.getApexExpansionState();
          expect(afterChallenge.coliseum.activeChallengerId, 'champ_b2');

          // 4. Deploy and recall mech
          final deployRes =
              await MapConquestSeasonService.deployTitanMechToSector(
                'beta',
                'Sektor Beta',
              );
          expect(deployRes['success'], isTrue);
          var afterDeploy =
              await MapConquestSeasonService.getApexExpansionState();
          expect(afterDeploy.mech.isDeployed, isTrue);
          expect(afterDeploy.mech.deployedSectorId, 'beta');

          final recallRes = await MapConquestSeasonService.recallTitanMech();
          expect(recallRes['success'], isTrue);
          afterDeploy = await MapConquestSeasonService.getApexExpansionState();
          expect(afterDeploy.mech.isDeployed, isFalse);

          // 5. Upgrade mech module with resources
          await MapConquestSeasonService.addNanoCrystals(1000);
          final customAcademy = afterDeploy.academy.copyWith(
            researchPoints: 500,
          );
          await MapConquestSeasonService.saveApexExpansionState(
            afterDeploy.copyWith(academy: customAcademy),
          );

          final upgradeRes = await MapConquestSeasonService.upgradeMechModule(
            'mech_mod_chassis',
          );
          expect(upgradeRes['success'], isTrue);
          expect(upgradeRes['newLevel'], 2);

          // 6. Overdrive trigger when power core at 100%
          final currentApex =
              await MapConquestSeasonService.getApexExpansionState();
          final readyMech = currentApex.mech.copyWith(powerCoreCharge: 100);
          await MapConquestSeasonService.saveApexExpansionState(
            currentApex.copyWith(mech: readyMech),
          );
          final overdriveRes =
              await MapConquestSeasonService.triggerTitanOverdrive();
          expect(overdriveRes['success'], isTrue);
          final afterOverdrive =
              await MapConquestSeasonService.getApexExpansionState();
          expect(afterOverdrive.mech.powerCoreCharge, 0);

          // 7. Unlock tech node with RP
          final unlockRes = await MapConquestSeasonService.unlockTechNode(
            'tech_kin_2',
          );
          expect(unlockRes['success'], isTrue);
          final afterUnlock =
              await MapConquestSeasonService.getApexExpansionState();
          expect(
            afterUnlock.academy.nodes
                .firstWhere((n) => n.id == 'tech_kin_2')
                .isUnlocked,
            isTrue,
          );
        },
      );

      test(
        'MapConquestSeasonService.processOfflineWorkout generates RP, defeats champion, and charges mech',
        () async {
          SharedPreferences.setMockInitialValues({});

          // Set up active challenger and active research node
          final apex = await MapConquestSeasonService.getApexExpansionState();
          final setupApex = apex.copyWith(
            coliseum: apex.coliseum.copyWith(
              activeChallengerId: 'champ_b1',
              champions: apex.coliseum.champions
                  .map(
                    (c) => c.id == 'champ_b1'
                        ? c.copyWith(isCurrentChallenger: true)
                        : c,
                  )
                  .toList(),
            ),
            academy: apex.academy.copyWith(
              researchPoints: 0,
              activeResearchNodeId: 'tech_kin_2',
            ),
            mech: apex.mech.copyWith(powerCoreCharge: 20, isDeployed: true),
          );
          await MapConquestSeasonService.saveApexExpansionState(setupApex);

          final existingLines =
              await MapConquestSeasonService.getHyperloopLines();
          await MapConquestSeasonService.saveHyperloopLines(
            existingLines
                .map(
                  (l) => l.copyWith(
                    isOperational: true,
                    excavatedLengthKm: l.totalLengthKm,
                  ),
                )
                .toList(),
          );

          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 5.0,
            avgPaceMinKm: 5.0,
            elevationGainM: 30.0,
            duration: const Duration(minutes: 25),
          );

          // Verify debrief results
          expect(debrief.hasApexUpdate, isTrue);
          expect(debrief.hasApexResearchUpdate, isTrue);
          expect(debrief.hasApexColiseumUpdate, isTrue);
          expect(debrief.hasApexMechUpdate, isTrue);
          expect(debrief.researchPointsGained, greaterThan(40));
          expect(debrief.gloryPointsGained, 100);
          expect(debrief.defeatedArenaChampionName, contains('Goran'));
          expect(debrief.mechCoreChargeGained, 60);
          expect(debrief.celebratoryMessage, isNotEmpty);

          // Verify state persistence
          final finalApex =
              await MapConquestSeasonService.getApexExpansionState();
          expect(finalApex.academy.researchPoints, greaterThan(40));
          expect(
            finalApex.coliseum.gloryPoints,
            greaterThanOrEqualTo(220),
          ); // 120 + 100
          expect(
            finalApex.coliseum.champions
                .firstWhere((c) => c.id == 'champ_b1')
                .isDefeated,
            isTrue,
          );
          expect(finalApex.mech.powerCoreCharge, 80); // 20 + 60
        },
      );

      test(
        'streak, treasury score persistence, and GPS routePoints workout processing',
        () async {
          SharedPreferences.setMockInitialValues({});
          await (await SharedPreferences.getInstance()).clear();

          final service = MapConquestSeasonService();

          // 1. Test streak getters and setters (static)
          expect(await MapConquestSeasonService.getConquestStreak(), 3);
          await MapConquestSeasonService.setConquestStreak(7);
          expect(await MapConquestSeasonService.getConquestStreak(), 7);

          // 2. Test treasury score getters and adding (static)
          expect(await MapConquestSeasonService.getTreasuryScore(), 0);
          await MapConquestSeasonService.addTreasuryScore(500);
          expect(await MapConquestSeasonService.getTreasuryScore(), 500);

          // 3. Test buildAsync snapshot creation
          final snapshot = await service.buildAsync(
            routes: const [],
            scopeLabel: 'Všechny aktivity',
          );
          expect(snapshot.scopeLabel, 'Všechny aktivity');
          expect(snapshot.apexExpansion, isNotNull);
          expect(snapshot.researchPoints, isNotNull);
          expect(snapshot.coliseumGlory, isNotNull);
          expect(snapshot.titanMech.name, isNotEmpty);

          // 4. Test processOfflineWorkout with GPS route points
          final route = <ll.LatLng>[
            const ll.LatLng(50.0875, 14.4211),
            const ll.LatLng(50.0880, 14.4220),
            const ll.LatLng(50.0890, 14.4230),
          ];

          final debrief = await MapConquestSeasonService.processOfflineWorkout(
            distanceKm: 6.2,
            duration: const Duration(minutes: 31),
            avgPaceMinKm: 5.0,
            elevationGainM: 45.0,
            routePoints: route,
          );

          expect(debrief.distanceKm, 6.2);
          expect(debrief.crystalsEarned, greaterThan(100));
          expect(debrief.kineticFuelHarvested, greaterThan(50));
          expect(debrief.researchPointsGained, greaterThan(50));
          expect(debrief.gloryPointsGained, greaterThanOrEqualTo(0));
          expect(debrief.mechCoreChargeGained, greaterThan(0));
        },
      );

      test(
        'overworld tactical operations: world events, titan mech deployment, dreadnought cover',
        () async {
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();

          // 1. World Events
          final events = await MapConquestSeasonService.getWorldEvents();
          expect(events, isNotEmpty);
          final firstEvent = events.first;
          expect(firstEvent.title, isNotEmpty);
          expect(firstEvent.isActive, true);
          expect(firstEvent.timeRemainingFormatted, isNotEmpty);

          final updated = firstEvent.copyWith(
            isCollected: true,
            collectedAt: DateTime.now(),
          );
          expect(updated.isCollected, true);
          expect(updated.isActive, false);

          final allUpdated = events
              .map((e) => e.id == firstEvent.id ? updated : e)
              .toList();
          await MapConquestSeasonService.saveWorldEvents(allUpdated);

          final reloadedEvents =
              await MapConquestSeasonService.getWorldEvents();
          final reloadedFirst = reloadedEvents.firstWhere(
            (e) => e.id == firstEvent.id,
          );
          expect(reloadedFirst.isCollected, true);

          // 2. Titan Mech Deployment
          final apexState =
              await MapConquestSeasonService.getApexExpansionState();
          expect(apexState.mech.name, isNotEmpty);
          expect(apexState.mech.powerCoreCharge, greaterThanOrEqualTo(0));

          // 3. Sky Dreadnought & War Council State
          final warCouncil =
              await MapConquestSeasonService.getWarCouncilState();
          expect(warCouncil.dreadnought.name, isNotEmpty);
          expect(warCouncil.dreadnought.isAirCoverActive, true);
          expect(warCouncil.dreadnought.stationedSectorName, isNotEmpty);
        },
      );

      test(
        'overworld advanced mechanics: cyber-companion battery, biome anomalies, speed traps crowning, and orbital strikes',
        () async {
          SharedPreferences.setMockInitialValues({
            'conquest_nano_crystals_v1': 500,
            'conquest_war_chest_charge_v1': 30,
          });

          // 1. Cyber-Companion Drone
          final companions = await MapConquestSeasonService.getCompanions();
          expect(companions, isNotEmpty);
          final scout = companions.firstWhere((c) => c.id == 'comp_aegis');
          expect(scout.name, isNotEmpty);
          expect(scout.callsign, isNotEmpty);
          expect(scout.batteryPercent, 100);
          expect(scout.progressRatio, inInclusiveRange(0.0, 1.0));

          // Discharge and recharge
          final drained = scout.copyWith(batteryPercent: 30);
          await MapConquestSeasonService.saveCompanions([
            drained,
            ...companions.where((c) => c.id != scout.id),
          ]);
          final rechargeRes =
              await MapConquestSeasonService.rechargeCompanionBattery(
                scout.id,
                50,
              );
          expect(rechargeRes['success'], true);
          expect(rechargeRes['companion'], isNotNull);
          final recharged = rechargeRes['companion'] as ConquestCompanion;
          expect(recharged.batteryPercent, 100);

          // 2. Sector Biome Anomalies
          final anomalies =
              await MapConquestSeasonService.getSectorBiomeAnomalies();
          expect(anomalies.length, greaterThanOrEqualTo(4));
          final ionStorm = anomalies.firstWhere(
            (a) => a.id == 'anomaly_ion_storm',
          );
          expect(ionStorm.isActive, true);
          expect(ionStorm.timeRemainingFormatted, isNotEmpty);
          expect(ionStorm.modifierValue, greaterThan(1.0));

          // 3. Speed Traps
          final speedTraps = await MapConquestSeasonService.getSpeedTraps();
          expect(speedTraps.length, greaterThanOrEqualTo(3));
          final sprintTrap = speedTraps.firstWhere(
            (t) => t.id == 'trap_sprint_400',
          );
          expect(sprintTrap.segmentLengthMeters, 400);
          expect(sprintTrap.targetPaceMinKm, 3.5);
          expect(sprintTrap.isPlayerCrownChampion, false);

          // Crown on speed trap
          await MapConquestSeasonService.crownSpeedTrap(sprintTrap.id, 75);
          final updatedTraps = await MapConquestSeasonService.getSpeedTraps();
          final crowned = updatedTraps.firstWhere((t) => t.id == sprintTrap.id);
          expect(crowned.isPlayerCrownChampion, true);
          expect(crowned.playerBestTimeSeconds, 75);

          // 4. Sky Dreadnought Bombardment
          final warCouncil =
              await MapConquestSeasonService.getWarCouncilState();
          expect(warCouncil.dreadnought.isBombardmentReady, true);
          final bombRes =
              await MapConquestSeasonService.fireDreadnoughtBombardment();
          expect(bombRes['success'], true);
          final postCouncil =
              await MapConquestSeasonService.getWarCouncilState();
          expect(postCouncil.totalBombardmentsFired, 1);
          expect(postCouncil.dreadnought.isBombardmentReady, false);

          // 5. Orbital Kinetic Strike
          final satellites =
              await MapConquestSeasonService.getOrbitalSatellites();
          expect(satellites, isNotEmpty);
          final sat = satellites.firstWhere((s) => s.id == 'sat_tachyon_x');
          expect(sat.availableKineticStrikes, greaterThan(0));
          final strikeRes = await MapConquestSeasonService.fireOrbitalStrike(
            sat.id,
          );
          expect(strikeRes['success'], true);
          expect(strikeRes['satelliteName'], sat.codename);
        },
      );
    });
  });
}

const String riftTachyonWarpId = 'rift_tachyon_warp';

GpsRoute _longRoute(String id, DateTime recordedAt, double lat, double lng) {
  return GpsRoute(
    id: id,
    recordedAt: recordedAt,
    points: <ll.LatLng>[
      ll.LatLng(lat, lng),
      ll.LatLng(lat + 0.03, lng),
      ll.LatLng(lat + 0.03, lng + 0.03),
      ll.LatLng(lat, lng),
    ],
    isClosedLoop: true,
    activityType: 'running',
  );
}

GpsRoute _loopRoute(String id, DateTime recordedAt, double lat, double lng) {
  return GpsRoute(
    id: id,
    recordedAt: recordedAt,
    points: <ll.LatLng>[
      ll.LatLng(lat, lng),
      ll.LatLng(lat, lng + 0.0012),
      ll.LatLng(lat + 0.0012, lng + 0.0012),
      ll.LatLng(lat + 0.0012, lng),
      ll.LatLng(lat, lng),
    ],
    isClosedLoop: true,
    activityType: 'running',
  );
}
