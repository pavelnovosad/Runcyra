import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'crash_reporting_service.dart';

import '../models/map_area.dart';
import '../models/map_conquest_season_models.dart';

class MapConquestContributionSummary {
  const MapConquestContributionSummary({
    required this.conquestScore,
    required this.tierLabel,
    required this.nextMission,
    required this.resetLabel,
  });

  final int conquestScore;
  final String tierLabel;
  final String nextMission;
  final String resetLabel;
}

class MapConquestSeasonService {
  static final DateTime _anchor = DateTime(2026, 1, 1);

  static void _recordSeasonError(Object error, StackTrace stackTrace) {
    unawaited(
      CrashReportingService.instance.recordError(
        error,
        stackTrace,
        reason: 'map_conquest_season_error',
      ),
    );
  }

  static const String _claimedMilestonesKey = 'conquest_claimed_milestones_v1';
  static const String _equippedRelicsKey = 'conquest_equipped_relics_v1';
  static const String _fortifiedSectorsKey = 'conquest_fortified_sectors_v1';
  static const String _claimedSupplyDropsKey =
      'conquest_claimed_supply_drops_v1';
  static const String _overlordSectorsKey = 'conquest_overlord_sectors_v1';
  static const String _relicLevelsKey = 'conquest_relic_levels_v1';
  static const String _nanoCrystalsKey = 'conquest_nano_crystals_v1';
  static const String _warChestChargeKey = 'conquest_war_chest_charge_v1';
  static const String _defendedSiegesKey = 'conquest_defended_sieges_v1';
  static const String _acceptedContractsKey = 'conquest_accepted_contracts_v1';
  static const String _completedContractsKey =
      'conquest_completed_contracts_v1';
  static const String _defeatedTitanBossesKey =
      'conquest_defeated_titan_bosses_v1';
  static const String _hexBuildingsKey = 'conquest_hex_buildings_v1';
  static const String _anomaliesKey = 'conquest_district_anomalies_v1';
  static const String _frontlineSectorsKey = 'conquest_frontline_sectors_v1';
  static const String _activeGhostDuelKey = 'conquest_active_ghost_duel_v1';
  static const String _completedGhostDuelsKey =
      'conquest_completed_ghost_duels_v1';
  static const String _speedTrapsKey = 'conquest_speed_traps_v1';
  static const String _emergencyIncursionsKey =
      'conquest_emergency_incursions_v1';
  static const String _districtGovernorKey = 'conquest_district_governor_v1';
  static const String _naniteBoostersKey = 'conquest_nanite_boosters_v1';
  static const String _biomeMasteriesKey = 'conquest_biome_masteries_v1';
  static const String _patrolDronesKey = 'conquest_patrol_drones_v1';
  static const String _expeditionsKey = 'conquest_expeditions_v1';
  static const String _warBannersKey = 'conquest_war_banners_v1';
  static const String _tacticalGadgetsKey = 'conquest_tactical_gadgets_v1';
  static const String _activePerkCardsKey = 'conquest_active_perk_cards_v1';
  static const String _worldEventsKey = 'conquest_world_events_v1';
  static const String _grandPrixStateKey = 'conquest_grand_prix_state_v1';
  static const String _kineticComboStateKey = 'conquest_kinetic_combo_state_v1';
  static const String _sectorBiomeAnomaliesKey =
      'conquest_sector_biome_anomalies_v1';
  static const String _bountyContractsKey = 'conquest_bounty_contracts_v1';
  static const String _districtBeltsKey = 'conquest_district_belts_v1';
  static const String _companionsKey = 'conquest_companions_v1';
  static const String _sabotageTargetsKey = 'conquest_sabotage_targets_v1';
  static const String _decryptionDisksKey = 'conquest_decryption_disks_v1';
  static const String _decryptionTerminalKey =
      'conquest_decryption_terminal_v1';
  static const String _blackMarketStateKey = 'conquest_black_market_state_v1';
  static const String _warCouncilStateKey = 'conquest_war_council_state_v1';
  static const String _apexExpansionStateKey =
      'conquest_apex_expansion_state_v1';
  static const String _conquestStreakKey = 'conquest_streak_v1';
  static const String _treasuryScoreKey = 'conquest_treasury_score_v1';

  /// Load claimed milestones from persistent storage
  static Future<Set<String>> getClaimedMilestones() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_claimedMilestonesKey);
      return list?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Mark milestone as claimed in storage
  static Future<void> claimMilestone(String milestoneId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_claimedMilestonesKey) ?? <String>[];
      if (!current.contains(milestoneId)) {
        current.add(milestoneId);
        await prefs.setStringList(_claimedMilestonesKey, current);
        await addNanoCrystals(60);
        await chargeWarChest(15);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load equipped relics from persistent storage
  static Future<Set<String>> getEquippedRelics() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_equippedRelicsKey);
      return list?.toSet() ?? <String>{'relic_radar'};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{'relic_radar'};
    }
  }

  /// Toggle relic equipped status
  static Future<Set<String>> toggleRelicEquip(String relicId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current =
          (prefs.getStringList(_equippedRelicsKey) ?? <String>['relic_radar'])
              .toSet();

      if (current.contains(relicId)) {
        current.remove(relicId);
      } else {
        if (current.length >= 2) {
          current.remove(current.first);
        }
        current.add(relicId);
      }
      await prefs.setStringList(_equippedRelicsKey, current.toList());
      return current;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Load fortified sectors from persistent storage
  static Future<Map<String, DateTime>> getFortifiedSectors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fortifiedSectorsKey);
      if (raw == null) return <String, DateTime>{};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      final result = <String, DateTime>{};

      decoded.forEach((key, value) {
        final date = DateTime.tryParse(value.toString());
        if (date != null && date.isAfter(now)) {
          result[key] = date;
        }
      });
      return result;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String, DateTime>{};
    }
  }

  /// Fortify a sector for a duration
  static Future<void> fortifySector(
    String sectorId, {
    Duration duration = const Duration(hours: 48),
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = await getFortifiedSectors();
      current[sectorId] = DateTime.now().add(duration);
      final encoded = jsonEncode(
        current.map((k, v) => MapEntry(k, v.toIso8601String())),
      );
      await prefs.setString(_fortifiedSectorsKey, encoded);
      await chargeWarChest(20);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load claimed supply drops
  static Future<Set<String>> getClaimedSupplyDrops() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_claimedSupplyDropsKey)?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Claim a tactical supply drop
  static Future<void> claimSupplyDrop(String dropId, int crystals) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_claimedSupplyDropsKey) ?? <String>[];
      if (!current.contains(dropId)) {
        current.add(dropId);
        await prefs.setStringList(_claimedSupplyDropsKey, current);
        await addNanoCrystals(crystals);
        await chargeWarChest(25);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load sectors where the player is crowned Overlord
  static Future<Set<String>> getOverlordSectors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_overlordSectorsKey)?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Claim victory over a guardian and become Sector Overlord
  static Future<void> claimOverlordSector(String sectorId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_overlordSectorsKey) ?? <String>[];
      if (!current.contains(sectorId)) {
        current.add(sectorId);
        await prefs.setStringList(_overlordSectorsKey, current);
        await addNanoCrystals(160);
        await chargeWarChest(35);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load levels of relics
  static Future<Map<String, int>> getRelicLevels() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_relicLevelsKey);
      if (raw == null) return <String, int>{};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String, int>{};
    }
  }

  /// Upgrade a relic to next level using Nano-Crystals
  static Future<bool> upgradeRelic(String relicId, int cost) async {
    try {
      final balance = await getNanoCrystals();
      if (balance < cost) return false;
      final prefs = await SharedPreferences.getInstance();
      final levels = await getRelicLevels();
      final currentLvl = levels[relicId] ?? 1;
      if (currentLvl >= 3) return false;
      levels[relicId] = currentLvl + 1;
      await prefs.setString(_relicLevelsKey, jsonEncode(levels));
      await spendNanoCrystals(cost);
      await chargeWarChest(15);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Load player Nano-Crystals balance
  static Future<int> getNanoCrystals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_nanoCrystalsKey) ?? 320;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return 320;
    }
  }

  /// Add Nano-Crystals
  static Future<void> addNanoCrystals(int amount) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_nanoCrystalsKey) ?? 320;
      await prefs.setInt(_nanoCrystalsKey, current + amount);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Spend Nano-Crystals
  static Future<void> spendNanoCrystals(int amount) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_nanoCrystalsKey) ?? 320;
      await prefs.setInt(_nanoCrystalsKey, math.max(0, current - amount));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load Conquest War Chest charge (0-100%)
  static Future<int> getWarChestCharge() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_warChestChargeKey) ?? 45;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return 45;
    }
  }

  /// Charge the war chest
  static Future<void> chargeWarChest(int amount) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_warChestChargeKey) ?? 45;
      await prefs.setInt(_warChestChargeKey, math.min(100, current + amount));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Get current streak from preferences
  static Future<int> getConquestStreak() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_conquestStreakKey) ?? 3;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return 3;
    }
  }

  /// Set current streak in preferences
  static Future<void> setConquestStreak(int streak) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_conquestStreakKey, streak);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Get current treasury score from preferences
  static Future<int> getTreasuryScore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_treasuryScoreKey) ?? 0;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return 0;
    }
  }

  /// Add points to faction treasury score
  static Future<void> addTreasuryScore(int pts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_treasuryScoreKey) ?? 0;
      await prefs.setInt(_treasuryScoreKey, current + pts);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Open war chest and grant premium reward
  static Future<int> openWarChest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_warChestChargeKey, 0);
      const bonusReward = 260;
      await addNanoCrystals(bonusReward);
      return bonusReward;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return 150;
    }
  }

  /// Load defended sieges
  static Future<Set<String>> getDefendedSieges() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_defendedSiegesKey)?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Defend a sector against rival faction siege
  static Future<void> defendSiege(
    String siegeId,
    int rewardCrystals, [
    int rewardDividendPts = 300,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_defendedSiegesKey) ?? <String>[];
      if (!current.contains(siegeId)) {
        current.add(siegeId);
        await prefs.setStringList(_defendedSiegesKey, current);
        await addNanoCrystals(rewardCrystals);
        await chargeWarChest(30);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load accepted contracts
  static Future<Set<String>> getAcceptedContracts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_acceptedContractsKey)?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Accept a contract
  static Future<void> acceptContract(String contractId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_acceptedContractsKey) ?? <String>[];
      if (!current.contains(contractId)) {
        current.add(contractId);
        await prefs.setStringList(_acceptedContractsKey, current);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Abandon a contract
  static Future<void> abandonContract(String contractId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_acceptedContractsKey) ?? <String>[];
      current.remove(contractId);
      await prefs.setStringList(_acceptedContractsKey, current);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load completed contracts
  static Future<Set<String>> getCompletedContracts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_completedContractsKey)?.toSet() ?? <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Complete a contract
  static Future<void> completeContract(String contractId, int crystals) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getStringList(_completedContractsKey) ?? <String>[];
      if (!current.contains(contractId)) {
        current.add(contractId);
        await prefs.setStringList(_completedContractsKey, current);
        await addNanoCrystals(crystals);
        await chargeWarChest(40);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load defeated titan bosses
  static Future<Set<String>> getDefeatedTitanBosses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_defeatedTitanBossesKey)?.toSet() ??
          <String>{};
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String>{};
    }
  }

  /// Defeat a titan boss
  static Future<void> defeatTitanBoss(String bossId, int crystals) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current =
          prefs.getStringList(_defeatedTitanBossesKey) ?? <String>[];
      if (!current.contains(bossId)) {
        current.add(bossId);
        await prefs.setStringList(_defeatedTitanBossesKey, current);
        await addNanoCrystals(crystals);
        await chargeWarChest(50);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load all player hex buildings
  static Future<Map<String, ConquestHexBuilding>> getHexBuildings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_hexBuildingsKey);
      if (raw == null) return <String, ConquestHexBuilding>{};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, ConquestHexBuilding>{};
      decoded.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          result[key] = ConquestHexBuilding.fromJson(value);
        }
      });
      return result;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return <String, ConquestHexBuilding>{};
    }
  }

  /// Get building for specific hex if exists
  static Future<ConquestHexBuilding?> getBuildingForHex(String hexId) async {
    final buildings = await getHexBuildings();
    return buildings[hexId];
  }

  /// Build or upgrade a tactical building on an owned HexCell
  static Future<bool> buildOrUpgradeHexBuilding(
    String hexId,
    ConquestBuildingType type,
  ) async {
    try {
      final currentBuildings = await getHexBuildings();
      final existing = currentBuildings[hexId];
      final balance = await getNanoCrystals();

      int cost;
      int nextLevel;
      if (existing != null) {
        if (existing.isMaxLevel) return false;
        cost = existing.upgradeCost;
        nextLevel = existing.level + 1;
      } else {
        cost = type.baseCost;
        nextLevel = 1;
      }

      if (balance < cost) return false;

      final updatedBuilding = ConquestHexBuilding(
        hexId: hexId,
        type: type,
        level: nextLevel,
        constructedAt: existing?.constructedAt ?? DateTime.now(),
        lastHarvestAt: DateTime.now(),
      );

      currentBuildings[hexId] = updatedBuilding;
      final prefs = await SharedPreferences.getInstance();
      final encoded = currentBuildings.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString(_hexBuildingsKey, jsonEncode(encoded));
      await spendNanoCrystals(cost);
      await chargeWarChest(20);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Demolish building in hex and refund 50% base cost
  static Future<bool> demolishHexBuilding(String hexId) async {
    try {
      final currentBuildings = await getHexBuildings();
      final existing = currentBuildings[hexId];
      if (existing == null) return false;

      currentBuildings.remove(hexId);
      final prefs = await SharedPreferences.getInstance();
      final encoded = currentBuildings.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString(_hexBuildingsKey, jsonEncode(encoded));
      final refund = (existing.type.baseCost * 0.5).round();
      await addNanoCrystals(refund);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Load or generate deterministic procedural offline anomalies in the player's district
  static Future<List<ConquestDistrictAnomaly>> getDistrictAnomalies({
    ll.LatLng? userLocation,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_anomaliesKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) => ConquestDistrictAnomaly.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }

      final centerLat = userLocation?.latitude ?? 50.0875;
      final centerLng = userLocation?.longitude ?? 14.4212;

      final generated = [
        ConquestDistrictAnomaly(
          id: 'anomaly_pod_1',
          title: 'Ztracený kinetický kontejner',
          description:
              'Havarovaný energetický modul z dob první expanze. Poskytne masivní náboj kinetické baterii.',
          iconEmoji: '⚡',
          latitude: centerLat + 0.0035,
          longitude: centerLng + 0.0042,
          category: 'energy_pod',
          rewardCrystals: 180,
          rewardFuel: 240,
          rewardConquestPts: 220,
        ),
        ConquestDistrictAnomaly(
          id: 'anomaly_beacon_1',
          title: 'Starý vojenský geodetický bod',
          description:
              'Vysokofrekvenční geodetický maják. Průzkum stabilizuje okolní sektory a zvedne vliv Cechu.',
          iconEmoji: '📡',
          latitude: centerLat - 0.0045,
          longitude: centerLng + 0.0031,
          category: 'geodetic_beacon',
          rewardCrystals: 220,
          rewardFuel: 190,
          rewardConquestPts: 320,
        ),
        ConquestDistrictAnomaly(
          id: 'anomaly_cache_1',
          title: 'Biometrická nanokapsle',
          description:
              'Skrytá schránka obsahující metabolické nanity. Okamžitě nabije válečnou truhlu o +25%.',
          iconEmoji: '🧬',
          latitude: centerLat + 0.0052,
          longitude: centerLng - 0.0048,
          category: 'biometric_cache',
          rewardCrystals: 260,
          rewardFuel: 180,
          rewardConquestPts: 280,
        ),
        ConquestDistrictAnomaly(
          id: 'anomaly_rift_1',
          title: 'Rychlostní trhlina (Sub 5:00 / >12 km/h)',
          description:
              'Nestabilní tachyonová brána! Prolomení vyžaduje sprint rychlostí nad 12 km/h (tempo pod 5:00/km).',
          iconEmoji: '🏆',
          latitude: centerLat - 0.0028,
          longitude: centerLng - 0.0055,
          category: 'speed_rift',
          rewardCrystals: 350,
          rewardFuel: 300,
          rewardConquestPts: 450,
          minSpeedKmh: 12.0,
        ),
      ];

      await prefs.setString(
        _anomaliesKey,
        jsonEncode(generated.map((a) => a.toJson()).toList()),
      );
      return generated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const [];
    }
  }

  /// Claim a discovered anomaly and grant rewards
  static Future<ConquestDistrictAnomaly?> claimAnomaly(String anomalyId) async {
    try {
      final anomalies = await getDistrictAnomalies();
      final index = anomalies.indexWhere((a) => a.id == anomalyId);
      if (index == -1 || anomalies[index].isDiscovered) return null;

      final target = anomalies[index].copyWith(
        isDiscovered: true,
        discoveredAt: DateTime.now(),
      );
      anomalies[index] = target;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _anomaliesKey,
        jsonEncode(anomalies.map((a) => a.toJson()).toList()),
      );

      await addNanoCrystals(target.rewardCrystals);
      await chargeWarChest(25);
      return target;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Load dynamic frontline sectors and rival border pressure
  static Future<List<ConquestFrontlineSector>> getFrontlineSectors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_frontlineSectorsKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) => ConquestFrontlineSector.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }

      final initial = [
        const ConquestFrontlineSector(
          sectorId: 'frontline_north',
          sectorName: 'Severní koridor (Královská obora)',
          rivalFactionName: 'Kybernetičtí Vlci',
          rivalLeaderName: 'Alexej Drak',
          rivalPressure: 78.5,
          isContested: true,
          breachPointsMultiplier: 2.0,
        ),
        const ConquestFrontlineSector(
          sectorId: 'frontline_east',
          sectorName: 'Východní linie (Vítkovská výšina)',
          rivalFactionName: 'Černí Panteři',
          rivalLeaderName: 'Tamara Stín',
          rivalPressure: 62.0,
          isContested: true,
          breachPointsMultiplier: 2.0,
        ),
      ];

      await prefs.setString(
        _frontlineSectorsKey,
        jsonEncode(initial.map((s) => s.toJson()).toList()),
      );
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const [];
    }
  }

  /// Record a frontline breakthrough when player completes a hard workout or patrols border
  static Future<ConquestFrontlineSector?> recordFrontlineBreach(
    String sectorId,
  ) async {
    try {
      final list = await getFrontlineSectors();
      final index = list.indexWhere((s) => s.sectorId == sectorId);
      if (index == -1) return null;

      final updated = list[index].copyWith(
        isBreached: true,
        rivalPressure: 15.0,
        lastBreachedAt: DateTime.now(),
      );
      list[index] = updated;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _frontlineSectorsKey,
        jsonEncode(list.map((s) => s.toJson()).toList()),
      );
      await addNanoCrystals(200);
      await chargeWarChest(30);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Load active offline ghost duel if any
  static Future<ConquestGhostDuel?> getActiveGhostDuel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_activeGhostDuelKey);
      if (raw == null) return null;
      return ConquestGhostDuel.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Start a new offline ghost duel against an AI rival
  static Future<bool> startGhostDuel({
    required ConquestLocalRival rival,
    required double targetDistanceKm,
  }) async {
    try {
      // Parse pace string e.g. "4:45 /km" -> 4.75 min/km
      double paceMinKm = 5.0;
      final clean = rival.targetPace.replaceAll('/km', '').trim();
      final parts = clean.split(':');
      if (parts.length == 2) {
        final m = double.tryParse(parts[0]) ?? 5.0;
        final s = double.tryParse(parts[1]) ?? 0.0;
        paceMinKm = m + (s / 60.0);
      }

      final duel = ConquestGhostDuel(
        duelId: 'duel_${DateTime.now().millisecondsSinceEpoch}',
        rivalId: rival.id,
        rivalName: rival.name,
        callsign: rival.callsign,
        avatarEmoji: rival.avatarEmoji,
        targetDistanceKm: targetDistanceKm,
        rivalTargetPaceMinKm: paceMinKm,
        challengeStartedAt: DateTime.now(),
        crystalReward: (targetDistanceKm * 60).round().clamp(150, 600),
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeGhostDuelKey, jsonEncode(duel.toJson()));
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Cancel current ghost duel
  static Future<void> cancelGhostDuel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeGhostDuelKey);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Get completed ghost duels history
  static Future<List<ConquestGhostDuel>> getCompletedGhostDuels() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_completedGhostDuelsKey);
      if (raw == null) return const [];
      final list = (jsonDecode(raw) as List<dynamic>)
          .map(
            (item) => ConquestGhostDuel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
      return list;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const [];
    }
  }

  /// Load speed traps from persistent storage
  static Future<List<ConquestSpeedTrap>> getSpeedTraps([
    List<GpsRoute>? routes,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_speedTrapsKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestSpeedTrap.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultSpeedTraps(routes);
      await prefs.setString(
        _speedTrapsKey,
        jsonEncode(initial.map((t) => t.toJson()).toList()),
      );
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultSpeedTraps(routes);
    }
  }

  /// Save speed traps
  static Future<void> saveSpeedTraps(List<ConquestSpeedTrap> traps) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _speedTrapsKey,
        jsonEncode(traps.map((t) => t.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Crown player champion on speed trap
  static Future<void> crownSpeedTrap(
    String trapId,
    int playerTimeSeconds,
  ) async {
    try {
      final traps = await getSpeedTraps();
      final index = traps.indexWhere((t) => t.id == trapId);
      if (index == -1) return;
      final current = traps[index];
      traps[index] = current.copyWith(
        isPlayerCrownChampion: true,
        playerBestTimeSeconds: playerTimeSeconds,
        lastAttemptDate: DateTime.now(),
      );
      await saveSpeedTraps(traps);
      await addNanoCrystals(250);
      await chargeWarChest(25);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Load emergency incursions
  static Future<List<ConquestEmergencyIncursion>> getEmergencyIncursions([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_emergencyIncursionsKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) => ConquestEmergencyIncursion.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultEmergencyIncursions(routes, now);
      await prefs.setString(
        _emergencyIncursionsKey,
        jsonEncode(initial.map((i) => i.toJson()).toList()),
      );
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultEmergencyIncursions(routes, now);
    }
  }

  /// Save emergency incursions
  static Future<void> saveEmergencyIncursions(
    List<ConquestEmergencyIncursion> incursions,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _emergencyIncursionsKey,
        jsonEncode(incursions.map((i) => i.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Repel an emergency incursion
  static Future<ConquestEmergencyIncursion?> repelIncursion(
    String incursionId,
  ) async {
    try {
      final incursions = await getEmergencyIncursions();
      final index = incursions.indexWhere((i) => i.incursionId == incursionId);
      if (index == -1) return null;
      final target = incursions[index].copyWith(isRepelled: true);
      incursions[index] = target;
      await saveEmergencyIncursions(incursions);
      await addNanoCrystals(target.crystalBounty);
      await chargeWarChest(35);
      return target;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Load District Governor status from persistent storage or generate state based on routes/time
  static Future<ConquestDistrictGovernor> getDistrictGovernor([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_districtGovernorKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final gov = ConquestDistrictGovernor.fromJson(decoded);
        if (gov.lastSuppressedDate != null) {
          final elapsedHours =
              now.difference(gov.lastSuppressedDate!).inMinutes / 60.0;
          final updatedHours = math.max(0.0, 48.0 - elapsedHours);
          return gov.copyWith(hoursUntilCoup: updatedHours);
        }
        return gov;
      }
      final initial = _buildDefaultDistrictGovernor(routes, now);
      await prefs.setString(_districtGovernorKey, jsonEncode(initial.toJson()));
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultDistrictGovernor(routes, now);
    }
  }

  /// Save district governor state
  static Future<void> saveDistrictGovernor(
    ConquestDistrictGovernor governor,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _districtGovernorKey,
        jsonEncode(governor.toJson()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Quell coup d'État and restore sovereignty as District Governor
  static Future<ConquestDistrictGovernor> suppressDistrictCoup([
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final gov = await getDistrictGovernor(null, now);
      final updated = gov.copyWith(
        isGovernor: true,
        hoursUntilCoup: 48.0,
        lastSuppressedDate: now,
      );
      await saveDistrictGovernor(updated);
      await addNanoCrystals(updated.dailyYieldNanocrystals);
      await chargeWarChest(30);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return ConquestDistrictGovernor(
        lastSuppressedDate: now,
        hoursUntilCoup: 48.0,
      );
    }
  }

  static ConquestDistrictGovernor _buildDefaultDistrictGovernor([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    DateTime? latestRouteDate;
    if (routes != null && routes.isNotEmpty) {
      for (final r in routes) {
        final rec = r.recordedAt;
        if (rec != null) {
          if (latestRouteDate == null || rec.isAfter(latestRouteDate)) {
            latestRouteDate = rec;
          }
        }
      }
    }
    double hours = 48.0;
    if (latestRouteDate != null) {
      final elapsed = ref.difference(latestRouteDate).inMinutes / 60.0;
      hours = math.max(0.0, 48.0 - elapsed);
    }
    return ConquestDistrictGovernor(
      districtName: 'Centrální Metropole',
      isGovernor: true,
      governorRankTitle: 'Vrchní Guvernér Sektoru',
      hoursUntilCoup: hours,
      coupThreatenedRivalName: 'Syndikát Černého Křemene',
      requiredWorkoutKmToQuell: 2.5,
      dailyYieldNanocrystals: 120,
      lastSuppressedDate: latestRouteDate ?? ref,
    );
  }

  /// Load crafted Nanite Boosters from persistent storage
  static Future<List<ConquestNaniteBooster>> getNaniteBoosters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_naniteBoostersKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestNaniteBooster.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        return list;
      }
      final initial = _buildDefaultNaniteBoosters();
      await prefs.setString(
        _naniteBoostersKey,
        jsonEncode(initial.map((b) => b.toJson()).toList()),
      );
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultNaniteBoosters();
    }
  }

  /// Save boosters to storage
  static Future<void> saveNaniteBoosters(
    List<ConquestNaniteBooster> boosters,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _naniteBoostersKey,
        jsonEncode(boosters.map((b) => b.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Craft a tactical Nanite Booster in the Cyber-Forge
  static Future<ConquestNaniteBooster?> craftNaniteBooster(String type) async {
    try {
      int cost = 180;
      String title = 'Kinetický Overdrive (2× Palivo)';
      String desc = 'Zdvojnásobí kinetické palivo sklizené z příštího běhu.';
      String emoji = '⚡';

      if (type == 'shield_regenerator') {
        cost = 220;
        title = 'Kvantový Štítový Gel (+24h)';
        desc = 'Okamžitě přidá +24 hodin k trvání štítu kinetické baterie.';
        emoji = '🛡️';
      } else if (type == 'governor_diplomacy') {
        cost = 250;
        title = 'Guvernérský Dekret (+24h do puče)';
        desc = 'Zpacifikuje frakce a prodlouží lhůtu do puče o 24 hodin.';
        emoji = '📜';
      } else if (type == 'radar_amplifier') {
        cost = 200;
        title = 'Tachyonový Zesilovač (+50% dosah)';
        desc = 'Rozšiřuje rádius zabírání hexů při příštím výběhu.';
        emoji = '📡';
      }

      final balance = await getNanoCrystals();
      if (balance < cost) return null;

      final booster = ConquestNaniteBooster(
        id: 'booster_${DateTime.now().millisecondsSinceEpoch}',
        type: type,
        title: title,
        description: desc,
        iconEmoji: emoji,
        crystalCost: cost,
        isActive: false,
      );

      final current = (await getNaniteBoosters()).toList();
      current.add(booster);
      await saveNaniteBoosters(current);
      await spendNanoCrystals(cost);
      await chargeWarChest(25);
      return booster;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Activate a booster from inventory
  static Future<bool> activateNaniteBooster(String boosterId) async {
    try {
      final boosters = (await getNaniteBoosters()).toList();
      final index = boosters.indexWhere((b) => b.id == boosterId);
      if (index == -1) return false;

      final booster = boosters[index];
      if (booster.type == 'shield_regenerator') {
        boosters.removeAt(index);
        await saveNaniteBoosters(boosters);
        await fortifySector('alfa', duration: const Duration(hours: 24));
        return true;
      } else if (booster.type == 'governor_diplomacy') {
        final gov = await getDistrictGovernor();
        await saveDistrictGovernor(
          gov.copyWith(
            hoursUntilCoup: math.min(72.0, gov.hoursUntilCoup + 24.0),
          ),
        );
        boosters.removeAt(index);
        await saveNaniteBoosters(boosters);
        return true;
      }

      boosters[index] = booster.copyWith(
        isActive: true,
        activatedAt: DateTime.now(),
      );
      await saveNaniteBoosters(boosters);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestNaniteBooster> _buildDefaultNaniteBoosters() {
    return [
      const ConquestNaniteBooster(
        id: 'booster_init_1',
        type: 'kinetic_overdrive',
        title: 'Kinetický Overdrive (2× Palivo)',
        description: 'Zdvojnásobí kinetické palivo sklizené z příštího běhu.',
        iconEmoji: '⚡',
        crystalCost: 180,
        isActive: false,
      ),
      const ConquestNaniteBooster(
        id: 'booster_init_2',
        type: 'radar_amplifier',
        title: 'Tachyonový Zesilovač (+50% dosah)',
        description: 'Rozšiřuje rádius zabírání hexů při příštím výběhu.',
        iconEmoji: '📡',
        crystalCost: 200,
        isActive: false,
      ),
    ];
  }

  /// Load or evaluate athlete's Biome Mastery
  static Future<List<ConquestBiomeMastery>> getBiomeMasteries([
    List<GpsRoute>? routes,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_biomeMasteriesKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestBiomeMastery.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultBiomeMasteries(routes);
      await saveBiomeMasteries(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultBiomeMasteries(routes);
    }
  }

  static Future<void> saveBiomeMasteries(
    List<ConquestBiomeMastery> masteries,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _biomeMasteriesKey,
        jsonEncode(masteries.map((m) => m.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  static List<ConquestBiomeMastery> _buildDefaultBiomeMasteries([
    List<GpsRoute>? routes,
  ]) {
    double totalKm = 0.0;
    if (routes != null) {
      final distCalc = const ll.Distance();
      for (final r in routes) {
        var d = 0.0;
        for (var i = 0; i < r.points.length - 1; i++) {
          d += distCalc.as(ll.LengthUnit.Meter, r.points[i], r.points[i + 1]);
        }
        totalKm += d / 1000.0;
      }
    }
    final urbanKm = totalKm * 0.45;
    final trailKm = totalKm * 0.25;
    final elevKm = totalKm * 0.15;
    final waterKm = totalKm * 0.15;

    return [
      ConquestBiomeMastery(
        biomeName: 'Urban Speedway & Koridory',
        iconEmoji: '🏙️',
        loggedKm: urbanKm,
        level: urbanKm >= 15.0 ? (urbanKm >= 40.0 ? 3 : 2) : 1,
        activePerk: '+15% dividendy z městských hexů',
        nextLevelKm: urbanKm >= 15.0 ? 40.0 : 15.0,
      ),
      ConquestBiomeMastery(
        biomeName: 'Park & Lesní Trails',
        iconEmoji: '🌲',
        loggedKm: trailKm,
        level: trailKm >= 15.0 ? (trailKm >= 40.0 ? 3 : 2) : 1,
        activePerk: '+20% kinetického paliva v terénu',
        nextLevelKm: trailKm >= 15.0 ? 40.0 : 15.0,
      ),
      ConquestBiomeMastery(
        biomeName: 'Výškový Hřeben & Vrcholy',
        iconEmoji: '⛰️',
        loggedKm: elevKm,
        level: elevKm >= 10.0 ? (elevKm >= 25.0 ? 3 : 2) : 1,
        activePerk: '+10% krystalů za každých 100 m výšky',
        nextLevelKm: elevKm >= 10.0 ? 25.0 : 10.0,
      ),
      ConquestBiomeMastery(
        biomeName: 'Říční Nábřeží & Mosty',
        iconEmoji: '🌊',
        loggedKm: waterKm,
        level: waterKm >= 15.0 ? (waterKm >= 40.0 ? 3 : 2) : 1,
        activePerk: 'Rychlostní radary vyžadují o 5% nižší tempo',
        nextLevelKm: waterKm >= 15.0 ? 40.0 : 15.0,
      ),
    ];
  }

  /// Load autonomous patrol drones from storage or initialize defaults
  static Future<List<ConquestPatrolDrone>> getPatrolDrones([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_patrolDronesKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestPatrolDrone.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) {
          // Calculate flight battery decay based on elapsed hours
          final updated = list.map((d) {
            if (d.lastRechargedAt != null) {
              final elapsedHours =
                  now.difference(d.lastRechargedAt!).inMinutes / 60.0;
              final remaining = math.max(
                0.0,
                d.flightBatteryHours - elapsedHours * 0.5,
              );
              final isLanded = remaining <= 0.0;
              return d.copyWith(
                flightBatteryHours: remaining,
                isAirborne: !isLanded,
                isEmergencyLanded: isLanded,
              );
            }
            return d;
          }).toList();
          return updated;
        }
      }
      final initial = _buildDefaultPatrolDrones(routes, now);
      await savePatrolDrones(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultPatrolDrones(routes, now);
    }
  }

  /// Save patrol drones
  static Future<void> savePatrolDrones(List<ConquestPatrolDrone> drones) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _patrolDronesKey,
        jsonEncode(drones.map((d) => d.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Deploy drone to a different sector
  static Future<ConquestPatrolDrone?> redeployDrone(
    String droneId,
    String targetSectorId,
    String targetSectorName,
  ) async {
    try {
      final drones = (await getPatrolDrones()).toList();
      final index = drones.indexWhere((d) => d.id == droneId);
      if (index == -1) return null;
      final updated = drones[index].copyWith(
        assignedSectorId: targetSectorId,
        assignedSectorName: targetSectorName,
      );
      drones[index] = updated;
      await savePatrolDrones(drones);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Reboot landed drone or recharge battery
  static Future<ConquestPatrolDrone?> rebootOrRechargeDrone(
    String droneId, [
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final drones = (await getPatrolDrones(null, now)).toList();
      final index = drones.indexWhere((d) => d.id == droneId);
      if (index == -1) return null;
      final current = drones[index];
      final updated = current.copyWith(
        flightBatteryHours: 48.0,
        isAirborne: true,
        isEmergencyLanded: false,
        lastRechargedAt: now,
      );
      drones[index] = updated;
      await savePatrolDrones(drones);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  static List<ConquestPatrolDrone> _buildDefaultPatrolDrones([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    return [
      ConquestPatrolDrone(
        id: 'drone_sokol_1',
        name: 'Dron Sokol-1',
        callsign: 'SKL-01',
        assignedSectorId: 'alfa',
        assignedSectorName: 'Severovýchod (Sektor Alfa)',
        role: 'recon',
        iconEmoji: '🦅',
        flightBatteryHours: 42.0,
        maxBatteryHours: 48.0,
        isAirborne: true,
        dailyYieldCrystals: 45,
        dronePerkDescription:
            'Průzkumný skener: Sleduje pohyb nepřátel v Sektoru Alfa a přináší denní krystalové dividenda.',
        lastRechargedAt: ref,
      ),
      ConquestPatrolDrone(
        id: 'drone_sheriff_9',
        name: 'Interceptor Šerif-9',
        callsign: 'SHR-09',
        assignedSectorId: 'beta',
        assignedSectorName: 'Severozápad (Sektor Beta)',
        role: 'interceptor',
        iconEmoji: '🛸',
        flightBatteryHours: 36.0,
        maxBatteryHours: 48.0,
        isAirborne: true,
        dailyYieldCrystals: 50,
        dronePerkDescription:
            'Taktický interceptor: Hlídá trailové koridory a zpomaluje pokles guvernérské autority.',
        lastRechargedAt: ref,
      ),
      ConquestPatrolDrone(
        id: 'drone_condor_x',
        name: 'Stratodron Kondor-X',
        callsign: 'KND-0X',
        assignedSectorId: 'gamma',
        assignedSectorName: 'Jihozápad (Sektor Gamma)',
        role: 'harvester',
        iconEmoji: '🛰️',
        flightBatteryHours: 18.0,
        maxBatteryHours: 48.0,
        isAirborne: true,
        dailyYieldCrystals: 60,
        dronePerkDescription:
            'Výškový stratodron: Sbírá meteorologická data a násobí kinetické palivo nastoupaných metrů.',
        lastRechargedAt: ref,
      ),
    ];
  }

  /// Load expeditions from persistent storage
  static Future<List<ConquestExpedition>> getExpeditions([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_expeditionsKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestExpedition.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultExpeditions(routes, now);
      await saveExpeditions(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultExpeditions(routes, now);
    }
  }

  /// Save expeditions to persistent storage
  static Future<void> saveExpeditions(
    List<ConquestExpedition> expeditions,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _expeditionsKey,
        jsonEncode(expeditions.map((e) => e.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Claim an unlocked expedition vault reward
  static Future<ConquestExpedition?> claimExpeditionReward(
    String expeditionId,
  ) async {
    try {
      final expeditions = (await getExpeditions()).toList();
      final index = expeditions.indexWhere((e) => e.id == expeditionId);
      if (index == -1) return null;
      final current = expeditions[index];
      if (!current.isCompleted || current.isClaimed) return current;

      final updated = current.copyWith(isClaimed: true);
      expeditions[index] = updated;
      await saveExpeditions(expeditions);
      await addNanoCrystals(current.rewardCrystals);
      await chargeWarChest(35);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  static List<ConquestExpedition> _buildDefaultExpeditions([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestExpedition(
        id: 'expedition_alpine_summit',
        title: 'Expedice: Alpský Vrchol',
        description:
            'Vytrvalostní horský výstup. Nastoupej alespoň 100 výškových metrů na trase minimálně 5.0 km.',
        category: 'elevation',
        iconEmoji: '⛰️',
        requiredDistanceKm: 5.0,
        requiredElevationMeters: 100.0,
        rewardCrystals: 500,
        rewardVaultTitle: 'Relikviář Horských Titánů',
        unlockedPerkDescription:
            '+25% kinetické palivo z každého nastoupaného metru',
      ),
      const ConquestExpedition(
        id: 'expedition_half_marathon_recon',
        title: 'Expedice: Půlmaratonská Hlídka',
        description:
            'Masivní vytrvalostní průzkum okrajových hexů. Uběhni v kuse alespoň 15.0 km v jednom tréninku.',
        category: 'endurance',
        iconEmoji: '🛡️',
        requiredDistanceKm: 15.0,
        rewardCrystals: 650,
        rewardVaultTitle: 'Relikviář Nekonečného Běžce',
        unlockedPerkDescription:
            'Rozpad sektorů celého okresu trvale zpomalen o 20%',
      ),
      const ConquestExpedition(
        id: 'expedition_dawn_sweep',
        title: 'Expedice: Úsvitový Průzkum',
        description:
            'Rychlý přepad za rozbřesku. Zaznamenej ranní trénink před 8:00 o délce alespoň 5.0 km.',
        category: 'dawn',
        iconEmoji: '🌅',
        timeWindow: 'dawn',
        requiredDistanceKm: 5.0,
        rewardCrystals: 400,
        rewardVaultTitle: 'Relikviář Ranní Hvězdy',
        unlockedPerkDescription:
            'Dvojnásobný zisk krystalů z ranních běhů před 8:00',
      ),
      const ConquestExpedition(
        id: 'expedition_sub23_corridor',
        title: 'Expedice: Bleskový Koridor Sub-23',
        description:
            'Tachyonový rychlostní test. Běž alespoň 5.0 km průměrným tempem pod 4:36 min/km.',
        category: 'speed',
        iconEmoji: '⚡',
        requiredDistanceKm: 5.0,
        maxPaceMinKm: 4.60,
        rewardCrystals: 550,
        rewardVaultTitle: 'Relikviář Kvantové Rychlosti',
        unlockedPerkDescription:
            'Rozšiřuje dosah záboru hexů o +25% při tempu pod 4:45',
      ),
    ];
  }

  /// Load war banners from storage
  static Future<List<ConquestWarBanner>> getWarBanners([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_warBannersKey);
      if (raw != null) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestWarBanner.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultWarBanners(routes, now);
      await prefs.setString(
        _warBannersKey,
        jsonEncode(initial.map((b) => b.toJson()).toList()),
      );
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultWarBanners(routes, now);
    }
  }

  /// Save war banners to storage
  static Future<void> saveWarBanners(List<ConquestWarBanner> banners) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _warBannersKey,
        jsonEncode(banners.map((b) => b.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Plant a new war banner on a sector using nano-crystals
  static Future<ConquestWarBanner?> plantWarBanner({
    required String sectorId,
    required String sectorName,
    required String bannerType,
    required String title,
    required String motto,
    required String sigilEmoji,
  }) async {
    try {
      final currentCrystals = await getNanoCrystals();
      if (currentCrystals < 150) return null;

      final banners = (await getWarBanners()).toList();
      banners.removeWhere((b) => b.sectorId == sectorId);

      double defMult = 1.25;
      double yldMult = 1.20;
      if (bannerType == 'lightning') {
        defMult = 1.15;
        yldMult = 1.35;
      } else if (bannerType == 'alpine') {
        defMult = 1.35;
        yldMult = 1.15;
      } else if (bannerType == 'sentinel') {
        defMult = 1.20;
        yldMult = 1.25;
      }

      final newBanner = ConquestWarBanner(
        id: 'banner_${DateTime.now().millisecondsSinceEpoch}',
        sectorId: sectorId,
        sectorName: sectorName,
        bannerType: bannerType,
        title: title,
        sigilEmoji: sigilEmoji,
        level: 1,
        defenseMultiplier: defMult,
        yieldBonusMultiplier: yldMult,
        motto: motto,
        plantedAt: DateTime.now(),
        lastFortifiedAt: DateTime.now(),
        requiredKmToUpgrade: 10.0,
        currentFortifyKm: 0.0,
      );

      banners.add(newBanner);
      await saveWarBanners(banners);
      await spendNanoCrystals(150);
      return newBanner;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  /// Manually or physically fortify a war banner
  static Future<ConquestWarBanner?> fortifyWarBanner(
    String bannerId,
    double distanceKm,
  ) async {
    try {
      final banners = (await getWarBanners()).toList();
      final index = banners.indexWhere((b) => b.id == bannerId);
      if (index == -1) return null;

      final current = banners[index];
      final newFortifyKm = current.currentFortifyKm + distanceKm;
      ConquestWarBanner updated;

      if (newFortifyKm >= current.requiredKmToUpgrade && current.level < 5) {
        final newLevel = current.level + 1;
        updated = current.copyWith(
          level: newLevel,
          currentFortifyKm: 0.0,
          requiredKmToUpgrade: (current.requiredKmToUpgrade * 1.5)
              .roundToDouble(),
          defenseMultiplier: current.defenseMultiplier + 0.15,
          yieldBonusMultiplier: current.yieldBonusMultiplier + 0.10,
          lastFortifiedAt: DateTime.now(),
        );
        await addNanoCrystals(100 * newLevel);
        await chargeWarChest(25);
      } else {
        updated = current.copyWith(
          currentFortifyKm: newFortifyKm,
          lastFortifiedAt: DateTime.now(),
        );
      }

      banners[index] = updated;
      await saveWarBanners(banners);
      return updated;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return null;
    }
  }

  static List<ConquestWarBanner> _buildDefaultWarBanners([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    return [
      ConquestWarBanner(
        id: 'banner_resilience_centr',
        sectorId: 'sector_central_bastion',
        sectorName: 'Centrální Bašta',
        bannerType: 'resilience',
        title: 'Prapor Nezdolné Vytrvalosti',
        sigilEmoji: '🛡️',
        level: 1,
        defenseMultiplier: 1.25,
        yieldBonusMultiplier: 1.20,
        motto: 'Ani píď země bez boje!',
        plantedAt: ref.subtract(const Duration(days: 4)),
        lastFortifiedAt: ref.subtract(const Duration(days: 1)),
        requiredKmToUpgrade: 10.0,
        currentFortifyKm: 4.5,
      ),
      ConquestWarBanner(
        id: 'banner_lightning_corridor',
        sectorId: 'sector_north_corridor',
        sectorName: 'Severní Koridor',
        bannerType: 'lightning',
        title: 'Prapor Kinetického Blesku',
        sigilEmoji: '⚡',
        level: 1,
        defenseMultiplier: 1.15,
        yieldBonusMultiplier: 1.35,
        motto: 'Rychlost přetrhne každé pouto',
        plantedAt: ref.subtract(const Duration(days: 2)),
        lastFortifiedAt: ref.subtract(const Duration(hours: 12)),
        requiredKmToUpgrade: 10.0,
        currentFortifyKm: 7.2,
      ),
    ];
  }

  static const String _kineticRunesKey = 'conquest_kinetic_runes_v1';

  /// Load all kinetic runes, or initialize default ones
  static Future<List<ConquestKineticRune>> getKineticRunes([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kineticRunesKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultKineticRunes(routes, now);
        await saveKineticRunes(defaults);
        return defaults;
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestKineticRune.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultKineticRunes(routes, now);
    }
  }

  /// Save kinetic runes
  static Future<void> saveKineticRunes(List<ConquestKineticRune> runes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kineticRunesKey,
        jsonEncode(runes.map((r) => r.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Socket a forged rune into a territorial relic
  static Future<bool> socketRune({
    required String runeId,
    required String relicId,
  }) async {
    try {
      final runes = (await getKineticRunes()).toList();
      final index = runes.indexWhere((r) => r.id == runeId);
      if (index == -1) return false;
      if (!runes[index].isForged) return false;

      runes[index] = runes[index].copyWith(socketedRelicId: relicId);
      await saveKineticRunes(runes);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Unsocket a rune from its relic
  static Future<bool> unsocketRune({required String runeId}) async {
    try {
      final runes = (await getKineticRunes()).toList();
      final index = runes.indexWhere((r) => r.id == runeId);
      if (index == -1) return false;

      runes[index] = runes[index].copyWith(clearSocket: true);
      await saveKineticRunes(runes);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestKineticRune> _buildDefaultKineticRunes([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return const [
      ConquestKineticRune(
        id: 'rune_thunderstep',
        name: 'Runa Hromového Kroku',
        runeType: 'thunderstep',
        iconEmoji: '⚡',
        description:
            'Koncentruje explozivní rychlost sprintu přímo do relikvie.',
        physicalUnlockCondition:
            'Běh tempem rychlejším než 4:30 min/km (tempo 13.0+ km/h).',
        socketBonusDescription:
            '+18% bodový zisk ze sprintů a rychlostních pastí',
        bonusMultiplier: 1.18,
        isForged: false,
      ),
      ConquestKineticRune(
        id: 'rune_iron_breath',
        name: 'Runa Železného Dechu',
        runeType: 'iron_breath',
        iconEmoji: '🫁',
        description:
            'Nekonečná kardio vytrvalost a odolnost plic na dlouhých trasách.',
        physicalUnlockCondition:
            'Vytrvalostní trénink 12.0+ km v jednom zátahu.',
        socketBonusDescription:
            '+25% kapacita kinetické baterie a o 50% pomalejší úbytek',
        bonusMultiplier: 1.25,
        isForged: false,
      ),
      ConquestKineticRune(
        id: 'rune_alpine_ascent',
        name: 'Runa Horského Kamzíka',
        runeType: 'alpine_ascent',
        iconEmoji: '🏔️',
        description: 'Výbušná síla nohou zdolávající strmé svahy a kopce.',
        physicalUnlockCondition: 'Trénink s nastoupanými 100+ výškovými metry.',
        socketBonusDescription:
            '+30% krystalové dividendy v kopcovitých sektorech',
        bonusMultiplier: 1.30,
        isForged: false,
      ),
      ConquestKineticRune(
        id: 'rune_night_phantom',
        name: 'Runa Nočního Přízraku',
        runeType: 'night_phantom',
        iconEmoji: '🌙',
        description: 'Tajemná noční kinetická aura chránící běžce i za tmy.',
        physicalUnlockCondition:
            'Trénink v noci nebo za úsvitu (před 07:00 nebo po 21:00) na min. 3.0 km.',
        socketBonusDescription: '+20% obranný bonus proti frakčním obléháním',
        bonusMultiplier: 1.20,
        isForged: false,
      ),
      ConquestKineticRune(
        id: 'rune_titan_strike',
        name: 'Runa Titánského Úderu',
        runeType: 'titan_strike',
        iconEmoji: '⚔️',
        description: 'Bojovný zápal běžce, který drtí obranu a láme rekordy.',
        physicalUnlockCondition:
            'Trénink 8.0+ km v tempovém tempu (11.5+ km/h).',
        socketBonusDescription: '+22% efektivita modulů a obranných bašt',
        bonusMultiplier: 1.22,
        isForged: false,
      ),
    ];
  }

  static const String _citadelRaidsKey = 'conquest_citadel_raids_v1';

  /// Load enemy faction citadel raids from storage or initialize defaults
  static Future<List<ConquestCitadelRaid>> getCitadelRaids([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_citadelRaidsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultCitadelRaids(routes, referenceDate);
        await saveCitadelRaids(defaults);
        return defaults;
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestCitadelRaid.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultCitadelRaids(routes, referenceDate);
    }
  }

  /// Save enemy faction citadel raids to persistent storage
  static Future<void> saveCitadelRaids(List<ConquestCitadelRaid> raids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _citadelRaidsKey,
        jsonEncode(raids.map((r) => r.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Set the active target citadel raid
  static Future<bool> setActiveCitadelRaid({required String citadelId}) async {
    try {
      final raids = (await getCitadelRaids()).toList();
      final index = raids.indexWhere((r) => r.id == citadelId);
      if (index == -1) return false;

      for (int i = 0; i < raids.length; i++) {
        raids[i] = raids[i].copyWith(
          isActiveRaidTarget: raids[i].id == citadelId,
        );
      }
      await saveCitadelRaids(raids);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestCitadelRaid> _buildDefaultCitadelRaids([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return const [
      ConquestCitadelRaid(
        id: 'citadel_neon_syndicate',
        name: 'Neonová Akropole',
        factionName: 'Neon Runners Syndicate',
        factionBadge: '⚡',
        factionColorHex: '#06B6D4',
        loreDescription:
            'Pevnost kybernetického syndikátu v jádru nočního velkoměsta, chráněná pulzními poli a tachyonovými zábranami.',
        totalCitadelHp: 20.0,
        currentDamageDealt: 0.0,
        currentPhase: 1,
        isBreached: false,
        bountyNanoCrystals: 800,
        bountyWarChestCharge: 35,
        conquestTrophyTitle: 'Dobyvatel Akropole',
        activePerkUnlocked:
            '+20% sklizeň kinetického paliva ve všech nočních bězích',
        isActiveRaidTarget: true,
      ),
      ConquestCitadelRaid(
        id: 'citadel_cyber_vanguard',
        name: 'Kybernetický Monolit',
        factionName: 'Cyber Vanguard',
        factionBadge: '🛡️',
        factionColorHex: '#6366F1',
        loreDescription:
            'Masivní ocelová pevnost technologické předvoje. K prolomení jejího jádra je třeba zdolat desítky kilometrů v tempu.',
        totalCitadelHp: 35.0,
        currentDamageDealt: 0.0,
        currentPhase: 1,
        isBreached: false,
        bountyNanoCrystals: 1200,
        bountyWarChestCharge: 50,
        conquestTrophyTitle: 'Pokoritel Monolitu',
        activePerkUnlocked:
            '+30% obranný štít sektorů a o 50% pomalejší přirozený rozpad',
        isActiveRaidTarget: false,
      ),
      ConquestCitadelRaid(
        id: 'citadel_shadow_drifters',
        name: 'Hlubinná Pevnost Stínů',
        factionName: 'Shadow Drifters',
        factionBadge: '🌑',
        factionColorHex: '#EC4899',
        loreDescription:
            'Záhadná citadelová základna operující z podzemních a okrajových trailových zón. Její zničení vyžaduje extrémní vytrvalost.',
        totalCitadelHp: 50.0,
        currentDamageDealt: 0.0,
        currentPhase: 1,
        isBreached: false,
        bountyNanoCrystals: 1800,
        bountyWarChestCharge: 75,
        conquestTrophyTitle: 'Stínobijec',
        activePerkUnlocked:
            '+25% krystalové dividendy a okamžité odhalení všech skrytých anomálií',
        isActiveRaidTarget: false,
      ),
    ];
  }

  static const String _cyberAugmentsKey = 'conquest_cyber_augments_v1';

  /// Load cybernetic athletic augmentations from storage or initialize defaults
  static Future<List<ConquestCyberAugment>> getCyberAugments([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cyberAugmentsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultCyberAugments(routes, referenceDate);
        await saveCyberAugments(defaults);
        return defaults;
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestCyberAugment.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultCyberAugments(routes, referenceDate);
    }
  }

  /// Save cybernetic athletic augmentations to storage
  static Future<void> saveCyberAugments(
    List<ConquestCyberAugment> augments,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cyberAugmentsKey,
        jsonEncode(augments.map((a) => a.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Install a cybernetic augment using Nano-Crystals
  static Future<bool> installCyberAugment({required String augmentId}) async {
    try {
      final augments = (await getCyberAugments()).toList();
      final index = augments.indexWhere((a) => a.id == augmentId);
      if (index == -1) return false;

      final augment = augments[index];
      if (augment.isInstalled) return false;

      final currentBalance = await getNanoCrystals();
      if (currentBalance < augment.crystalCost) {
        return false;
      }

      await spendNanoCrystals(augment.crystalCost);

      augments[index] = augment.copyWith(
        isInstalled: true,
        installedAt: DateTime.now(),
      );
      await saveCyberAugments(augments);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestCyberAugment> _buildDefaultCyberAugments([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return const [
      ConquestCyberAugment(
        id: 'augment_kinetic_capacitor',
        name: 'Subdermální Kinetický Kondenzátor',
        category: 'endurance',
        iconEmoji: '⚡',
        description:
            'Nanotechnologická vlákna pod kůží akumulují mechanickou energii z každého dopadu chodidla a převádějí ji na čisté palivo.',
        tier: 1,
        crystalCost: 200,
        isInstalled: false,
        perkTitle: '+20% kinetické palivo z každého tréninku',
        perkDescription:
            'Zvyšuje sklizeň paliva pro štíty o 20% při každém offline běhu.',
        prerequisiteWorkoutDesc:
            'Doporučeno pro vytrvalostní běžce a udržování obranných štítů',
      ),
      ConquestCyberAugment(
        id: 'augment_myoneural_sprint',
        name: 'Myoneurální Sprintová Vlákna',
        category: 'speed',
        iconEmoji: '🏃',
        description:
            'Biotechnologická syntetická svalová vlákna optimalizují explozivní sílu při tempovém běhu a sprintech.',
        tier: 1,
        crystalCost: 350,
        isInstalled: false,
        perkTitle: '+50 nanokrystalů při tempu pod 5:00 min/km',
        perkDescription:
            'Odměňuje rychlé intervalové a tempové výběhy extra nanokrystaly.',
        prerequisiteWorkoutDesc:
            'Aktivuje se automaticky při průměrném tempu pod 5:00 min/km',
      ),
      ConquestCyberAugment(
        id: 'augment_tachyon_cardiac',
        name: 'Tachyonové Kardiální Jádro',
        category: 'combat',
        iconEmoji: '❤️‍🔥',
        description:
            'Optimalizovaný kardiální modul pumpující syntetickou energii pro maximální poškození nepřátelských opevnění.',
        tier: 2,
        crystalCost: 500,
        isInstalled: false,
        perkTitle: '+25% poškození Citadelám a Titánům',
        perkDescription:
            'Každý kilometr působí o 25% větší devastaci nepřátelským citadelám a okresním titánům.',
        prerequisiteWorkoutDesc:
            'Nezbytné pro nájezdy na nepřátelské pevnosti a boj s titány',
      ),
      ConquestCyberAugment(
        id: 'augment_lung_alveoli',
        name: 'Stratosférické Plicní Alveoly',
        category: 'elevation',
        iconEmoji: '🫁',
        description:
            'Syntetická plicní tkáň schopná maximální saturace kyslíkem v kopcovitém a horském profilu.',
        tier: 2,
        crystalCost: 650,
        isInstalled: false,
        perkTitle: '+30% bodů pokladnice při převýšení > 50 m',
        perkDescription:
            'Masivní navýšení bodů prestiže v okresní pokladnici při běhu v kopcovitém terénu.',
        prerequisiteWorkoutDesc: 'Vyžaduje alespoň 50 m nastoupaného převýšení',
      ),
      ConquestCyberAugment(
        id: 'augment_ocular_hud',
        name: 'Oční Taktický HUD',
        category: 'recon',
        iconEmoji: '👁️',
        description:
            'Retinální implantát promítající sken terénu, slabá místa protivníků a polohu vzácných okresních anomálií.',
        tier: 3,
        crystalCost: 850,
        isInstalled: false,
        perkTitle: '+100% krystalů za odhalení anomálie',
        perkDescription:
            'Zdvojnásobuje nanokrystalové odměny z každého nalezeného kontejneru či relikvie.',
        prerequisiteWorkoutDesc:
            'Doporučeno pro průzkumníky mapy a sběratele anomálií',
      ),
      ConquestCyberAugment(
        id: 'augment_apex_hyper_core',
        name: 'Apex Hyper-Kinetické Jádro',
        category: 'apex',
        iconEmoji: '🔮',
        description:
            'Legendární fúzní kybernetické jádro synchronizující veškeré tělesné i taktické systémy do ultimátní synergie.',
        tier: 3,
        crystalCost: 1200,
        isInstalled: false,
        perkTitle: 'Apex Aura: +15% ke všem krystalům a +10 válečná truhla',
        perkDescription:
            'Univerzální pasivní multiplikátor pro nejnáročnější atletické mistry.',
        prerequisiteWorkoutDesc:
            'Vrcholný technologický implantát pro nekompromisní nadvládu',
      ),
    ];
  }

  static const String _specialOperationsKey = 'conquest_special_operations_v1';

  /// Load special operations from storage or initialize defaults
  static Future<List<ConquestSpecialOperation>> getSpecialOperations([
    List<GpsRoute>? routes,
    DateTime? referenceDate,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_specialOperationsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultSpecialOperations(routes, referenceDate);
        await saveSpecialOperations(defaults);
        return defaults;
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestSpecialOperation.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultSpecialOperations(routes, referenceDate);
    }
  }

  /// Save special operations to storage
  static Future<void> saveSpecialOperations(
    List<ConquestSpecialOperation> operations,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _specialOperationsKey,
        jsonEncode(operations.map((o) => o.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Activate a special operation (only one active at a time)
  static Future<bool> activateSpecialOperation(String operationId) async {
    try {
      final ops = (await getSpecialOperations()).toList();
      final index = ops.indexWhere((o) => o.id == operationId);
      if (index == -1) return false;

      for (int i = 0; i < ops.length; i++) {
        ops[i] = ops[i].copyWith(isActive: ops[i].id == operationId);
      }
      await saveSpecialOperations(ops);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestSpecialOperation> _buildDefaultSpecialOperations([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return const [
      ConquestSpecialOperation(
        id: 'op_phantom_corridor',
        codename: 'Operace "Fantomový Koridor"',
        classification: 'Classified Level 1',
        iconBadge: '🦅',
        briefing:
            'Strategický průzkum vnějších sektorů okresu. Operativec musí otestovat radarové pokrytí, předvést rychlostní blitz a překonat terénní výškový zlom.',
        objectives: [
          ConquestOperationObjective(
            id: 'obj_phantom_dist',
            title: 'Hloubkový průzkum trasy',
            description:
                'Uraz celkem alespoň 6.0 km fyzickým během nebo jízdou.',
            metricType: 'distance',
            targetValue: 6.0,
            currentValue: 0.0,
            unit: 'km',
          ),
          ConquestOperationObjective(
            id: 'obj_phantom_pace',
            title: 'Rychlostní prolomení radaru',
            description: 'Zaběhni trénink s průměrným tempem pod 5:15 min/km.',
            metricType: 'pace',
            targetValue: 5.25,
            currentValue: 0.0,
            unit: 'min/km',
          ),
          ConquestOperationObjective(
            id: 'obj_phantom_elev',
            title: 'Překonání terénního hřebene',
            description: 'Nastoupej kumulativně alespoň 50 výškových metrů.',
            metricType: 'elevation',
            targetValue: 50.0,
            currentValue: 0.0,
            unit: 'm',
          ),
        ],
        isActive: true,
        rewardMedal: 'Medaile Fantomového Průzkumníka',
        rewardNanoCrystals: 500,
        rewardTreasuryPts: 750,
        rewardWarChestCharge: 35,
        perkUnlocked: '+15% vyšší dosah radaru při detekci supply dropů',
      ),
      ConquestSpecialOperation(
        id: 'op_iron_tempest',
        codename: 'Operace "Železná Bouře"',
        classification: 'Top Secret Level 2',
        iconBadge: '⚡',
        briefing:
            'Ofenzivní kampaň zaměřená na zdecimování nepřátelské infrastruktury a vybudování dominantního koridoru skrze kopcovitý horský profil.',
        objectives: [
          ConquestOperationObjective(
            id: 'obj_iron_dist',
            title: 'Dálkový pochod sil',
            description: 'Absolvuj kumulativně alespoň 12.0 km v ostrém tempu.',
            metricType: 'distance',
            targetValue: 12.0,
            currentValue: 0.0,
            unit: 'km',
          ),
          ConquestOperationObjective(
            id: 'obj_iron_pace',
            title: 'Úderný sprintový nápor',
            description:
                'Dosáhni tempa pod 5:00 min/km při běhu delším než 2 km.',
            metricType: 'pace',
            targetValue: 5.0,
            currentValue: 0.0,
            unit: 'min/km',
          ),
          ConquestOperationObjective(
            id: 'obj_iron_elev',
            title: 'Dobytí horského masivu',
            description: 'Překonej alespoň 100 m převýšení v kopcích.',
            metricType: 'elevation',
            targetValue: 100.0,
            currentValue: 0.0,
            unit: 'm',
          ),
        ],
        isActive: false,
        rewardMedal: 'Železný Kříž Hromu',
        rewardNanoCrystals: 850,
        rewardTreasuryPts: 1200,
        rewardWarChestCharge: 50,
        perkUnlocked:
            '+25% poškození Citadelám a 2× zrychlené nabíjení válečné truhly',
      ),
      ConquestSpecialOperation(
        id: 'op_apex_genesis',
        codename: 'Operace "Apex Genesis"',
        classification: 'Black Ops Level 3',
        iconBadge: '👑',
        briefing:
            'Vrcholná tajná operace nejvyššího velení. Vyžaduje absolutní fyzickou oddanost, maximální rychlost i extrémní vertikální stoupání pro nastolení trvalé nadvlády.',
        objectives: [
          ConquestOperationObjective(
            id: 'obj_apex_dist',
            title: 'Totální maratonský nápor',
            description: 'Naběhej 20.0 km v rámci operačního nasazení.',
            metricType: 'distance',
            targetValue: 20.0,
            currentValue: 0.0,
            unit: 'km',
          ),
          ConquestOperationObjective(
            id: 'obj_apex_pace',
            title: 'Supersonický intervalový segment',
            description: 'Zaznamenej trénink s tempem pod 4:40 min/km.',
            metricType: 'pace',
            targetValue: 4.67,
            currentValue: 0.0,
            unit: 'min/km',
          ),
          ConquestOperationObjective(
            id: 'obj_apex_elev',
            title: 'Stratosférický výstup',
            description: 'Nastoupej kumulativně alespoň 150 výškových metrů.',
            metricType: 'elevation',
            targetValue: 150.0,
            currentValue: 0.0,
            unit: 'm',
          ),
        ],
        isActive: false,
        rewardMedal: 'Hvězda Apex Operativce',
        rewardNanoCrystals: 1500,
        rewardTreasuryPts: 2500,
        rewardWarChestCharge: 75,
        perkUnlocked:
            'Apex Dominance: +30% ke všem krystalům a dividendám navždy',
      ),
    ];
  }

  static const String _combatDoctrinesKey = 'conquest_combat_doctrines_v1';

  /// Load combat doctrines from storage or initialize defaults
  static Future<List<ConquestCombatDoctrine>> getCombatDoctrines() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_combatDoctrinesKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultCombatDoctrines();
        await saveCombatDoctrines(defaults);
        return defaults;
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestCombatDoctrine.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultCombatDoctrines();
    }
  }

  /// Save combat doctrines to storage
  static Future<void> saveCombatDoctrines(
    List<ConquestCombatDoctrine> doctrines,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _combatDoctrinesKey,
        jsonEncode(doctrines.map((d) => d.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  static List<ConquestCombatDoctrine> _buildDefaultCombatDoctrines() {
    return [
      ConquestCombatDoctrine(
        id: 'doctrine_speed_cavalry',
        type: ConquestDoctrineType.speedCavalry,
        level: 1,
        currentXp: 0,
        xpToNextLevel: ConquestCombatDoctrine.requiredXpForLevel(1),
        totalXpAccumulated: 0,
        rankTitle: ConquestCombatDoctrine.rankForLevel(1),
        unlockedPerks: const ['Základní rychlostní telemetrie'],
      ),
      ConquestCombatDoctrine(
        id: 'doctrine_iron_infantry',
        type: ConquestDoctrineType.ironInfantry,
        level: 1,
        currentXp: 0,
        xpToNextLevel: ConquestCombatDoctrine.requiredXpForLevel(1),
        totalXpAccumulated: 0,
        rankTitle: ConquestCombatDoctrine.rankForLevel(1),
        unlockedPerks: const ['Standardní vytrvalostní plátování'],
      ),
      ConquestCombatDoctrine(
        id: 'doctrine_mountain_rangers',
        type: ConquestDoctrineType.mountainRangers,
        level: 1,
        currentXp: 0,
        xpToNextLevel: ConquestCombatDoctrine.requiredXpForLevel(1),
        totalXpAccumulated: 0,
        rankTitle: ConquestCombatDoctrine.rankForLevel(1),
        unlockedPerks: const ['Základní výšková stabilizace'],
      ),
      ConquestCombatDoctrine(
        id: 'doctrine_night_phantoms',
        type: ConquestDoctrineType.nightPhantoms,
        level: 1,
        currentXp: 0,
        xpToNextLevel: ConquestCombatDoctrine.requiredXpForLevel(1),
        totalXpAccumulated: 0,
        rankTitle: ConquestCombatDoctrine.rankForLevel(1),
        unlockedPerks: const ['Noční fotonová kamufláž'],
      ),
    ];
  }

  static List<String> getPerksForDoctrine(
    ConquestDoctrineType type,
    int level,
  ) {
    final perks = <String>[];
    switch (type) {
      case ConquestDoctrineType.speedCavalry:
        if (level >= 1) perks.add('Základní rychlostní telemetrie');
        if (level >= 2) perks.add('+15% Nanokrystalů z rychlostních radarů');
        if (level >= 3) {
          perks.add('Bleskový start: +20% zisk bodů za první 2 km');
        }
        if (level >= 4) {
          perks.add('Pace Overdrive: +25% poškození citadel při tempu < 4:30');
        }
        if (level >= 5) {
          perks.add('Zvuková bariéra: Trvalé snížení rozpadu štítů o 24h');
        }
        if (level >= 7) {
          perks.add('Tachyonový úder: Dvojnásobné krystaly ze všech sprintů');
        }
        if (level >= 10) {
          perks.add(
            'Maršál rychlosti: Okamžitá neutralizace nepřátelských léček',
          );
        }
        break;
      case ConquestDoctrineType.ironInfantry:
        if (level >= 1) perks.add('Standardní vytrvalostní plátování');
        if (level >= 2) {
          perks.add('+2 dny odolnosti sektorů proti rozpadu (decay)');
        }
        if (level >= 3) {
          perks.add('Logistická karavana: +30% nabíjení válečné truhly');
        }
        if (level >= 4) {
          perks.add('Těžká pěchota: +150 HP štítu všem dobytým hexům');
        }
        if (level >= 5) {
          perks.add('Dálkový pochod: +40% krystalů za běhy delší než 10 km');
        }
        if (level >= 7) {
          perks.add(
            'Nezlomná legie: Automatické odražení 1 nepřátelského obležení týdně',
          );
        }
        if (level >= 10) {
          perks.add('Maršál vytrvalosti: Trvalý status Vládce koridoru');
        }
        break;
      case ConquestDoctrineType.mountainRangers:
        if (level >= 1) perks.add('Základní výšková stabilizace');
        if (level >= 2) perks.add('+25% bodů za každý výškový metr na hřebeni');
        if (level >= 3) {
          perks.add('Kyslíkový booster: +10% regenerace kryopaliva');
        }
        if (level >= 4) {
          perks.add('Vrcholová hlídka: Rozšíření dosahu dronů o +2 km');
        }
        if (level >= 5) {
          perks.add(
            'Skalní pevnost: +50% obranný multiplikátor válečných zástav',
          );
        }
        if (level >= 7) {
          perks.add(
            'Kamenná lavina: +30% poškození nepřátelských bossů na kopcích',
          );
        }
        if (level >= 10) {
          perks.add(
            'Maršál velehor: Maximální dividendy ze všech horských sektorů',
          );
        }
        break;
      case ConquestDoctrineType.nightPhantoms:
        if (level >= 1) perks.add('Noční fotonová kamufláž');
        if (level >= 2) {
          perks.add('Úsvitová rosa: +50 krystalů za každý běh před 07:30');
        }
        if (level >= 3) {
          perks.add(
            'Noční přízrak: Ochrana před ztrátou pozic v rivalských duelech',
          );
        }
        if (level >= 4) {
          perks.add(
            'Stínový průzkum: +50% vyšší šance na odhalení kvantových anomálií',
          );
        }
        if (level >= 5) {
          perks.add(
            'Noční záškodník: Dvojnásobné narušení nepřátelských linií',
          );
        }
        if (level >= 7) {
          perks.add(
            'Černá operace: Okamžitá aktivace speciálních misí bez čekání',
          );
        }
        if (level >= 10) {
          perks.add(
            'Přízračný maršál: Dokonalé utajení celého domácího okresu',
          );
        }
        break;
    }
    return perks;
  }

  static const String _supplyConvoysKey = 'conquest_supply_convoys_v1';

  /// Load supply convoys from storage or initialize defaults
  static Future<List<ConquestSupplyConvoy>> getSupplyConvoys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_supplyConvoysKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultSupplyConvoys();
        await saveSupplyConvoys(defaults);
        return List<ConquestSupplyConvoy>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestSupplyConvoy.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestSupplyConvoy>.from(_buildDefaultSupplyConvoys());
    }
  }

  /// Save supply convoys to storage
  static Future<void> saveSupplyConvoys(
    List<ConquestSupplyConvoy> convoys,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _supplyConvoysKey,
        jsonEncode(convoys.map((c) => c.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Dispatch a supply convoy for physical escort
  static Future<bool> dispatchSupplyConvoy(String convoyId) async {
    try {
      final convoys = await getSupplyConvoys();
      final index = convoys.indexWhere((c) => c.id == convoyId);
      if (index == -1) return false;
      final convoy = convoys[index];
      if (!convoy.canDispatch) return false;

      // Only one convoy can be actively escorted at a time
      final hasActive = convoys.any((c) => c.isActive && c.id != convoyId);
      if (hasActive) return false;

      convoys[index] = convoy.copyWith(
        isDispatched: true,
        dispatchedAt: DateTime.now(),
      );
      await saveSupplyConvoys(convoys);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  static List<ConquestSupplyConvoy> _buildDefaultSupplyConvoys() {
    return const [
      ConquestSupplyConvoy(
        id: 'convoy_iron_fist',
        codename: 'Konvoj Železná Pěst',
        originSectorName: 'Sektor Alfa',
        destinationSectorName: 'Sektor Delta',
        targetDistanceKm: 5.0,
        maxAllowedPaceMinKm: 5.45,
        minElevationGainM: 20.0,
        rewardNanoCrystals: 450,
        rewardWarChestCharge: 35,
        rewardFortificationHours: 48,
        iconBadge: '🚚',
      ),
      ConquestSupplyConvoy(
        id: 'convoy_wolf_pack',
        codename: 'Eskorta Vlk-7',
        originSectorName: 'Sektor Beta',
        destinationSectorName: 'Sektor Gamma',
        targetDistanceKm: 8.0,
        maxAllowedPaceMinKm: 5.15,
        minElevationGainM: 50.0,
        rewardNanoCrystals: 750,
        rewardWarChestCharge: 50,
        rewardFortificationHours: 72,
        iconBadge: '🚛',
      ),
      ConquestSupplyConvoy(
        id: 'convoy_apex_titan',
        codename: 'Těžký Kolos Apex',
        originSectorName: 'Sektor Gamma',
        destinationSectorName: 'Bašta Sever (Alfa)',
        targetDistanceKm: 12.0,
        maxAllowedPaceMinKm: 4.85,
        minElevationGainM: 100.0,
        rewardNanoCrystals: 1200,
        rewardWarChestCharge: 70,
        rewardFortificationHours: 96,
        iconBadge: '🛡️',
      ),
    ];
  }

  static const String _orbitalSatellitesKey = 'conquest_orbital_satellites_v1';

  /// Load orbital satellites from storage or initialize defaults
  static Future<List<ConquestOrbitalSatellite>> getOrbitalSatellites([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_orbitalSatellitesKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultOrbitalSatellites(routes, now);
        await saveOrbitalSatellites(defaults);
        return List<ConquestOrbitalSatellite>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestOrbitalSatellite.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestOrbitalSatellite>.from(
        _buildDefaultOrbitalSatellites(routes, now),
      );
    }
  }

  /// Save orbital satellites to storage
  static Future<void> saveOrbitalSatellites(
    List<ConquestOrbitalSatellite> satellites,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _orbitalSatellitesKey,
        jsonEncode(satellites.map((s) => s.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Fire tactical Orbital Kinetic Strike
  static Future<Map<String, dynamic>> fireOrbitalStrike(
    String satelliteId, {
    String? targetType,
    String? targetId,
  }) async {
    try {
      final satellites = await getOrbitalSatellites();
      final index = satellites.indexWhere((s) => s.id == satelliteId);
      if (index == -1) return {'success': false, 'reason': 'Satelit nenalezen'};
      final sat = satellites[index];
      if (sat.availableKineticStrikes <= 0) {
        return {'success': false, 'reason': 'Žádné nabité kinetické střely'};
      }

      satellites[index] = sat.copyWith(
        availableKineticStrikes: sat.availableKineticStrikes - 1,
        totalStrikesFired: sat.totalStrikesFired + 1,
      );
      await saveOrbitalSatellites(satellites);

      bool hitTitan = false;
      String? titanName;
      final defeatedBosses = await getDefeatedTitanBosses();
      const bossIds = [
        'titan_alfa',
        'titan_beta',
        'titan_gamma',
        'titan_delta',
      ];
      final candidateBossId = (targetId != null && targetId.isNotEmpty)
          ? targetId
          : bossIds.firstWhere(
              (id) => !defeatedBosses.contains(id),
              orElse: () => '',
            );
      if (candidateBossId.isNotEmpty &&
          !defeatedBosses.contains(candidateBossId)) {
        await defeatTitanBoss(candidateBossId, 350);
        hitTitan = true;
        titanName = candidateBossId == 'titan_alfa'
            ? 'Titan Časovka Prime'
            : 'Titan Sektoru ($candidateBossId)';
      }

      int siegesDisrupted = 0;
      final defendedSieges = await getDefendedSieges();
      const siegeIds = ['siege_panthers_alfa', 'siege_volcano_gamma'];
      for (final sId in siegeIds) {
        if (!defendedSieges.contains(sId)) {
          await defendSiege(sId, 250);
          siegesDisrupted++;
        }
      }

      await chargeWarChest(25);
      return {
        'success': true,
        'satelliteName': sat.codename,
        'hitTitan': hitTitan,
        'titanName': titanName,
        'siegesDisrupted': siegesDisrupted,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestOrbitalSatellite> _buildDefaultOrbitalSatellites([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestOrbitalSatellite(
        id: 'sat_helios_4',
        codename: 'Helios-4 (Solární Průzkumník)',
        role: ConquestSatelliteRole.solarRecon,
        coverageArea: 'Sektory Alfa & Beta',
        physicalRequirementDesc: 'Tréninky za denního světla (08:00–18:00)',
        perkBenefitDesc:
            '+30% Nano-Krystalů ze všech aktivit & automatické odhalení anomálií',
        syncProgressPercentage: 65,
        isOperational: false,
        availableKineticStrikes: 0,
        orbitVisualAltitude: 'LEO 420 km (Sun-Synchronous)',
      ),
      const ConquestOrbitalSatellite(
        id: 'sat_aegis_7',
        codename: 'Aegis-7 (Iontový Štít)',
        role: ConquestSatelliteRole.kineticShield,
        coverageArea: 'Sektory Gamma & Delta',
        physicalRequirementDesc: 'Vytrvalostní běh nebo jízda ≥ 6.0 km',
        perkBenefitDesc:
            '-50% rychlost rozpadu území (decay) & pasivní ochrana před frakčními obleženími',
        syncProgressPercentage: 40,
        isOperational: false,
        availableKineticStrikes: 0,
        orbitVisualAltitude: 'MEO 2,050 km (Molniya Orbit)',
      ),
      const ConquestOrbitalSatellite(
        id: 'sat_tachyon_x',
        codename: 'Tachyon-X (Kinetický Paprsek)',
        role: ConquestSatelliteRole.tachyonStrike,
        coverageArea: 'Celý operační kvadrant',
        physicalRequirementDesc: 'Rychlostní intervaly a tempo ≤ 5:00 min/km',
        perkBenefitDesc:
            'Aktivuje orbitální kinetický úder (1000 DMG Titánovi nebo okamžité prolomení obležení)',
        syncProgressPercentage: 80,
        isOperational: false,
        availableKineticStrikes: 1,
        orbitVisualAltitude: 'GEO 35,786 km (Equatorial Strike)',
      ),
    ];
  }

  static const String _geothermalDrillsKey = 'conquest_geothermal_drills_v1';

  /// Load geothermal drills from storage or initialize defaults
  static Future<List<ConquestGeothermalDrill>> getGeothermalDrills([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_geothermalDrillsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultGeothermalDrills(routes, now);
        await saveGeothermalDrills(defaults);
        return List<ConquestGeothermalDrill>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestGeothermalDrill.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestGeothermalDrill>.from(
        _buildDefaultGeothermalDrills(routes, now),
      );
    }
  }

  /// Save geothermal drills to storage
  static Future<void> saveGeothermalDrills(
    List<ConquestGeothermalDrill> drills,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _geothermalDrillsKey,
        jsonEncode(drills.map((d) => d.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Vent geothermal plasma from a drill
  static Future<Map<String, dynamic>> ventGeothermalPlasma(
    String drillId,
  ) async {
    try {
      final drills = await getGeothermalDrills();
      final index = drills.indexWhere((d) => d.id == drillId);
      if (index == -1) return {'success': false, 'reason': 'Vrt nenalezen'};
      final drill = drills[index];
      if (drill.plasmaCoresExtracted <= 0 && !drill.isOverheated) {
        return {'success': false, 'reason': 'Žádné plazmové jádro k odvětrání'};
      }

      final newPlasmaCount = (drill.plasmaCoresExtracted - 1).clamp(0, 999);
      drills[index] = drill.copyWith(
        plasmaCoresExtracted: newPlasmaCount,
        isOverheated: false,
      );
      await saveGeothermalDrills(drills);

      // Award +200 nanocrystals, +25 war chest charge, and fortify sector (+72h)
      await addNanoCrystals(200);
      await chargeWarChest(25);
      await fortifySector(drill.sectorId, duration: const Duration(hours: 72));

      return {
        'success': true,
        'drillName': drill.name,
        'sectorId': drill.sectorId,
        'crystalsAwarded': 200,
        'warChestCharged': 25,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestGeothermalDrill> _buildDefaultGeothermalDrills([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestGeothermalDrill(
        id: 'drill_alfa',
        name: 'Hlubinný vrt Magma-1',
        sectorId: 'alfa',
        sectorName: 'Sektor Alfa',
        currentDepthMeters: 120.0,
        targetDepthMeters: 1000.0,
        tier: 1,
        plasmaCoresExtracted: 1,
        isOverheated: false,
      ),
      const ConquestGeothermalDrill(
        id: 'drill_beta',
        name: 'Kryo-Termální vrt Borealis',
        sectorId: 'beta',
        sectorName: 'Sektor Beta',
        currentDepthMeters: 60.0,
        targetDepthMeters: 1000.0,
        tier: 1,
        plasmaCoresExtracted: 0,
        isOverheated: false,
      ),
      const ConquestGeothermalDrill(
        id: 'drill_gamma',
        name: 'Vulkán-X Tlaková šachta',
        sectorId: 'gamma',
        sectorName: 'Sektor Gamma',
        currentDepthMeters: 280.0,
        targetDepthMeters: 1000.0,
        tier: 2,
        plasmaCoresExtracted: 1,
        isOverheated: false,
      ),
      const ConquestGeothermalDrill(
        id: 'drill_delta',
        name: 'Abyss-Prime Tektotická věž',
        sectorId: 'delta',
        sectorName: 'Sektor Delta',
        currentDepthMeters: 450.0,
        targetDepthMeters: 1000.0,
        tier: 2,
        plasmaCoresExtracted: 0,
        isOverheated: false,
      ),
    ];
  }

  static const String _hyperloopLinesKey = 'conquest_hyperloop_lines_v1';

  /// Load hyperloop lines from storage or initialize defaults
  static Future<List<ConquestHyperloopLine>> getHyperloopLines([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_hyperloopLinesKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultHyperloopLines(routes, now);
        await saveHyperloopLines(defaults);
        return List<ConquestHyperloopLine>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestHyperloopLine.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestHyperloopLine>.from(
        _buildDefaultHyperloopLines(routes, now),
      );
    }
  }

  /// Save hyperloop lines to storage
  static Future<void> saveHyperloopLines(
    List<ConquestHyperloopLine> lines,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _hyperloopLinesKey,
        jsonEncode(lines.map((l) => l.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Dispatch daily freight transit along an operational hyperloop line
  static Future<Map<String, dynamic>> dispatchHyperloopFreight(
    String lineId,
  ) async {
    try {
      final lines = await getHyperloopLines();
      final index = lines.indexWhere((l) => l.id == lineId);
      if (index == -1) {
        return {'success': false, 'reason': 'Trať Hyperloop nenalezena'};
      }
      final line = lines[index];
      if (!line.isOperational) {
        return {'success': false, 'reason': 'Trať je stále ve výstavbě'};
      }

      final now = DateTime.now();
      if (line.lastDispatchedAt != null &&
          now.difference(line.lastDispatchedAt!).inHours < 12) {
        return {
          'success': false,
          'reason': 'Nákladní souprava ještě nedokončila obrat (vyčkejte 12h)',
        };
      }

      lines[index] = line.copyWith(
        totalFreightRunsDispatched: line.totalFreightRunsDispatched + 1,
        lastDispatchedAt: now,
      );
      await saveHyperloopLines(lines);

      // Award daily freight yield, charge war chest, and fortify destination sector (+48h)
      await addNanoCrystals(line.dailyFreightCrystals);
      await chargeWarChest(20);
      await fortifySector(
        line.destinationSectorId,
        duration: const Duration(hours: 48),
      );

      return {
        'success': true,
        'lineName': line.name,
        'crystalsAwarded': line.dailyFreightCrystals,
        'destinationSector': line.destinationSectorName,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestHyperloopLine> _buildDefaultHyperloopLines([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestHyperloopLine(
        id: 'hyperloop_alfa_beta',
        name: 'Maglev Tubus Borealis (Alfa ➔ Beta)',
        originSectorId: 'alfa',
        originSectorName: 'Sektor Alfa',
        destinationSectorId: 'beta',
        destinationSectorName: 'Sektor Beta',
        totalLengthKm: 6.0,
        excavatedLengthKm: 3.5,
        transitSpeedKmh: 480.0,
        requiredPaceMinKm: 5.30,
        dailyFreightCrystals: 200,
        isOperational: false,
      ),
      const ConquestHyperloopLine(
        id: 'hyperloop_beta_gamma',
        name: 'Vulkanická Expresní Dráha (Beta ➔ Gamma)',
        originSectorId: 'beta',
        originSectorName: 'Sektor Beta',
        destinationSectorId: 'gamma',
        destinationSectorName: 'Sektor Gamma',
        totalLengthKm: 8.0,
        excavatedLengthKm: 1.2,
        transitSpeedKmh: 520.0,
        requiredPaceMinKm: 5.15,
        dailyFreightCrystals: 250,
        isOperational: false,
      ),
      const ConquestHyperloopLine(
        id: 'hyperloop_gamma_delta',
        name: 'Pneumatická Hlubina Prime (Gamma ➔ Delta)',
        originSectorId: 'gamma',
        originSectorName: 'Sektor Gamma',
        destinationSectorId: 'delta',
        destinationSectorName: 'Sektor Delta',
        totalLengthKm: 10.0,
        excavatedLengthKm: 0.0,
        transitSpeedKmh: 550.0,
        requiredPaceMinKm: 5.00,
        dailyFreightCrystals: 300,
        isOperational: false,
      ),
      const ConquestHyperloopLine(
        id: 'hyperloop_delta_alfa',
        name: 'Kvantová Okružní Magistrála (Delta ➔ Alfa)',
        originSectorId: 'delta',
        originSectorName: 'Sektor Delta',
        destinationSectorId: 'alfa',
        destinationSectorName: 'Sektor Alfa',
        totalLengthKm: 12.0,
        excavatedLengthKm: 0.0,
        transitSpeedKmh: 600.0,
        requiredPaceMinKm: 4.45,
        dailyFreightCrystals: 400,
        isOperational: false,
      ),
    ];
  }

  static const String _fusionReactorsKey = 'conquest_fusion_reactors_v1';

  /// Load fusion reactors from storage or initialize defaults
  static Future<List<ConquestFusionReactor>> getFusionReactors([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fusionReactorsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultFusionReactors(routes, now);
        await saveFusionReactors(defaults);
        return List<ConquestFusionReactor>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestFusionReactor.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestFusionReactor>.from(
        _buildDefaultFusionReactors(routes, now),
      );
    }
  }

  /// Save fusion reactors to storage
  static Future<void> saveFusionReactors(
    List<ConquestFusionReactor> reactors,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _fusionReactorsKey,
        jsonEncode(reactors.map((r) => r.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Insert a harvested precursor plasma core into a fusion reactor to supercharge output (+250 MW)
  static Future<Map<String, dynamic>> insertPlasmaCoreIntoReactor(
    String reactorId,
  ) async {
    try {
      final drills = await getGeothermalDrills();
      final drillIndex = drills.indexWhere((d) => d.plasmaCoresExtracted > 0);
      if (drillIndex == -1) {
        return {
          'success': false,
          'reason':
              'Nemáš žádná dostupná plazmová jádra (vrty musí dosáhnout převýšení)',
        };
      }

      final reactors = await getFusionReactors();
      final rIndex = reactors.indexWhere((r) => r.id == reactorId);
      if (rIndex == -1) {
        return {'success': false, 'reason': 'Fúzní reaktor nenalezen'};
      }

      // Consume plasma core from drill
      final drill = drills[drillIndex];
      drills[drillIndex] = drill.copyWith(
        plasmaCoresExtracted: (drill.plasmaCoresExtracted - 1).clamp(0, 99),
      );
      await saveGeothermalDrills(drills);

      // Power up reactor
      final reactor = reactors[rIndex];
      final newOutput = (reactor.outputMegawatts + 250.0).clamp(
        0.0,
        reactor.targetMegawatts,
      );
      final newContainment = (reactor.magneticContainment + 25.0).clamp(
        0.0,
        100.0,
      );
      final isNowOverdrive = newOutput >= reactor.targetMegawatts;

      reactors[rIndex] = reactor.copyWith(
        outputMegawatts: newOutput,
        magneticContainment: newContainment,
        plasmaCoresLoaded: reactor.plasmaCoresLoaded + 1,
        isOverdriveActive: isNowOverdrive || reactor.isOverdriveActive,
      );
      await saveFusionReactors(reactors);

      // Award bonus crystals for nuclear synergy
      await addNanoCrystals(100);

      return {
        'success': true,
        'reactorName': reactor.name,
        'newMegawatts': newOutput,
        'newContainment': newContainment,
        'isOverdrive': isNowOverdrive,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  /// Trigger an EMP overdrive plasma surge across the territory
  static Future<Map<String, dynamic>> triggerFusionSurge(
    String reactorId,
  ) async {
    try {
      final reactors = await getFusionReactors();
      final index = reactors.indexWhere((r) => r.id == reactorId);
      if (index == -1) {
        return {'success': false, 'reason': 'Fúzní reaktor nenalezen'};
      }

      final reactor = reactors[index];
      if (!reactor.isReadyForSurge) {
        return {
          'success': false,
          'reason': 'Reaktor ještě nedosáhl kapacity 1000 MW pro zážeh přepětí',
        };
      }

      final now = DateTime.now();
      reactors[index] = reactor.copyWith(
        outputMegawatts: 200.0, // baseline sustaining fusion
        isOverdriveActive: false,
        totalOverdriveSurges: reactor.totalOverdriveSurges + 1,
        lastSurgeAt: now,
      );
      await saveFusionReactors(reactors);

      // 1. Repel any active sieges targeting this sector
      if (reactor.sectorId == 'alfa') {
        await defendSiege('siege_panthers_alfa', 0);
      } else if (reactor.sectorId == 'gamma') {
        await defendSiege('siege_volcano_gamma', 0);
      } else {
        await defendSiege('siege_${reactor.sectorId}', 0);
      }

      // 2. Fortify sector with massive 96h shield
      await fortifySector(
        reactor.sectorId,
        duration: const Duration(hours: 96),
      );

      // 3. Award nanocrystals and charge War Chest
      await addNanoCrystals(350);
      await chargeWarChest(40);

      return {
        'success': true,
        'reactorName': reactor.name,
        'sectorName': reactor.sectorName,
        'crystalsAwarded': 350,
        'warChestCharged': 40,
        'shieldHours': 96,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestFusionReactor> _buildDefaultFusionReactors([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestFusionReactor(
        id: 'reactor_alfa',
        name: 'Fúzní Tokamak Alfa-Prime',
        sectorId: 'alfa',
        sectorName: 'Sektor Alfa',
        outputMegawatts: 450.0,
        targetMegawatts: 1000.0,
        magneticContainment: 65.0,
        plasmaCoresLoaded: 1,
        isOverdriveActive: false,
      ),
      const ConquestFusionReactor(
        id: 'reactor_beta',
        name: 'Magnetický Stellarator Beta-Lux',
        sectorId: 'beta',
        sectorName: 'Sektor Beta',
        outputMegawatts: 250.0,
        targetMegawatts: 1000.0,
        magneticContainment: 50.0,
        plasmaCoresLoaded: 0,
        isOverdriveActive: false,
      ),
      const ConquestFusionReactor(
        id: 'reactor_gamma',
        name: 'Kvantový Plazmový Jádrovník Gamma',
        sectorId: 'gamma',
        sectorName: 'Sektor Gamma',
        outputMegawatts: 100.0,
        targetMegawatts: 1000.0,
        magneticContainment: 40.0,
        plasmaCoresLoaded: 0,
        isOverdriveActive: false,
      ),
      const ConquestFusionReactor(
        id: 'reactor_delta',
        name: 'Termonukleární Sféra Delta',
        sectorId: 'delta',
        sectorName: 'Sektor Delta',
        outputMegawatts: 600.0,
        targetMegawatts: 1000.0,
        magneticContainment: 75.0,
        plasmaCoresLoaded: 2,
        isOverdriveActive: false,
      ),
    ];
  }

  static const String _forwardBasesKey = 'conquest_forward_bases_v1';

  /// Load forward operating bases from storage or initialize defaults
  static Future<List<ConquestForwardBase>> getForwardBases([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_forwardBasesKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultForwardBases(routes, now);
        await saveForwardBases(defaults);
        return List<ConquestForwardBase>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestForwardBase.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestForwardBase>.from(
        _buildDefaultForwardBases(routes, now),
      );
    }
  }

  /// Save forward operating bases to storage
  static Future<void> saveForwardBases(List<ConquestForwardBase> bases) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _forwardBasesKey,
        jsonEncode(bases.map((b) => b.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Upgrade a forward operating base to the next tier
  static Future<Map<String, dynamic>> upgradeForwardBase(String baseId) async {
    try {
      final bases = await getForwardBases();
      final index = bases.indexWhere((b) => b.id == baseId);
      if (index == -1) {
        return {'success': false, 'reason': 'Předsunutá základna nenalezena'};
      }

      final base = bases[index];
      if (base.isMaxTier) {
        return {
          'success': false,
          'reason': 'Základna již dosáhla maximální úrovně (Tier 4)',
        };
      }

      if (!base.isReadyToUpgrade) {
        return {
          'success': false,
          'reason':
              'Nedostatek stavebních bodů pro povýšení (trénuj v sektoru)',
        };
      }

      final nextTier = base.tier + 1;
      double nextTargetPoints = 600.0;
      if (nextTier == 3) nextTargetPoints = 1200.0;
      if (nextTier == 4) nextTargetPoints = 2500.0;

      bases[index] = base.copyWith(
        tier: nextTier,
        constructionPoints: 0.0,
        targetConstructionPoints: nextTargetPoints,
        garrisonStrength: base.garrisonStrength + 2,
        dailyYieldNanoCrystals: base.dailyYieldNanoCrystals + 100,
        isShieldPowered: true,
      );
      await saveForwardBases(bases);

      // Award upgrade bounty and fortify base sector
      await addNanoCrystals(250 * nextTier);
      await chargeWarChest(25);
      await fortifySector(base.sectorId, duration: const Duration(hours: 72));

      return {
        'success': true,
        'baseName': base.name,
        'newTier': nextTier,
        'tierTitle': bases[index].tierTitle,
        'garrison': bases[index].garrisonStrength,
        'crystalsAwarded': 250 * nextTier,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  /// Claim daily dividend yield from an established forward base
  static Future<Map<String, dynamic>> claimBaseDividends(String baseId) async {
    try {
      final bases = await getForwardBases();
      final index = bases.indexWhere((b) => b.id == baseId);
      if (index == -1) {
        return {'success': false, 'reason': 'Předsunutá základna nenalezena'};
      }

      final base = bases[index];
      final now = DateTime.now();
      if (base.lastYieldClaimedAt != null &&
          now.difference(base.lastYieldClaimedAt!).inHours < 18) {
        return {
          'success': false,
          'reason': 'Denní zásoby se ještě shromažďují (vyčkejte 18h)',
        };
      }

      bases[index] = base.copyWith(lastYieldClaimedAt: now);
      await saveForwardBases(bases);

      await addNanoCrystals(base.dailyYieldNanoCrystals);
      await chargeWarChest(15);

      return {
        'success': true,
        'baseName': base.name,
        'crystalsAwarded': base.dailyYieldNanoCrystals,
        'dividends': base.dailyYieldNanoCrystals,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestForwardBase> _buildDefaultForwardBases([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestForwardBase(
        id: 'fob_alfa',
        name: 'Předsunutá základna Valkýra',
        sectorId: 'alfa',
        sectorName: 'Sektor Alfa',
        tier: 1,
        constructionPoints: 120.0,
        targetConstructionPoints: 300.0,
        garrisonStrength: 2,
        dailyYieldNanoCrystals: 120,
        isShieldPowered: true,
        activeModule: 'radar_beacon',
        iconEmoji: '🏰',
      ),
      const ConquestForwardBase(
        id: 'fob_beta',
        name: 'Lesní outpost Zelená Stráž',
        sectorId: 'beta',
        sectorName: 'Sektor Beta',
        tier: 1,
        constructionPoints: 80.0,
        targetConstructionPoints: 300.0,
        garrisonStrength: 2,
        dailyYieldNanoCrystals: 100,
        isShieldPowered: false,
        activeModule: 'nanite_silo',
        iconEmoji: '🌲',
      ),
      const ConquestForwardBase(
        id: 'fob_gamma',
        name: 'Vysokohorská pevnost Titan-Peak',
        sectorId: 'gamma',
        sectorName: 'Sektor Gamma',
        tier: 2,
        constructionPoints: 240.0,
        targetConstructionPoints: 600.0,
        garrisonStrength: 4,
        dailyYieldNanoCrystals: 180,
        isShieldPowered: true,
        activeModule: 'defense_turret',
        iconEmoji: '⛰️',
      ),
      const ConquestForwardBase(
        id: 'fob_delta',
        name: 'Říční přístav Leviatan',
        sectorId: 'delta',
        sectorName: 'Sektor Delta',
        tier: 1,
        constructionPoints: 150.0,
        targetConstructionPoints: 300.0,
        garrisonStrength: 3,
        dailyYieldNanoCrystals: 140,
        isShieldPowered: false,
        activeModule: 'radar_beacon',
        iconEmoji: '⚓',
      ),
    ];
  }

  static const String _regionalWondersKey = 'conquest_regional_wonders_v1';

  /// Load monumental regional wonders from storage or initialize defaults
  static Future<List<ConquestRegionalWonder>> getRegionalWonders([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_regionalWondersKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultRegionalWonders(routes, now);
        await saveRegionalWonders(defaults);
        return List<ConquestRegionalWonder>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) =>
                ConquestRegionalWonder.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestRegionalWonder>.from(
        _buildDefaultRegionalWonders(routes, now),
      );
    }
  }

  /// Save regional wonders to storage
  static Future<void> saveRegionalWonders(
    List<ConquestRegionalWonder> wonders,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _regionalWondersKey,
        jsonEncode(wonders.map((w) => w.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Invest nanite crystals into a regional wonder to advance its construction
  static Future<Map<String, dynamic>> investInWonder(String wonderId) async {
    try {
      final currentCrystals = await getNanoCrystals();
      const cost = 200;
      if (currentCrystals < cost) {
        return {
          'success': false,
          'reason': 'Nedostatek nanokrystalů (vyžadováno $cost 💎)',
        };
      }

      final wonders = await getRegionalWonders();
      final index = wonders.indexWhere((w) => w.id == wonderId);
      if (index == -1) {
        return {'success': false, 'reason': 'Div regionu nenalezen'};
      }

      final wonder = wonders[index];
      if (wonder.isCompleted) {
        return {
          'success': false,
          'reason': 'Tento div regionu je již plně dokončen',
        };
      }

      await addNanoCrystals(-cost);

      // Advance wonder by +15 km or +150m elevation
      double newDist = wonder.currentDistanceKm;
      if (wonder.targetDistanceKm > 0) {
        newDist = math.min(wonder.targetDistanceKm, newDist + 15.0);
      }
      double newElev = wonder.currentElevationM;
      if (wonder.targetElevationM > 0) {
        newElev = math.min(wonder.targetElevationM, newElev + 150.0);
      }

      var updated = wonder.copyWith(
        currentDistanceKm: newDist,
        currentElevationM: newElev,
        crystalsInvested: wonder.crystalsInvested + cost,
      );

      bool justCompleted = false;
      if (!wonder.isCompleted && updated.isReadyToComplete) {
        updated = updated.copyWith(
          isCompleted: true,
          completedAt: DateTime.now(),
        );
        justCompleted = true;
        await addNanoCrystals(1000);
        await chargeWarChest(50);
      }

      wonders[index] = updated;
      await saveRegionalWonders(wonders);

      return {
        'success': true,
        'wonderTitle': wonder.title,
        'isCompleted': updated.isCompleted,
        'justCompleted': justCompleted,
        'wasCompleted': justCompleted,
        'progressRatio': updated.constructionProgressRatio,
        'crystalsInvested': updated.crystalsInvested,
        'newDistanceKm': updated.currentDistanceKm,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestRegionalWonder> _buildDefaultRegionalWonders([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    return [
      const ConquestRegionalWonder(
        id: 'wonder_atmospheric_cleaner',
        title: 'Věž Atmosférického Čističe Apex',
        sectorId: 'alfa',
        sectorName: 'Sektor Alfa',
        description:
            'Megastruktura filtrující tachyonové záření a stabilizující energetické pole celého distriktu.',
        passiveBonusDescription:
            '-50% rychlost samovolného rozpadu pro všechny sektory v regionu',
        iconEmoji: '🗼',
        targetDistanceKm: 100.0,
        currentDistanceKm: 35.0,
        targetElevationM: 1000.0,
        currentElevationM: 420.0,
      ),
      const ConquestRegionalWonder(
        id: 'wonder_tachyon_colosseum',
        title: 'Tachyonový Super-Kolizej',
        sectorId: 'beta',
        sectorName: 'Sektor Beta',
        description:
            'Monumentální tréninková aréna pro gladiátorské rychlostní duely a generování kinetických pulzů.',
        passiveBonusDescription:
            '+30% nanokrystalů ze všech zdrojů a 2x odměna za výhru v duelech',
        iconEmoji: '🏛️',
        targetDistanceKm: 80.0,
        currentDistanceKm: 25.0,
        targetFastWorkouts: 15,
        currentFastWorkouts: 4,
      ),
      const ConquestRegionalWonder(
        id: 'wonder_hydro_aqueduct',
        title: 'Sub-Oceánský Hydro-Akvadukt',
        sectorId: 'delta',
        sectorName: 'Sektor Delta',
        description:
            'Přímořský a říční kinetický přivaděč zajišťující nepřetržité zásobování říčního přístavu.',
        passiveBonusDescription:
            '+200 💎 pasivní denní zisk nanokrystalů pro válečnou pokladnu',
        iconEmoji: '🌊',
        targetDistanceKm: 150.0,
        currentDistanceKm: 60.0,
      ),
      const ConquestRegionalWonder(
        id: 'wonder_space_elevator',
        title: 'Orbitální Vesmírný Výtah Astra-1',
        sectorId: 'gamma',
        sectorName: 'Sektor Gamma',
        description:
            'Vysokohorský vesmírný výtah kotvící satelitní konstelaci s povrchovou infrastrukturou Titan-Peak.',
        passiveBonusDescription:
            '2x poškození titánů orbitálním úderem a okamžité nabíjení satelitů',
        iconEmoji: '🚀',
        targetDistanceKm: 200.0,
        currentDistanceKm: 45.0,
        targetElevationM: 2000.0,
        currentElevationM: 750.0,
      ),
    ];
  }

  static const String _chronoRiftsKey = 'conquest_chrono_rifts_v1';

  /// Load Precursor Chrono-Rifts from storage or initialize defaults
  static Future<List<ConquestChronoRift>> getChronoRifts([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_chronoRiftsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultChronoRifts(now);
        await saveChronoRifts(defaults);
        return List<ConquestChronoRift>.from(defaults);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (item) => ConquestChronoRift.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return List<ConquestChronoRift>.from(_buildDefaultChronoRifts(now));
    }
  }

  /// Save Precursor Chrono-Rifts to storage
  static Future<void> saveChronoRifts(List<ConquestChronoRift> rifts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _chronoRiftsKey,
        jsonEncode(rifts.map((r) => r.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Re-open an expired or stabilized Chrono-Rift using antimatter nanocrystals
  static Future<Map<String, dynamic>> reopenChronoRift(String riftId) async {
    try {
      final rifts = await getChronoRifts();
      final index = rifts.indexWhere((r) => r.id == riftId);
      if (index == -1) {
        return {'success': false, 'reason': 'Chrono-trhlina nenalezena'};
      }

      final rift = rifts[index];
      if (rift.isActive) {
        return {'success': false, 'reason': 'Tato trhlina je již aktivní'};
      }

      final currentCrystals = await getNanoCrystals();
      const cost = 150;
      if (currentCrystals < cost) {
        return {
          'success': false,
          'reason': 'Nedostatek nanokrystalů (vyžadováno $cost 💎)',
        };
      }

      await addNanoCrystals(-cost);

      final now = DateTime.now();
      final updated = rift.copyWith(
        isStabilized: false,
        expiresAt: now.add(const Duration(hours: 48)),
      );

      rifts[index] = updated;
      await saveChronoRifts(rifts);

      return {
        'success': true,
        'riftTitle': updated.title,
        'expiresAt': updated.expiresAt,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static List<ConquestChronoRift> _buildDefaultChronoRifts([DateTime? now]) {
    final baseTime = now ?? DateTime.now();
    return [
      ConquestChronoRift(
        id: 'rift_tachyon_warp',
        title: 'Tachyonová Dilatační Trhlina',
        sectorId: 'alfa',
        sectorName: 'Sektor Alfa',
        description:
            'Vysokorychlostní dilatace časoprostoru vyžadující bleskové tempo.',
        temporalDistortionLore:
            'Tachyonové částice urychlují metabolismus a rozbíjejí lokální kauzalitu.',
        iconEmoji: '⚡',
        themeColorHex: '#38BDF8',
        requirementType: ChronoRiftRequirementType.paceUnderThreshold,
        requirementValue: 4.75, // 4:45 min/km
        requirementDescription: 'Běh v tempu pod 4:45 min/km (min. 1 km)',
        crystalReward: 350,
        temporalPerkDescription:
            '+50% zisku paliva & -70% rozpad štítů na 3 dny',
        expiresAt: baseTime.add(const Duration(hours: 36)),
        isStabilized: false,
      ),
      ConquestChronoRift(
        id: 'rift_gravitational_anomaly',
        title: 'Gravitační Singularita Horizontu',
        sectorId: 'gamma',
        sectorName: 'Sektor Gamma',
        description:
            'Gravitační zkreslení vyžadující překonání prudkého převýšení.',
        temporalDistortionLore:
            'Zakřivení časoprostoru kolem horského masivu vytváří iluzi dvojnásobné gravitace.',
        iconEmoji: '⛰️',
        themeColorHex: '#A855F7',
        requirementType: ChronoRiftRequirementType.elevationClimb,
        requirementValue: 150.0, // 150 meters
        requirementDescription:
            'Překonání stoupání alespoň 150 výškových metrů',
        crystalReward: 400,
        temporalPerkDescription:
            '2x kinetická energie & fúzní MW pro obranné generátory',
        expiresAt: baseTime.add(const Duration(hours: 48)),
        isStabilized: false,
      ),
      ConquestChronoRift(
        id: 'rift_quantum_loop',
        title: 'Nekonečná Kvantová Smyčka',
        sectorId: 'delta',
        sectorName: 'Sektor Delta',
        description:
            'Prostorová smyčka vyžadující vytrvalostní běh na dlouhou vzdálenost.',
        temporalDistortionLore:
            'Trhlina nutí běžce opakovat stejný časový segment, dokud nedosáhne kritické kilometráže.',
        iconEmoji: '🌀',
        themeColorHex: '#10B981',
        requirementType: ChronoRiftRequirementType.longDistance,
        requirementValue: 10.0, // 10 km
        requirementDescription:
            'Dlouhý vytrvalostní trénink o délce alespoň 10.0 km',
        crystalReward: 500,
        temporalPerkDescription:
            'Okamžitá 100% stabilizace a obnova integrity sousedních sektorů',
        expiresAt: baseTime.add(const Duration(hours: 60)),
        isStabilized: false,
      ),
      ConquestChronoRift(
        id: 'rift_dawn_singularity',
        title: 'Singularita Ranního Úsvitu',
        sectorId: 'beta',
        sectorName: 'Sektor Beta',
        description:
            'Časový paradox aktivující se pouze za rozbřesku nebo hluboké noci.',
        temporalDistortionLore:
            'Atmosférické záření před východem slunce rezonuje s kvantovým jádrem.',
        iconEmoji: '🌌',
        themeColorHex: '#F59E0B',
        requirementType: ChronoRiftRequirementType.earlyMorningOrNight,
        requirementValue: 8.0, // before 8:00 or after 20:00
        requirementDescription:
            'Trénink v mezích nočního šera (před 08:00 nebo po 20:00)',
        crystalReward: 450,
        temporalPerkDescription:
            '+20% permanentní těžba krystalů ze všech farem',
        expiresAt: baseTime.add(const Duration(hours: 72)),
        isStabilized: false,
      ),
    ];
  }

  static const String _exoChassisKey = 'conquest_exo_chassis_v1';

  /// Load Modular Nanite Bio-Mech Exo-Chassis from storage or initialize defaults
  static Future<ConquestExoChassis> getExoChassis() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_exoChassisKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultExoChassis();
        await saveExoChassis(defaults);
        return defaults;
      }
      return ConquestExoChassis.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultExoChassis();
    }
  }

  /// Save Modular Nanite Bio-Mech Exo-Chassis to storage
  static Future<void> saveExoChassis(ConquestExoChassis chassis) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_exoChassisKey, jsonEncode(chassis.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Upgrade a specific Exo-Chassis module via nanocrystals or a Precursor Plasma Core
  static Future<Map<String, dynamic>> upgradeExoModule(
    String moduleId, {
    bool usePlasmaCore = false,
  }) async {
    try {
      final chassis = await getExoChassis();
      final index = chassis.modules.indexWhere((m) => m.id == moduleId);
      if (index == -1) {
        return {'success': false, 'reason': 'Modul nebyl nalezen'};
      }

      final module = chassis.modules[index];
      if (module.isMaxLevel) {
        return {
          'success': false,
          'reason': 'Modul již dosáhl maximální úrovně (Apex Mk.5)',
        };
      }

      int newInstalledCores = chassis.plasmaCoresInstalled;

      if (usePlasmaCore) {
        final drills = await getGeothermalDrills();
        final drillIndex = drills.indexWhere((d) => d.plasmaCoresExtracted > 0);
        if (drillIndex == -1) {
          return {
            'success': false,
            'reason': 'Nemáš žádná prekurzorová plazmová jádra k dispozici',
          };
        }
        final drill = drills[drillIndex];
        drills[drillIndex] = drill.copyWith(
          plasmaCoresExtracted: (drill.plasmaCoresExtracted - 1).clamp(0, 999),
        );
        await saveGeothermalDrills(drills);
        newInstalledCores += 1;
      } else {
        final cost = module.upgradeCostCrystals;
        final currentCrystals = await getNanoCrystals();
        if (currentCrystals < cost) {
          return {
            'success': false,
            'reason': 'Nedostatek nanokrystalů (vyžadováno $cost 💎)',
          };
        }
        await addNanoCrystals(-cost);
      }

      final nextLvl = module.level + 1;
      final updatedModule = module.copyWith(
        level: nextLvl,
        calibrationXp: 0,
        calibrationTargetXp: 200 * nextLvl,
      );

      final updatedModules = List<ConquestExoModule>.from(chassis.modules);
      updatedModules[index] = updatedModule;

      int currentTier = chassis.tier;
      final totalLevels = updatedModules.fold<int>(
        0,
        (sum, m) => sum + m.level,
      );
      if (currentTier < 4 && totalLevels >= (currentTier * 5)) {
        currentTier += 1;
      }

      final updatedChassis = chassis.copyWith(
        tier: currentTier,
        modules: updatedModules,
        plasmaCoresInstalled: newInstalledCores,
      );
      await saveExoChassis(updatedChassis);

      return {
        'success': true,
        'moduleName': updatedModule.name,
        'newLevel': updatedModule.level,
        'chassisTier': updatedChassis.tier,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  /// Trigger a temporary Overdrive state on the Exo-Chassis suit
  static Future<Map<String, dynamic>> triggerExoOverdrive() async {
    try {
      final chassis = await getExoChassis();
      if (chassis.isOverdriveCurrentlyActive) {
        return {'success': false, 'reason': 'Overdrive je již aktivní'};
      }

      const cost = 120;
      final currentCrystals = await getNanoCrystals();
      if (currentCrystals < cost) {
        return {
          'success': false,
          'reason': 'Nedostatek nanokrystalů (vyžadováno $cost 💎)',
        };
      }
      await addNanoCrystals(-cost);

      final now = DateTime.now();
      final updated = chassis.copyWith(
        isOverdriveActive: true,
        overdriveExpiresAt: now.add(const Duration(hours: 24)),
        overdriveActivationsCount: chassis.overdriveActivationsCount + 1,
      );
      await saveExoChassis(updated);

      return {'success': true, 'expiresAt': updated.overdriveExpiresAt};
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  static ConquestExoChassis _buildDefaultExoChassis() {
    return const ConquestExoChassis(
      id: 'chassis_prime',
      name: 'Kinetický Bio-Mech Exoskeleton',
      tier: 1,
      modules: [
        ConquestExoModule(
          id: 'module_hill_pistons',
          name: 'Pneumatické Vrchařské Písty',
          iconEmoji: '⛰️',
          description:
              'Posiluje biomechanický odraz do stoupání a vertikální kinetickou rekuperaci.',
          level: 1,
          calibrationXp: 0,
          calibrationTargetXp: 200,
          bonusPerkDescription:
              '+25% kinetické energie při běhu/jízdě do kopce',
          colorHex: '#38BDF8',
        ),
        ConquestExoModule(
          id: 'module_aero_fairing',
          name: 'Aerodynamický Tachyonový Plášť',
          iconEmoji: '⚡',
          description:
              'Snižuje odpor vzduchu při svižném tempu a zvyšuje výtěžnost nanokrystalů.',
          level: 1,
          calibrationXp: 0,
          calibrationTargetXp: 200,
          bonusPerkDescription:
              '+30% těžba nanokrystalů při tempu pod 5:00 min/km',
          colorHex: '#F59E0B',
        ),
        ConquestExoModule(
          id: 'module_endurance_dampener',
          name: 'Kvantový Vytrvalostní Tlumič',
          iconEmoji: '🌀',
          description:
              'Absorbuje svalové mikrootřesy při dlouhých bězích a šetří integritu štítu.',
          level: 1,
          calibrationXp: 0,
          calibrationTargetXp: 200,
          bonusPerkDescription:
              '2× výdrž kinetického štítu při tréninku nad 8.0 km',
          colorHex: '#10B981',
        ),
        ConquestExoModule(
          id: 'module_resonator_core',
          name: 'Bio-Syntetické Rezonanční Jádro',
          iconEmoji: '⚛️',
          description:
              'Centrální rezonátor integrující plazmová jádra z geotermálních vrtů.',
          level: 1,
          calibrationXp: 0,
          calibrationTargetXp: 200,
          bonusPerkDescription:
              '+50 💎 pasivní denní zisk za každé instalované jádro',
          colorHex: '#A855F7',
        ),
      ],
      plasmaCoresInstalled: 0,
      overdriveActivationsCount: 0,
      isOverdriveActive: false,
    );
  }

  // ==========================================
  // 1. TAKTICKÉ GADGETY PROTI AI RIVALŮM
  // ==========================================

  static List<ConquestTacticalGadget> _buildDefaultTacticalGadgets() {
    return const [
      ConquestTacticalGadget(
        id: 'gadget_emp_jammer',
        type: 'emp_jammer',
        name: 'EMP Rušička',
        description:
            'Vysílá mikrovlnný puls a zmrazí tempo vedoucího AI rivala na 48 hodin.',
        iconEmoji: '⚡',
        crystalCost: 150,
        durationHours: 48,
      ),
      ConquestTacticalGadget(
        id: 'gadget_tachyon_nitro',
        type: 'tachyon_nitro',
        name: 'Tachyonové Nitro',
        description:
            '+3.0 km virtuální náskok k tvému nejbližšímu tréninku proti rivalům.',
        iconEmoji: '🚀',
        crystalCost: 200,
        durationHours: 24,
      ),
      ConquestTacticalGadget(
        id: 'gadget_kinetic_siphon',
        type: 'kinetic_siphon',
        name: 'Kinetický Siphon',
        description:
            'Při výhře v ghost duelu nebo patroli ukradne rivalovi 2.0 km z jeho týdenního skóre.',
        iconEmoji: '🧲',
        crystalCost: 180,
        durationHours: 36,
      ),
      ConquestTacticalGadget(
        id: 'gadget_decoy_flare',
        type: 'decoy_flare',
        name: 'Návnada Decoy',
        description:
            'Odkloní útoky inkurzí a AI nájezdy do vedlejšího distriktu po dobu 48 hodin.',
        iconEmoji: '🎆',
        crystalCost: 120,
        durationHours: 48,
      ),
    ];
  }

  /// Load tactical gadgets from storage or initialize defaults
  static Future<List<ConquestTacticalGadget>> getTacticalGadgets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tacticalGadgetsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultTacticalGadgets();
        await saveTacticalGadgets(defaults);
        return defaults;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) =>
                ConquestTacticalGadget.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultTacticalGadgets();
    }
  }

  /// Save tactical gadgets to storage
  static Future<void> saveTacticalGadgets(
    List<ConquestTacticalGadget> gadgets,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(gadgets.map((g) => g.toJson()).toList());
      await prefs.setString(_tacticalGadgetsKey, encoded);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Buy and activate a tactical gadget against a rival or sector
  static Future<Map<String, dynamic>> buyAndActivateGadget(
    String gadgetId, {
    String? targetRivalId,
    String? targetRivalName,
  }) async {
    try {
      final gadgets = await getTacticalGadgets();
      final index = gadgets.indexWhere((g) => g.id == gadgetId);
      if (index == -1) {
        return {'success': false, 'reason': 'Gadget nebyl nalezen'};
      }
      final gadget = gadgets[index];
      if (gadget.isCurrentlyActive) {
        return {'success': false, 'reason': 'Tento gadget je již aktivní'};
      }
      final currentCrystals = await getNanoCrystals();
      if (currentCrystals < gadget.crystalCost) {
        return {
          'success': false,
          'reason':
              'Nedostatek nanokrystalů (vyžadováno ${gadget.crystalCost} 💎)',
        };
      }
      await addNanoCrystals(-gadget.crystalCost);
      final now = DateTime.now();
      final updated = gadget.copyWith(
        isActive: true,
        activatedAt: now,
        expiresAt: now.add(Duration(hours: gadget.durationHours)),
        targetRivalId: targetRivalId,
        targetRivalName: targetRivalName,
      );
      gadgets[index] = updated;
      await saveTacticalGadgets(gadgets);
      return {
        'success': true,
        'gadgetName': updated.name,
        'expiresAt': updated.expiresAt,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  // ==========================================
  // 2. ROGUELITE KARETNÍ DRAFT PO TRÉNINKU
  // ==========================================

  static List<ConquestRoguelitePerkCard> _buildDefaultPerkCards() {
    return const [
      ConquestRoguelitePerkCard(
        id: 'perk_speed_surge',
        title: 'Kinetický Trysk',
        description:
            '+20% k rychlostnímu hodnocení a tempu v duelech s rivaly.',
        category: 'speed',
        rarity: 'Vzácná',
        rarityColorHex: '#38BDF8',
        iconEmoji: '⚡',
        bonusMultiplier: 1.2,
        perkEffectType: 'speed_bonus',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_elevation_shield',
        title: 'Horský Štít',
        description:
            '+50% obnova integrity štítu za každý nastoupaný výškový metr.',
        category: 'elevation',
        rarity: 'Epická',
        rarityColorHex: '#A855F7',
        iconEmoji: '⛰️',
        bonusMultiplier: 1.5,
        perkEffectType: 'elevation_shield',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_finisher_battery',
        title: 'Finální Výboj',
        description:
            'Poslední kilometry tréninku dobíjejí baterii 2× rychleji.',
        category: 'endurance',
        rarity: 'Běžná',
        rarityColorHex: '#10B981',
        iconEmoji: '🔋',
        bonusMultiplier: 2.0,
        perkEffectType: 'finisher_battery',
      ),
    ];
  }

  static List<ConquestRoguelitePerkCard> _getAllPerksLibrary() {
    return const [
      ConquestRoguelitePerkCard(
        id: 'perk_speed_surge',
        title: 'Kinetický Trysk',
        description: '+20% k rychlostnímu hodnocení v duelech s rivaly.',
        category: 'speed',
        rarity: 'Vzácná',
        rarityColorHex: '#38BDF8',
        iconEmoji: '⚡',
        bonusMultiplier: 1.2,
        perkEffectType: 'speed_bonus',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_elevation_shield',
        title: 'Horský Štít',
        description: '+50% obnova integrity štítu za nastoupané metry.',
        category: 'elevation',
        rarity: 'Epická',
        rarityColorHex: '#A855F7',
        iconEmoji: '⛰️',
        bonusMultiplier: 1.5,
        perkEffectType: 'elevation_shield',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_finisher_battery',
        title: 'Finální Výboj',
        description:
            'Poslední 2 km tréninku dobíjejí kinetickou baterii 2× rychleji.',
        category: 'endurance',
        rarity: 'Běžná',
        rarityColorHex: '#10B981',
        iconEmoji: '🔋',
        bonusMultiplier: 2.0,
        perkEffectType: 'finisher_battery',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_night_crystals',
        title: 'Noční Lovec',
        description:
            'Běhy po 19:00 přinášejí +50% Nanokrystalů a bonusový loot.',
        category: 'economy',
        rarity: 'Vzácná',
        rarityColorHex: '#6366F1',
        iconEmoji: '🌙',
        bonusMultiplier: 1.5,
        perkEffectType: 'night_crystals',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_magnet_radius',
        title: 'Nanitový Magnet',
        description:
            'Zdvojnásobuje akční rádius pro sběr spadlých schránek na 150 metrů.',
        category: 'combat',
        rarity: 'Epická',
        rarityColorHex: '#EC4899',
        iconEmoji: '🧲',
        bonusMultiplier: 2.0,
        perkEffectType: 'magnet_radius',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_boss_slayer',
        title: 'Krotitel Titánů',
        description:
            'Útoky proti Titánům způsobují 2.5× větší poškození za každý kilometr.',
        category: 'combat',
        rarity: 'Legendární',
        rarityColorHex: '#F59E0B',
        iconEmoji: '👑',
        bonusMultiplier: 2.5,
        perkEffectType: 'boss_slayer',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_tactical_siphon',
        title: 'Kinetický Vampír',
        description:
            'Každý dokončený duel odsaje rivalovi 1.5 km do tvé týdenní ligy.',
        category: 'speed',
        rarity: 'Vzácná',
        rarityColorHex: '#F43F5E',
        iconEmoji: '🩸',
        bonusMultiplier: 1.3,
        perkEffectType: 'tactical_siphon',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_metropolitan_stride',
        title: 'Metropolitní Krok',
        description: '+30% bodů za obsazování sektorů v centrálním okrsku.',
        category: 'endurance',
        rarity: 'Běžná',
        rarityColorHex: '#14B8A6',
        iconEmoji: '🏙️',
        bonusMultiplier: 1.3,
        perkEffectType: 'metropolitan_stride',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_storm_chaser',
        title: 'Běžec Bouře',
        description:
            'Trénink s převýšením nad 100m přináší dvojnásobek kinetického paliva.',
        category: 'elevation',
        rarity: 'Epická',
        rarityColorHex: '#8B5CF6',
        iconEmoji: '⛈️',
        bonusMultiplier: 2.0,
        perkEffectType: 'storm_chaser',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_alchemist_pace',
        title: 'Alchymista Tempa',
        description:
            'Z každého kilometru pod 5:00 min/km vygeneruješ 40 💎 bonusových nanokrystalů.',
        category: 'economy',
        rarity: 'Epická',
        rarityColorHex: '#EAB308',
        iconEmoji: '⚗️',
        bonusMultiplier: 1.5,
        perkEffectType: 'alchemist_pace',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_apex_predator',
        title: 'Apex Predátor',
        description:
            'Zvyšuje útok proti rivalům a zaručuje bonus +500 💎 v nedělním Grand Prix.',
        category: 'combat',
        rarity: 'Legendární',
        rarityColorHex: '#EF4444',
        iconEmoji: '🦖',
        bonusMultiplier: 2.0,
        perkEffectType: 'apex_predator',
      ),
      ConquestRoguelitePerkCard(
        id: 'perk_trailblazer_spark',
        title: 'Jiskra Průzkumníka',
        description:
            'Průzkum nových tras a neproběhnutých hexů přináší 3× větší válečnou kořist.',
        category: 'endurance',
        rarity: 'Vzácná',
        rarityColorHex: '#06B6D4',
        iconEmoji: '🧭',
        bonusMultiplier: 3.0,
        perkEffectType: 'trailblazer_spark',
      ),
    ];
  }

  /// Generate 3 random cards for the post-workout Roguelite Draft
  static List<ConquestRoguelitePerkCard> generatePerkDraft({int seed = 0}) {
    final pool = _getAllPerksLibrary();
    final random = math.Random(
      seed != 0 ? seed : DateTime.now().millisecondsSinceEpoch,
    );
    final shuffled = List<ConquestRoguelitePerkCard>.from(pool)
      ..shuffle(random);
    return shuffled.take(3).toList();
  }

  /// Load active drafted perk cards from storage
  static Future<List<ConquestRoguelitePerkCard>> getActivePerkCards() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_activePerkCardsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultPerkCards();
        await saveActivePerkCards(defaults);
        return defaults;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) => ConquestRoguelitePerkCard.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .where((p) => !p.isExpired)
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultPerkCards();
    }
  }

  /// Save active perk cards to storage
  static Future<void> saveActivePerkCards(
    List<ConquestRoguelitePerkCard> cards,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(cards.map((c) => c.toJson()).toList());
      await prefs.setString(_activePerkCardsKey, encoded);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Draft a perk card into the player's active deck (max 4 cards)
  static Future<Map<String, dynamic>> draftPerkCard(
    ConquestRoguelitePerkCard card,
  ) async {
    try {
      final current = await getActivePerkCards();
      final now = DateTime.now();
      final draftedCard = card.copyWith(
        isDrafted: true,
        draftedAt: now,
        expiresAt: now.add(const Duration(days: 7)),
      );
      final updated = List<ConquestRoguelitePerkCard>.from(
        current.where((p) => p.id != card.id),
      );
      if (updated.length >= 4) {
        updated.removeAt(0); // Evict oldest
      }
      updated.add(draftedCard);
      await saveActivePerkCards(updated);
      return {'success': true, 'cardTitle': draftedCard.title};
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  // ==========================================
  // 3. ZLATÉ ZÓNY & SPADLÉ SCHRÁNKY (WORLD EVENTS)
  // ==========================================

  static List<ConquestWorldEvent> _buildDefaultWorldEvents(
    List<GpsRoute> routes, [
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    double baseLat = 50.0755;
    double baseLng = 14.4378;

    if (routes.isNotEmpty && routes.first.points.isNotEmpty) {
      final pts = routes.first.points;
      baseLat = pts.first.latitude;
      baseLng = pts.first.longitude;
    }

    return [
      ConquestWorldEvent(
        id: 'event_meteor_1',
        title: 'Nanitový Meteorit',
        description:
            'Kinetický impakt v okrsku. Proběhni do 75 m a seber krystalické jádro!',
        category: 'meteor_shower',
        iconEmoji: '☄️',
        latitude: baseLat + 0.0018,
        longitude: baseLng + 0.0015,
        radiusMeters: 75.0,
        rewardCrystals: 250,
        rewardKineticFuel: 30,
        expiresAt: ref.add(const Duration(hours: 36)),
      ),
      ConquestWorldEvent(
        id: 'event_smuggler_cache',
        title: 'Spadlá Pašerácká Schránka',
        description:
            'Vojenský dron shodil pašeráckou schránku s taktickým gadgetem a surovinami.',
        category: 'smuggler_cache',
        iconEmoji: '📦',
        latitude: baseLat - 0.0022,
        longitude: baseLng + 0.0028,
        radiusMeters: 75.0,
        rewardCrystals: 350,
        rewardKineticFuel: 40,
        rewardGadgetType: 'tachyon_nitro',
        expiresAt: ref.add(const Duration(hours: 48)),
      ),
      ConquestWorldEvent(
        id: 'event_bounty_target',
        title: 'Holografická Zlatá Brána',
        description:
            'Anomální bod s vysokou koncentrací energie. Zaručuje 500 Nanokrystalů!',
        category: 'bounty_target',
        iconEmoji: '🎯',
        latitude: baseLat + 0.0035,
        longitude: baseLng - 0.0020,
        radiusMeters: 75.0,
        rewardCrystals: 500,
        rewardKineticFuel: 50,
        expiresAt: ref.add(const Duration(hours: 24)),
      ),
    ];
  }

  /// Load world events from persistent storage
  static Future<List<ConquestWorldEvent>> getWorldEvents([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_worldEventsKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultWorldEvents(routes ?? const [], now);
        await saveWorldEvents(defaults);
        return defaults;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) => ConquestWorldEvent.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultWorldEvents(routes ?? const [], now);
    }
  }

  /// Save world events to persistent storage
  static Future<void> saveWorldEvents(List<ConquestWorldEvent> events) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(events.map((e) => e.toJson()).toList());
      await prefs.setString(_worldEventsKey, encoded);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Check proximity of workout route points to world events and collect rewards
  static Future<List<ConquestWorldEvent>> checkAndCollectWorldEvents(
    List<ll.LatLng> routePoints, {
    double radiusMultiplier = 1.0,
    List<GpsRoute>? routes,
  }) async {
    try {
      if (routePoints.isEmpty) return const [];
      final events = await getWorldEvents(routes);
      final distCalc = const ll.Distance();
      final collected = <ConquestWorldEvent>[];
      bool changed = false;

      for (int i = 0; i < events.length; i++) {
        final ev = events[i];
        if (ev.isCollected || ev.isExpired) continue;
        final targetPt = ll.LatLng(ev.latitude, ev.longitude);
        final effectiveRadius = ev.radiusMeters * radiusMultiplier;

        bool touched = false;
        for (final pt in routePoints) {
          if (distCalc.as(ll.LengthUnit.Meter, pt, targetPt) <=
              effectiveRadius) {
            touched = true;
            break;
          }
        }

        if (touched) {
          final updated = ev.copyWith(
            isCollected: true,
            collectedAt: DateTime.now(),
          );
          events[i] = updated;
          collected.add(updated);
          changed = true;
          await addNanoCrystals(ev.rewardCrystals);

          if (ev.rewardGadgetType != null) {
            final gadgets = await getTacticalGadgets();
            final gIdx = gadgets.indexWhere(
              (g) => g.type == ev.rewardGadgetType,
            );
            if (gIdx != -1) {
              final g = gadgets[gIdx];
              final now = DateTime.now();
              gadgets[gIdx] = g.copyWith(
                isActive: true,
                activatedAt: now,
                expiresAt: now.add(Duration(hours: g.durationHours)),
              );
              await saveTacticalGadgets(gadgets);
            }
          }
        }
      }

      if (changed) {
        await saveWorldEvents(events);
      }
      return collected;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const [];
    }
  }

  // ==========================================
  // 4. NEDĚLNÍ GRAND PRIX
  // ==========================================

  static ConquestSundayGrandPrixState _buildSundayGrandPrixState(
    List<ConquestLocalRival> rivals, [
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    final isSunday = ref.weekday == DateTime.sunday;
    final isGrandPrixActive = isSunday && ref.hour >= 16;
    final sundayEnd = DateTime(ref.year, ref.month, ref.day, 23, 59, 59);

    double playerWeeklyKm = 15.0;
    if (rivals.isNotEmpty) {
      final primary = rivals.first;
      playerWeeklyKm = (primary.weeklyKm + primary.playerLeadKm).clamp(
        0.0,
        9999.0,
      );
    }

    final allWeeklyDistances = <double>[playerWeeklyKm];
    for (final r in rivals) {
      allWeeklyDistances.add(r.weeklyKm);
    }
    allWeeklyDistances.sort((a, b) => b.compareTo(a));
    final currentRank = (allWeeklyDistances.indexOf(playerWeeklyKm) + 1).clamp(
      1,
      4,
    );

    double leadOrDeficit = 0.0;
    if (rivals.isNotEmpty) {
      leadOrDeficit = rivals.first.playerLeadKm;
    }

    return ConquestSundayGrandPrixState(
      isActive: isGrandPrixActive,
      closesAt: sundayEnd,
      currentRank: currentRank,
      playerWeeklyKm: playerWeeklyKm,
      leadOrDeficitKm: leadOrDeficit,
      isChampionTitleAwarded: currentRank == 1,
      hasClaimedCeremony: false,
    );
  }

  /// Load or evaluate Sunday Grand Prix state
  static Future<ConquestSundayGrandPrixState> getSundayGrandPrixState([
    List<ConquestLocalRival>? rivals,
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_grandPrixStateKey);
      final ref = now ?? DateTime.now();
      if (raw != null && raw.isNotEmpty) {
        final parsed = ConquestSundayGrandPrixState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        final isSunday = ref.weekday == DateTime.sunday;
        final shouldBeActive = isSunday && ref.hour >= 16;
        if (parsed.isActive != shouldBeActive) {
          return _buildSundayGrandPrixState(rivals ?? const [], ref);
        }
        return parsed;
      }
      final computed = _buildSundayGrandPrixState(rivals ?? const [], ref);
      await saveSundayGrandPrixState(computed);
      return computed;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildSundayGrandPrixState(rivals ?? const [], now);
    }
  }

  /// Save Sunday Grand Prix state
  static Future<void> saveSundayGrandPrixState(
    ConquestSundayGrandPrixState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_grandPrixStateKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Claim the weekly Grand Prix ceremony reward
  static Future<Map<String, dynamic>> claimGrandPrixCeremony() async {
    try {
      final state = await getSundayGrandPrixState();
      if (state.hasClaimedCeremony) {
        return {'success': false, 'reason': 'Ceremonie již byla vyzvednuta'};
      }
      final rewardBonus = state.currentRank == 1
          ? 500
          : (state.currentRank == 2 ? 300 : 150);
      await addNanoCrystals(rewardBonus);
      final updated = state.copyWith(hasClaimedCeremony: true);
      await saveSundayGrandPrixState(updated);
      return {
        'success': true,
        'rewardCrystals': rewardBonus,
        'rank': state.currentRank,
        'isChampion': state.isChampionTitleAwarded,
      };
    } catch (e) {
      return {'success': false, 'reason': e.toString()};
    }
  }

  /// Load kinetic combo multiplier state from persistent storage
  static Future<ConquestKineticComboState> getKineticComboState([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kineticComboStateKey);
      final ref = now ?? DateTime.now();
      if (raw != null && raw.isNotEmpty) {
        final parsed = ConquestKineticComboState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        // If expired, reset streak but preserve career stats and available shields
        if (parsed.comboExpiresAt != null &&
            ref.isAfter(parsed.comboExpiresAt!)) {
          final reset = parsed.copyWith(currentStreakDays: 0, multiplier: 1.0);
          await saveKineticComboState(reset);
          return reset;
        }
        return parsed;
      }
      return const ConquestKineticComboState();
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const ConquestKineticComboState();
    }
  }

  /// Save kinetic combo multiplier state
  static Future<void> saveKineticComboState(
    ConquestKineticComboState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kineticComboStateKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Purchase and activate a 24h Freeze Shield (Kinetická pojistka) to protect streak on rest days
  static Future<Map<String, dynamic>> buyAndActivateComboFreezeShield([
    DateTime? now,
  ]) async {
    try {
      final state = await getKineticComboState(now);
      final ref = now ?? DateTime.now();

      // Check if user has an inventory shield or enough nano crystals (cost: 80 crystals)
      if (state.freezeShieldsAvailable > 0) {
        final baseExpiry =
            state.comboExpiresAt != null && state.comboExpiresAt!.isAfter(ref)
            ? state.comboExpiresAt!
            : ref.add(const Duration(hours: 24));
        final updated = state.copyWith(
          freezeShieldsAvailable: state.freezeShieldsAvailable - 1,
          comboExpiresAt: baseExpiry.add(const Duration(hours: 24)),
        );
        await saveKineticComboState(updated);
        return {
          'success': true,
          'message':
              'Kinetická pojistka aktivována ze zásob! Série prodloužena o +24 hodin.',
          'state': updated,
        };
      } else {
        final currentCrystals = await getNanoCrystals();
        const cost = 80;
        if (currentCrystals < cost) {
          return {
            'success': false,
            'message':
                'Nedostatek Nanokrystalů! Kinetická pojistka stojí $cost 💎 (máš $currentCrystals 💎).',
            'state': state,
          };
        }
        await addNanoCrystals(-cost);
        final baseExpiry =
            state.comboExpiresAt != null && state.comboExpiresAt!.isAfter(ref)
            ? state.comboExpiresAt!
            : ref.add(const Duration(hours: 24));
        final updated = state.copyWith(
          comboExpiresAt: baseExpiry.add(const Duration(hours: 24)),
        );
        await saveKineticComboState(updated);
        return {
          'success': true,
          'message':
              'Kinetická pojistka zakoupena (-$cost 💎) a aktivována! Série prodloužena o +24 hodin.',
          'state': updated,
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Chyba při aktivaci pojistky: $e'};
    }
  }

  /// Load or generate dynamic atmospheric biome anomalies for sectors
  static Future<List<ConquestSectorBiomeAnomaly>> getSectorBiomeAnomalies([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sectorBiomeAnomaliesKey);
      final ref = now ?? DateTime.now();
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (e) => ConquestSectorBiomeAnomaly.fromJson(
                e as Map<String, dynamic>,
              ),
            )
            .toList();
        // If all expired, regenerate fresh anomalies
        if (list.every((a) => a.isExpired)) {
          final refreshed = _buildDefaultSectorBiomeAnomalies(ref);
          await saveSectorBiomeAnomalies(refreshed);
          return refreshed;
        }
        return list;
      }
      final defaults = _buildDefaultSectorBiomeAnomalies(ref);
      await saveSectorBiomeAnomalies(defaults);
      return defaults;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultSectorBiomeAnomalies(now);
    }
  }

  /// Save sector biome anomalies to storage
  static Future<void> saveSectorBiomeAnomalies(
    List<ConquestSectorBiomeAnomaly> anomalies,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _sectorBiomeAnomaliesKey,
        jsonEncode(anomalies.map((a) => a.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Generate deterministic 48h offline sector biome & atmospheric anomalies
  static List<ConquestSectorBiomeAnomaly> _buildDefaultSectorBiomeAnomalies([
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    return [
      ConquestSectorBiomeAnomaly(
        id: 'anomaly_ion_storm',
        sectorId: 'sector_central',
        sectorName: 'Metropolitní distrikt',
        biomeType: 'Iontová bouře',
        title: 'Atmosférická iontová bouře',
        description:
            'Vysoké napětí v ovzduší urychluje metabolickou syntézu krystalů a okamžitě dobíjí štíty.',
        bonusEffectDescription:
            '+35% bonus Nanokrystalů a 100% zrychlení regenerace štítu.',
        iconEmoji: '⚡',
        themeColorHex: '#F59E0B',
        modifierValue: 1.35,
        expiresAt: ref.add(const Duration(hours: 38)),
      ),
      ConquestSectorBiomeAnomaly(
        id: 'anomaly_cryo_fog',
        sectorId: 'sector_north',
        sectorName: 'Park & Nábřeží',
        biomeType: 'Kryogenní mlha',
        title: 'Kryogenní mlha z nábřeží',
        description:
            'Hustá mrazivá mlha chladí bio-mech pohony běžců a dramaticky násobí výtěžnost kinetického paliva.',
        bonusEffectDescription:
            'Ztrojnásobuje (+200%) těžbu kinetického paliva pro obranné generátory.',
        iconEmoji: '❄️',
        themeColorHex: '#38BDF8',
        modifierValue: 2.0,
        expiresAt: ref.add(const Duration(hours: 26)),
      ),
      ConquestSectorBiomeAnomaly(
        id: 'anomaly_gravity_warp',
        sectorId: 'sector_east',
        sectorName: 'Průmyslová zóna',
        biomeType: 'Gravitační anomálie',
        title: 'Tachyonová gravitační anomálie',
        description:
            'Lokální narušení gravitačního pole. Běh v tomto sektoru s převýšením generuje masivní teritoriální nadvládu.',
        bonusEffectDescription:
            '+50% PTS teritoriálního skóre při vertikálním stoupání v kopcích.',
        iconEmoji: '🌀',
        themeColorHex: '#8B5CF6',
        modifierValue: 1.50,
        expiresAt: ref.add(const Duration(hours: 44)),
      ),
      ConquestSectorBiomeAnomaly(
        id: 'anomaly_solar_flare',
        sectorId: 'sector_south',
        sectorName: 'Jižní lesopark',
        biomeType: 'Solární erupce',
        title: 'Solární ionizace koruny stromů',
        description:
            'Vysokoenergetické záření přetěžuje taktické senzory. Zvyšuje efektivitu útočných modulů a gadgetů.',
        bonusEffectDescription:
            '+25% bonus ke všem získaným krystalům a zrychlené plnění denních patrol.',
        iconEmoji: '☀️',
        themeColorHex: '#EF4444',
        modifierValue: 1.25,
        expiresAt: ref.add(const Duration(hours: 32)),
      ),
    ];
  }

  /// Load or generate offline Bounty Hunter contracts
  static Future<List<ConquestBountyContract>> getBountyContracts([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_bountyContractsKey);
      final ref = now ?? DateTime.now();
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestBountyContract.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.every((b) => b.isExpiredAt(ref))) {
          final refreshed = _buildDefaultBounties(ref);
          await saveBountyContracts(refreshed);
          return refreshed;
        }
        return list;
      }
      final initial = _buildDefaultBounties(ref);
      await saveBountyContracts(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultBounties(now);
    }
  }

  /// Save Bounty Hunter contracts
  static Future<void> saveBountyContracts(
    List<ConquestBountyContract> bounties,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _bountyContractsKey,
        jsonEncode(bounties.map((b) => b.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Claim a completed bounty reward manually
  static Future<Map<String, dynamic>> claimBountyReward(
    String bountyId, [
    DateTime? now,
  ]) async {
    try {
      final bounties = await getBountyContracts(now);
      final index = bounties.indexWhere((b) => b.id == bountyId);
      if (index == -1) {
        return {'success': false, 'message': 'Cíl odměny nebyl nalezen.'};
      }
      final target = bounties[index];
      if (!target.isCompleted) {
        return {'success': false, 'message': 'Cíl odměny ještě nebyl splněn!'};
      }
      if (target.isClaimed) {
        return {'success': false, 'message': 'Odměna již byla vybrána.'};
      }
      final updated = target.copyWith(isClaimed: true);
      bounties[index] = updated;
      await saveBountyContracts(bounties);
      await addNanoCrystals(target.rewardCrystals);
      await chargeWarChest(target.rewardWarChestCharge);
      return {
        'success': true,
        'message':
            'Vybrána odměna +${target.rewardCrystals} 💎 za eliminaci ${target.targetName}!',
        'bounty': updated,
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při výběru odměny: $e'};
    }
  }

  /// Default starting rogue outlaws
  static List<ConquestBountyContract> _buildDefaultBounties([DateTime? now]) {
    final ref = now ?? DateTime.now();
    return [
      ConquestBountyContract(
        id: 'bounty_voronin',
        targetName: 'Generál Voronin',
        targetAlias: 'Pancéřový velitel rebelů',
        factionName: 'Kybernetičtí Vlci',
        targetSectorId: 'sector_central',
        sectorName: 'Metropolitní distrikt',
        description:
            'Voronin opevňuje centrální křižovatky těžkými barikádami.',
        requirementDescription: 'Uběhni alespoň 3.0 km v jednom tréninku.',
        iconEmoji: '🐺',
        bountyType: 'distance_km',
        targetValue: 3.0,
        rewardCrystals: 150,
        rewardWarChestCharge: 25,
        difficulty: 'Elitní',
        expiresAt: ref.add(const Duration(hours: 36)),
      ),
      ConquestBountyContract(
        id: 'bounty_valkyrie',
        targetName: 'Valerie "Valkýra" Stín',
        targetAlias: 'Vysokohorská sabotérka',
        factionName: 'Černí Panteři',
        targetSectorId: 'sector_east',
        sectorName: 'Vítkovská výšina',
        description: 'Sabotuje přenosové věže na vyvýšených kótách distriktu.',
        requirementDescription:
            'Zdolej převýšení alespoň +40 m v kopcovitém terénu.',
        iconEmoji: '🐆',
        bountyType: 'elevation_m',
        targetValue: 40.0,
        rewardCrystals: 120,
        rewardWarChestCharge: 20,
        difficulty: 'Standard',
        expiresAt: ref.add(const Duration(hours: 48)),
      ),
      ConquestBountyContract(
        id: 'bounty_phantom',
        targetName: 'Přízrak Noci (Sub-Zero)',
        targetAlias: 'Noční lovec senzorů',
        factionName: 'Vortex Syndikát',
        targetSectorId: 'sector_north',
        sectorName: 'Nábřežní koridor',
        description: 'Využívá tmy a chladu k narušování napájecích uzlů sítě.',
        requirementDescription:
            'Zaznamenej večerní či ranní trénink (po 19:00 nebo před 07:30) o délce min. 2.5 km.',
        iconEmoji: '👁️',
        bountyType: 'night_op',
        targetValue: 2.5,
        rewardCrystals: 180,
        rewardWarChestCharge: 30,
        difficulty: 'Legenda',
        expiresAt: ref.add(const Duration(hours: 30)),
      ),
    ];
  }

  /// Load or generate offline District Championship Belts
  static Future<List<ConquestDistrictBelt>> getDistrictBelts([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_districtBeltsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestDistrictBelt.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultDistrictBelts();
      await saveDistrictBelts(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultDistrictBelts();
    }
  }

  /// Save District Championship Belts
  static Future<void> saveDistrictBelts(
    List<ConquestDistrictBelt> belts,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _districtBeltsKey,
        jsonEncode(belts.map((b) => b.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Claim passive daily dividend from held Championship Belt (+20-30 💎)
  static Future<Map<String, dynamic>> claimBeltDividend(
    String beltId, [
    DateTime? now,
  ]) async {
    try {
      final belts = await getDistrictBelts(now);
      final index = belts.indexWhere((b) => b.id == beltId);
      if (index == -1) {
        return {'success': false, 'message': 'Pás nebyl nalezen.'};
      }
      final belt = belts[index];
      final ref = now ?? DateTime.now();
      if (!belt.isPlayerHolder) {
        return {
          'success': false,
          'message':
              'Tento mistrovský pás drží soupeř ${belt.rivalHolderName}. Musíš ho nejprve porazit v terénu!',
        };
      }
      if (!belt.canClaimDividend(ref)) {
        return {
          'success': false,
          'message':
              'Denní renta pro tento pás již byla vybrána. Další výběr za několik hodin.',
        };
      }
      final updated = belt.copyWith(lastClaimedDividendAt: ref);
      belts[index] = updated;
      await saveDistrictBelts(belts);
      await addNanoCrystals(belt.dailyDividendCrystals);
      return {
        'success': true,
        'message': 'Denní renta vybrána: +${belt.dailyDividendCrystals} 💎!',
        'belt': updated,
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při výběru renty: $e'};
    }
  }

  /// Default district championship belts
  static List<ConquestDistrictBelt> _buildDefaultDistrictBelts() {
    return [
      const ConquestDistrictBelt(
        id: 'belt_metropolitan_km',
        sectorId: 'sector_central',
        sectorName: 'Metropolitní distrikt',
        beltTitle: 'Pás Vytrvalce Metropole',
        category: 'endurance_km',
        iconEmoji: '👑',
        isPlayerHolder: false,
        holderName: 'Viktor Vor',
        playerRecord: 0.0,
        rivalRecord: 8.5,
        rivalHolderName: 'Viktor Vor (Kybernetičtí Vlci)',
        dailyDividendCrystals: 25,
        beltTier: 'gold',
        description:
            'Držitel titulu překonal nejdelší souvislý běh v distriktu. Denní pasivní renta +25 💎.',
      ),
      const ConquestDistrictBelt(
        id: 'belt_vitkov_elevation',
        sectorId: 'sector_east',
        sectorName: 'Vítkovská výšina',
        beltTitle: 'Pás Horského Titána',
        category: 'hill_climb_m',
        iconEmoji: '⛰️',
        isPlayerHolder: false,
        holderName: 'Tamara Stín',
        playerRecord: 0.0,
        rivalRecord: 65.0,
        rivalHolderName: 'Tamara Stín (Černí Panteři)',
        dailyDividendCrystals: 30,
        beltTier: 'apex',
        description:
            'Uděluje se za největší nastoupané metry v jediném běhu. Denní dividenda +30 💎.',
      ),
      const ConquestDistrictBelt(
        id: 'belt_river_pace',
        sectorId: 'sector_north',
        sectorName: 'Severní nábřeží',
        beltTitle: 'Pás Sprinterského Draka',
        category: 'speed_pace',
        iconEmoji: '⚡',
        isPlayerHolder: false,
        holderName: 'Alexej Drak',
        playerRecord: 0.0,
        rivalRecord: 4.75,
        rivalHolderName: 'Alexej Drak (Vortex Syndikát)',
        dailyDividendCrystals: 25,
        beltTier: 'gold',
        description:
            'Nejrychlejší průměrné tempo na distriktu (alespoň 3 km trasa). Denní dividenda +25 💎.',
      ),
      const ConquestDistrictBelt(
        id: 'belt_south_sentinel',
        sectorId: 'sector_south',
        sectorName: 'Jižní lesopark',
        beltTitle: 'Pás Nočního Strážce',
        category: 'night_owl',
        iconEmoji: '🌙',
        isPlayerHolder: false,
        holderName: 'Boris Kladivo',
        playerRecord: 0.0,
        rivalRecord: 5.0,
        rivalHolderName: 'Boris Kladivo (Železné Pěsti)',
        dailyDividendCrystals: 20,
        beltTier: 'silver',
        description:
            'Nejdelší noční hlídka zaznamenaná po západu slunce. Denní dividenda +20 💎.',
      ),
    ];
  }

  /// Load or generate offline Cyber-Companions
  static Future<List<ConquestCompanion>> getCompanions([DateTime? now]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_companionsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestCompanion.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultCompanions();
      await saveCompanions(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultCompanions();
    }
  }

  /// Save Cyber-Companions
  static Future<void> saveCompanions(List<ConquestCompanion> companions) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _companionsKey,
        jsonEncode(companions.map((c) => c.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Set the active deployed companion
  static Future<bool> setActiveCompanion(String companionId) async {
    try {
      final companions = await getCompanions();
      final index = companions.indexWhere((c) => c.id == companionId);
      if (index == -1) return false;
      final updated = companions
          .map((c) => c.copyWith(isActive: c.id == companionId))
          .toList();
      await saveCompanions(updated);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Recharge companion battery using Nanocrystals
  static Future<Map<String, dynamic>> rechargeCompanionBattery(
    String companionId, [
    int costCrystals = 50,
  ]) async {
    try {
      final balance = await getNanoCrystals();
      if (balance < costCrystals) {
        return {
          'success': false,
          'message':
              'Nedostatek nanokrystalů pro dobití baterie ($costCrystals 💎).',
        };
      }
      final companions = await getCompanions();
      final index = companions.indexWhere((c) => c.id == companionId);
      if (index == -1) {
        return {'success': false, 'message': 'Společník nebyl nalezen.'};
      }
      final comp = companions[index];
      if (comp.batteryPercent >= 100) {
        return {
          'success': false,
          'message': 'Baterie společníka je již plně nabitá na 100%!',
        };
      }
      await spendNanoCrystals(costCrystals);
      final updated = comp.copyWith(batteryPercent: 100);
      companions[index] = updated;
      await saveCompanions(companions);
      return {
        'success': true,
        'message': '${comp.name} byl plně dobit na 100% kapacity baterie ⚡!',
        'companion': updated,
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při dobíjení: $e'};
    }
  }

  /// Default starting companion drones
  static List<ConquestCompanion> _buildDefaultCompanions() {
    return const [
      ConquestCompanion(
        id: 'comp_aegis',
        name: 'A.E.G.I.S. Guardian',
        callsign: 'Štítový Sentinel',
        archetype: 'guardian',
        iconEmoji: '🛡️',
        level: 1,
        currentXp: 0,
        xpToNextLevel: 250,
        batteryPercent: 100,
        isActive: true,
        accentColorHex: '#38BDF8',
        description:
            'Autonomní obranný robot se silovým generátorem, chránící území před rozpadem.',
        traitDescription:
            'Zvyšuje výdrž sektorových štítů o +4 hodiny a brání nepřátelskému rozpadu.',
        unlockedPerks: ['Kinetická bariéra', 'Obranný štít I'],
      ),
      ConquestCompanion(
        id: 'comp_vortex',
        name: 'V.O.R.T.E.X. Scavenger',
        callsign: 'Nanitový Hledač',
        archetype: 'scavenger',
        iconEmoji: '🦅',
        level: 1,
        currentXp: 0,
        xpToNextLevel: 250,
        batteryPercent: 100,
        isActive: false,
        accentColorHex: '#10B981',
        description:
            'Vysokorychlostní průzkumný dron specializovaný na vyhledávání nanitových schránek.',
        traitDescription:
            'Generuje bonusové Nanokrystaly ze všech aktivit a nachází skryté schránky.',
        unlockedPerks: ['Skenování nanitů', 'Loot radar I'],
      ),
      ConquestCompanion(
        id: 'comp_phoenix',
        name: 'P.H.O.E.N.I.X. Vanguard',
        callsign: 'Kinetický Pacer',
        archetype: 'pacer',
        iconEmoji: '⚡',
        level: 1,
        currentXp: 0,
        xpToNextLevel: 250,
        batteryPercent: 100,
        isActive: false,
        accentColorHex: '#F59E0B',
        description: 'Taktický útočný letoun synchronizující se s tempem běhu.',
        traitDescription:
            'Při rychlém tempu (pod 5:15 /km) urychluje nabíjení Válečné truhly o +25%.',
        unlockedPerks: ['Kinetický turbo-tah', 'Overdrive rezonátor I'],
      ),
    ];
  }

  /// Load or generate offline Hostile Faction Sabotage Targets
  static Future<List<ConquestSabotageTarget>> getSabotageTargets([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sabotageTargetsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestSabotageTarget.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultSabotageTargets();
      await saveSabotageTargets(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultSabotageTargets();
    }
  }

  /// Save Hostile Faction Sabotage Targets
  static Future<void> saveSabotageTargets(
    List<ConquestSabotageTarget> targets,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _sabotageTargetsKey,
        jsonEncode(targets.map((t) => t.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Default starting sabotage targets
  static List<ConquestSabotageTarget> _buildDefaultSabotageTargets() {
    return const [
      ConquestSabotageTarget(
        id: 'sabotage_vortex_jammer',
        sectorId: 'sector_north',
        sectorName: 'Severní nábřeží',
        factionName: 'Vortex Syndikát',
        structureType: 'jammer',
        structureName: 'Vortexová Rušička Signálu',
        description:
            'Ruší taktický radar a blokuje přesné zobrazení anomálií v severním koridoru.',
        iconEmoji: '📡',
        objectiveType: 'distance_km',
        targetRequirement: 4.0,
        currentProgress: 0.0,
        rewardCrystals: 160,
        rewardWarChestCharge: 25,
      ),
      ConquestSabotageTarget(
        id: 'sabotage_wolves_turret',
        sectorId: 'sector_central',
        sectorName: 'Metropolitní distrikt',
        factionName: 'Kybernetičtí Vlci',
        structureType: 'turret',
        structureName: 'Automatická Plazmová Věž',
        description:
            'Ostřeluje vyvýšené body a ztěžuje udržení kontroly nad centrálním náměstím.',
        iconEmoji: '🗼',
        objectiveType: 'elevation_m',
        targetRequirement: 45.0,
        currentProgress: 0.0,
        rewardCrystals: 180,
        rewardWarChestCharge: 30,
      ),
      ConquestSabotageTarget(
        id: 'sabotage_panther_depot',
        sectorId: 'sector_east',
        sectorName: 'Vítkovská výšina',
        factionName: 'Černí Panteři',
        structureType: 'depot',
        structureName: 'Předsunutý Muniční Sklad',
        description:
            'Zásobuje nepřátelské záškodníky těžkou technikou a výbušninami.',
        iconEmoji: '🏭',
        objectiveType: 'distance_km',
        targetRequirement: 3.5,
        currentProgress: 0.0,
        rewardCrystals: 150,
        rewardWarChestCharge: 20,
      ),
    ];
  }

  /// Load or generate offline Decryption Disks
  static Future<List<ConquestDecryptionDisk>> getDecryptionDisks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_decryptionDisksKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map(
              (item) =>
                  ConquestDecryptionDisk.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (list.isNotEmpty) return list;
      }
      final initial = _buildDefaultDecryptionDisks();
      await saveDecryptionDisks(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultDecryptionDisks();
    }
  }

  /// Save Decryption Disks
  static Future<void> saveDecryptionDisks(
    List<ConquestDecryptionDisk> disks,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _decryptionDisksKey,
        jsonEncode(disks.map((d) => d.toJson()).toList()),
      );
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Slot chosen disk into the active decryption slot
  static Future<bool> slotDecryptionDisk(String diskId) async {
    try {
      final disks = await getDecryptionDisks();
      final updated = disks.map((d) {
        if (d.id == diskId) {
          return d.copyWith(isSlotActive: true);
        } else {
          return d.copyWith(isSlotActive: false);
        }
      }).toList();
      await saveDecryptionDisks(updated);
      return true;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return false;
    }
  }

  /// Load Decryption Terminal State
  static Future<ConquestDecryptionTerminalState> getDecryptionTerminal([
    DateTime? referenceDate,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_decryptionTerminalKey);
      if (raw != null && raw.isNotEmpty) {
        final state = ConquestDecryptionTerminalState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        return state;
      }
      const initial = ConquestDecryptionTerminalState();
      await saveDecryptionTerminal(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return const ConquestDecryptionTerminalState();
    }
  }

  /// Save Decryption Terminal State
  static Future<void> saveDecryptionTerminal(
    ConquestDecryptionTerminalState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_decryptionTerminalKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Overclock Decryption Terminal (+50% computing FLOPS for 24 hours)
  static Future<Map<String, dynamic>> overclockDecryptionTerminal({
    int costCrystals = 60,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    try {
      final crystals = await getNanoCrystals();
      if (crystals < costCrystals) {
        return {
          'success': false,
          'message': 'Nedostatek nanokrystalů ($crystals / $costCrystals 💎)',
        };
      }
      final currentTerminal = await getDecryptionTerminal(now);
      final updatedTerminal = currentTerminal.copyWith(
        isOverclocked: true,
        overclockExpiresAt: now.add(const Duration(hours: 24)),
      );
      await spendNanoCrystals(costCrystals);
      await saveDecryptionTerminal(updatedTerminal);
      return {
        'success': true,
        'message':
            'Kvantový terminál byl přetaktován na 24 hodin (+50% FLOPS)!',
        'terminal': updatedTerminal,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Chyba při přetaktování terminálu: $e',
      };
    }
  }

  /// Default starting decryption disks with strategic blueprints
  static List<ConquestDecryptionDisk> _buildDefaultDecryptionDisks() {
    return const [
      ConquestDecryptionDisk(
        id: 'disk_quantum_magnet',
        name: 'Disk Alfa: Kvantový Magnet',
        rarity: 'rare',
        iconEmoji: '💾',
        description:
            'Šifrovaná matrice pro kalibraci magnetických sběračů nanokrystalů.',
        passiveBuffDescription:
            '+10% stálý bonus k zisku nanokrystalů z tréninků',
        computingRequirementType: 'distance_km',
        targetFlops: 4.0,
        currentFlops: 0.0,
        isSlotActive: true,
        rewardCrystals: 250,
        rewardWarChestCharge: 25,
      ),
      ConquestDecryptionDisk(
        id: 'disk_drone_subprocessor',
        name: 'Disk Beta: Kryo-Procesor Dronu',
        rarity: 'epic',
        iconEmoji: '💿',
        description:
            'Optimalizační algoritmy snižující spotřebu energie doprovodných dronů.',
        passiveBuffDescription:
            '-25% spotřeba baterie aktivního kyber-doprovodu',
        computingRequirementType: 'distance_km',
        targetFlops: 6.0,
        currentFlops: 0.0,
        isSlotActive: false,
        rewardCrystals: 350,
        rewardWarChestCharge: 35,
      ),
      ConquestDecryptionDisk(
        id: 'disk_tachyon_shield',
        name: 'Disk Gama: Tachyonové Opevnění',
        rarity: 'epic',
        iconEmoji: '🧬',
        description:
            'Generátor fázového posunu pro prodloužení výdrže štítů teritorií.',
        passiveBuffDescription:
            '+4 hodiny k trvání obranných štítů všech sektorů',
        computingRequirementType: 'elevation_m',
        targetFlops: 60.0,
        currentFlops: 0.0,
        isSlotActive: false,
        rewardCrystals: 380,
        rewardWarChestCharge: 35,
      ),
      ConquestDecryptionDisk(
        id: 'disk_precursor_plasma',
        name: 'Disk Delta: Prekurzorový Kanón',
        rarity: 'legendary',
        iconEmoji: '🖲️',
        description:
            'Starobylé vojenské schéma masivně zvyšující destrukční poškození citadel.',
        passiveBuffDescription:
            '+30% kinetické poškození nepřátelských bossů a citadel',
        computingRequirementType: 'distance_km',
        targetFlops: 10.0,
        currentFlops: 0.0,
        isSlotActive: false,
        rewardCrystals: 500,
        rewardWarChestCharge: 50,
      ),
    ];
  }

  /// Load black market state from persistent storage or initialize defaults
  static Future<ConquestBlackMarketState> getBlackMarketState([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_blackMarketStateKey);
      if (raw == null || raw.isEmpty) {
        final defaults = _buildDefaultBlackMarketState(now);
        await saveBlackMarketState(defaults);
        return defaults;
      }
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final state = ConquestBlackMarketState.fromJson(decoded);

      // Check auto-refresh if 24h passed
      final nowDate = now ?? DateTime.now();
      if (state.nextRefreshAt != null &&
          nowDate.isAfter(state.nextRefreshAt!)) {
        final refreshed = state.copyWith(
          nextRefreshAt: nowDate.add(const Duration(hours: 24)),
          items: _buildDefaultBlackMarketItems(state.outpostLevel),
          contracts: _buildDefaultSmugglerContracts(),
        );
        await saveBlackMarketState(refreshed);
        return refreshed;
      }
      return state;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultBlackMarketState(now);
    }
  }

  /// Save black market state to persistent storage
  static Future<void> saveBlackMarketState(
    ConquestBlackMarketState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_blackMarketStateKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Purchase an item from the Syndicate Black Market
  static Future<Map<String, dynamic>> purchaseBlackMarketItem(
    String itemId,
  ) async {
    try {
      final state = await getBlackMarketState();
      final index = state.items.indexWhere((i) => i.id == itemId);
      if (index == -1) {
        return {'success': false, 'message': 'Položka nenalezena'};
      }
      final item = state.items[index];
      if (item.isPurchased) {
        return {'success': false, 'message': 'Položka již byla zakoupena'};
      }

      // Check tokens
      if (state.blackTokens < item.tokenCost) {
        // Fallback: check nanocrystals
        final crystals = await getNanoCrystals();
        if (crystals < item.crystalCost) {
          return {
            'success': false,
            'message':
                'Nedostatek černých čipů (${state.blackTokens}/${item.tokenCost}) ani nanokrystalů ($crystals/${item.crystalCost} 💎)',
          };
        }
        await spendNanoCrystals(item.crystalCost);
      } else {
        await saveBlackMarketState(
          state.copyWith(blackTokens: state.blackTokens - item.tokenCost),
        );
      }

      // Execute tactical item effect
      String effectMessage = '';
      if (item.effectType == 'crypto_inject') {
        final disks = (await getDecryptionDisks()).toList();
        final activeIdx = disks.indexWhere(
          (d) => d.isSlotActive && !d.isFullyDecrypted,
        );
        if (activeIdx != -1) {
          final disk = disks[activeIdx];
          final newFlops = disk.currentFlops + item.effectValue;
          final isDone = newFlops >= disk.targetFlops;
          disks[activeIdx] = disk.copyWith(
            currentFlops: isDone ? disk.targetFlops : newFlops,
            isDecrypted: isDone,
            isSlotActive: !isDone,
            decryptedAt: isDone ? DateTime.now() : null,
          );
          await saveDecryptionDisks(disks);
          if (isDone) {
            await addNanoCrystals(disk.rewardCrystals);
            await chargeWarChest(disk.rewardWarChestCharge);
            effectMessage = 'Kvantový disk ${disk.name} byl bleskově prolomen!';
          } else {
            effectMessage =
                '+${item.effectValue} FLOPS vstříknuto do ${disk.name}!';
          }
        } else {
          effectMessage =
              'Žádný disk nebyl ve slotu, FLOPS uloženy do mezipaměti.';
        }
      } else if (item.effectType == 'battery_recharge') {
        final companions = (await getCompanions()).toList();
        if (companions.isNotEmpty) {
          final compIndex = companions.indexWhere((c) => c.isActive);
          final targetIdx = compIndex != -1 ? compIndex : 0;
          final comp = companions[targetIdx];
          companions[targetIdx] = comp.copyWith(
            batteryPercent: 100,
            currentXp: comp.currentXp + 150,
          );
          await saveCompanions(companions);
          effectMessage =
              'Kyber-doprovod ${comp.name} má plnou baterii a +150 XP!';
        } else {
          effectMessage = 'Baterie doplněna na maximum.';
        }
      } else if (item.effectType == 'diamond_shield') {
        await fortifySector(
          'sector_black_market_fortified',
          duration: const Duration(hours: 48),
        );
        effectMessage = 'Obranný diamantový štít aktivován na 48 hodin!';
      } else if (item.effectType == 'citadel_breach') {
        await chargeWarChest(25);
        effectMessage = 'Kinetická nálož zasadila 300 DMG nepřátelské baště!';
      } else if (item.effectType == 'governor_immunity') {
        final now = DateTime.now();
        final gov = await getDistrictGovernor(null, now);
        await saveDistrictGovernor(
          gov.copyWith(hoursUntilCoup: 48.0, lastSuppressedDate: now),
        );
        effectMessage = 'Puč odvrácen! Hrozba zažehnána na 48 hodin.';
      } else if (item.effectType == 'speed_injector') {
        await addNanoCrystals(100);
        effectMessage = '+100 💎 krystalů a 25% posílení dominance!';
      }

      // Mark purchased
      final updatedState = await getBlackMarketState();
      final updatedItems = updatedState.items.map((i) {
        if (i.id == itemId) return i.copyWith(isPurchased: true);
        return i;
      }).toList();

      await saveBlackMarketState(
        updatedState.copyWith(
          items: updatedItems,
          totalPurchases: updatedState.totalPurchases + 1,
        ),
      );

      return {
        'success': true,
        'itemTitle': item.title,
        'message': effectMessage.isNotEmpty
            ? effectMessage
            : 'Zakoupeno: ${item.title}',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při nákupu: $e'};
    }
  }

  /// Reroll Black Market stock for nanocrystals
  static Future<Map<String, dynamic>> rerollBlackMarketStock({
    int costCrystals = 30,
  }) async {
    try {
      final crystals = await getNanoCrystals();
      if (crystals < costCrystals) {
        return {
          'success': false,
          'message': 'Nedostatek nanokrystalů (vyžadováno $costCrystals 💎)',
        };
      }
      await spendNanoCrystals(costCrystals);

      final state = await getBlackMarketState();
      final updated = state.copyWith(
        items: _buildDefaultBlackMarketItems(state.outpostLevel),
        nextRefreshAt: DateTime.now().add(const Duration(hours: 24)),
      );
      await saveBlackMarketState(updated);
      return {
        'success': true,
        'message': 'Sortiment černého trhu byl obnoven!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při obnově: $e'};
    }
  }

  /// Exchange nanocrystals for Black Market Tokens (rate: 100 💎 -> 2 Černé Čipy)
  static Future<Map<String, dynamic>> exchangeCrystalsForBlackTokens({
    int crystals = 100,
  }) async {
    try {
      final balance = await getNanoCrystals();
      if (balance < crystals) {
        return {
          'success': false,
          'message': 'Nedostatek nanokrystalů pro směnu',
        };
      }
      await spendNanoCrystals(crystals);
      final tokensGained = (crystals / 50).floor().clamp(1, 20);

      final state = await getBlackMarketState();
      final updated = state.copyWith(
        blackTokens: state.blackTokens + tokensGained,
      );
      await saveBlackMarketState(updated);
      return {
        'success': true,
        'tokensGained': tokensGained,
        'message': 'Směněno $crystals 💎 za $tokensGained černé čipy!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při směně: $e'};
    }
  }

  /// Upgrade Smuggler Outpost level
  static Future<Map<String, dynamic>> upgradeBlackMarketOutpost() async {
    try {
      final state = await getBlackMarketState();
      if (state.isMaxLevel) {
        return {'success': false, 'message': 'Základna je na maximální úrovni'};
      }
      final cost = state.upgradeCostCrystals;
      final balance = await getNanoCrystals();
      if (balance < cost) {
        return {
          'success': false,
          'message': 'Nedostatek nanokrystalů (vyžadováno $cost 💎)',
        };
      }
      await spendNanoCrystals(cost);

      final newLevel = state.outpostLevel + 1;
      final updated = state.copyWith(
        outpostLevel: newLevel,
        blackTokens: state.blackTokens + 3, // Bonus reward
        items: _buildDefaultBlackMarketItems(newLevel),
      );
      await saveBlackMarketState(updated);
      return {
        'success': true,
        'newLevel': newLevel,
        'levelName': updated.outpostLevelName,
        'message':
            'Pašerácké doupě povýšeno na: ${updated.outpostLevelName} (+3 čipy)!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při povýšení: $e'};
    }
  }

  /// Default black market state
  static ConquestBlackMarketState _buildDefaultBlackMarketState([
    DateTime? now,
  ]) {
    final nowDate = now ?? DateTime.now();
    return ConquestBlackMarketState(
      outpostLevel: 1,
      blackTokens: 5,
      totalPurchases: 0,
      totalContractsCompleted: 0,
      nextRefreshAt: nowDate.add(const Duration(hours: 24)),
      items: _buildDefaultBlackMarketItems(1),
      contracts: _buildDefaultSmugglerContracts(),
    );
  }

  static List<ConquestBlackMarketItem> _buildDefaultBlackMarketItems(
    int outpostLevel,
  ) {
    return [
      const ConquestBlackMarketItem(
        id: 'bm_speed_injector',
        title: 'Tachyonový Adrenalin',
        description: '+25 % zisk dominance a krystalů z příštího tréninku',
        iconEmoji: '💉',
        rarity: 'rare',
        tokenCost: 2,
        crystalCost: 120,
        effectType: 'speed_injector',
        effectValue: 1.25,
      ),
      const ConquestBlackMarketItem(
        id: 'bm_crypto_decoder',
        title: 'Kryptografický Dekodér',
        description:
            'Okamžitě vloží +3.0 FLOPS do aktivního disku v kvantovém terminálu',
        iconEmoji: '🔓',
        rarity: 'epic',
        tokenCost: 3,
        crystalCost: 180,
        effectType: 'crypto_inject',
        effectValue: 3.0,
      ),
      const ConquestBlackMarketItem(
        id: 'bm_battery_resonator',
        title: 'Kvantový Bateriový Rezonátor',
        description: 'Plně dobije baterii kyber-doprovodu a přidá +150 XP',
        iconEmoji: '🔋',
        rarity: 'rare',
        tokenCost: 2,
        crystalCost: 100,
        effectType: 'battery_recharge',
        effectValue: 100.0,
      ),
      const ConquestBlackMarketItem(
        id: 'bm_citadel_charge',
        title: 'Seismická Tříštivá Nálož',
        description:
            'Zasadí 300 DMG nepřátelské baště a nabije válečnou truhlu',
        iconEmoji: '💣',
        rarity: 'epic',
        tokenCost: 4,
        crystalCost: 220,
        effectType: 'citadel_breach',
        effectValue: 300.0,
      ),
      if (outpostLevel >= 2)
        const ConquestBlackMarketItem(
          id: 'bm_diamond_shield',
          title: 'Diamantový Fázový Štít',
          description: 'Aktivuje neprostupný štít na sektory na 48 hodin',
          iconEmoji: '🛡️',
          rarity: 'legendary',
          tokenCost: 5,
          crystalCost: 280,
          effectType: 'diamond_shield',
          effectValue: 48.0,
        ),
      if (outpostLevel >= 3)
        const ConquestBlackMarketItem(
          id: 'bm_governor_immunity',
          title: 'Diplomatická Propustka',
          description:
              'Zažehná hrozbu puče a nastaví časovač na bezpečných 48 hodin',
          iconEmoji: '🕶️',
          rarity: 'contraband',
          tokenCost: 6,
          crystalCost: 320,
          effectType: 'governor_immunity',
          effectValue: 48.0,
        ),
    ];
  }

  static List<ConquestSmugglerContract> _buildDefaultSmugglerContracts() {
    return const [
      ConquestSmugglerContract(
        id: 'sc_night_smuggler',
        title: 'Noční Blesk',
        description:
            'Uběhni 3.0 km v tempu pod 5:15 min/km bez zachycení radary',
        iconEmoji: '⚡',
        targetType: 'pace_fast',
        targetRequirement: 3.0,
        rewardTokens: 3,
        rewardCrystals: 200,
        rewardWarChestCharge: 25,
      ),
      ConquestSmugglerContract(
        id: 'sc_ridge_runner',
        title: 'Horský Pašerák',
        description:
            'Nastoupej alespoň 80 výškových metrů s pašovaným nákladem',
        iconEmoji: '🏔️',
        targetType: 'elevation_m',
        targetRequirement: 80.0,
        rewardTokens: 2,
        rewardCrystals: 150,
        rewardWarChestCharge: 20,
      ),
      ConquestSmugglerContract(
        id: 'sc_endurance_haul',
        title: 'Dálková Přeprava',
        description:
            'Absolvuj vytrvalostní běh o délce alespoň 6.0 km přes region',
        iconEmoji: '🚛',
        targetType: 'distance_km',
        targetRequirement: 6.0,
        rewardTokens: 4,
        rewardCrystals: 250,
        rewardWarChestCharge: 30,
      ),
    ];
  }

  /// Load or generate offline Faction Sky Dreadnought & War Council State
  static Future<ConquestWarCouncilState> getWarCouncilState([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_warCouncilStateKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final state = ConquestWarCouncilState.fromJson(decoded);
        return state;
      }
      final initial = _buildDefaultWarCouncilState(now);
      await saveWarCouncilState(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultWarCouncilState(now);
    }
  }

  /// Save Faction Sky Dreadnought & War Council State
  static Future<void> saveWarCouncilState(ConquestWarCouncilState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_warCouncilStateKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Station dreadnought flagship over a specific map sector for air cover
  static Future<Map<String, dynamic>> stationDreadnoughtInSector(
    String sectorId,
  ) async {
    try {
      final state = await getWarCouncilState();
      final ship = state.dreadnought;
      if (ship.fuelPercent <= 0) {
        return {
          'success': false,
          'message':
              'Vzducholoď nemá dostatek aero-paliva pro přelet! Doplň palivo během.',
        };
      }
      final updatedShip = ship.copyWith(
        stationedSectorId: sectorId,
        fuelPercent: (ship.fuelPercent - 10).clamp(0, 100),
      );
      final updatedState = state.copyWith(dreadnought: updatedShip);
      await saveWarCouncilState(updatedState);
      return {
        'success': true,
        'sectorId': sectorId,
        'sectorName': updatedShip.stationedSectorName,
        'message':
            'Válečná vzducholoď byla převelena: Letecké krytí aktivováno nad ${updatedShip.stationedSectorName}!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při převelení: $e'};
    }
  }

  /// Fire kinetic aerial bombardment against enemy installations / citadels
  static Future<Map<String, dynamic>> fireDreadnoughtBombardment({
    String? targetCitadelId,
  }) async {
    try {
      final state = await getWarCouncilState();
      final ship = state.dreadnought;
      if (!ship.isBombardmentReady) {
        return {
          'success': false,
          'message':
              'Bombardovací baterie se stále nabíjejí! Získej převýšení během pro nabití.',
        };
      }
      if (ship.fuelPercent < 15) {
        return {
          'success': false,
          'message':
              'Nedostatek aero-paliva pro bojový manévr (vyžadováno alespoň 15%).',
        };
      }

      final dmg = ship.bombardmentDamage;
      final now = DateTime.now();
      final updatedShip = ship.copyWith(
        isBombardmentReady: false,
        lastBombardmentAt: now,
        fuelPercent: (ship.fuelPercent - 15).clamp(0, 100),
      );

      // Damage citadel or active sieges
      await chargeWarChest(35);
      final updatedState = state.copyWith(
        dreadnought: updatedShip,
        totalBombardmentsFired: state.totalBombardmentsFired + 1,
      );
      await saveWarCouncilState(updatedState);

      return {
        'success': true,
        'damageDealt': dmg,
        'message':
            'Kinetické bombardování úspěšné! Vzducholoď zasáhla cíl drtivým úderem ($dmg DMG)!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při bombardování: $e'};
    }
  }

  /// Upgrade dreadnought module
  static Future<Map<String, dynamic>> upgradeDreadnoughtModule(
    String moduleId,
  ) async {
    try {
      final state = await getWarCouncilState();
      final modules = state.dreadnought.modules.toList();
      final idx = modules.indexWhere((m) => m.id == moduleId);
      if (idx == -1) {
        return {'success': false, 'message': 'Modul nebyl nalezen.'};
      }
      final mod = modules[idx];
      if (mod.isMaxLevel) {
        return {
          'success': false,
          'message': 'Modul je již na maximální úrovni.',
        };
      }

      final cost = mod.upgradeCostCrystals;
      final crystals = await getNanoCrystals();
      if (crystals < cost) {
        return {
          'success': false,
          'message': 'Nedostatek nanokrystalů ($crystals/$cost 💎).',
        };
      }

      await spendNanoCrystals(cost);
      final newLevel = mod.level + 1;
      modules[idx] = mod.copyWith(
        level: newLevel,
        upgradeCostCrystals: cost + 120,
      );

      final updatedDreadnought = state.dreadnought.copyWith(
        modules: modules,
        level:
            (state.dreadnought.level + (newLevel == 3 || newLevel == 5 ? 1 : 0))
                .clamp(1, 4),
      );
      final updatedState = state.copyWith(dreadnought: updatedDreadnought);
      await saveWarCouncilState(updatedState);

      return {
        'success': true,
        'newLevel': newLevel,
        'moduleName': mod.name,
        'message': 'Modul ${mod.name} povýšen na úroveň $newLevel!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při vylepšování: $e'};
    }
  }

  /// Claim War Directive reward
  static Future<Map<String, dynamic>> claimWarDirectiveReward(
    String directiveId,
  ) async {
    try {
      final state = await getWarCouncilState();
      final directives = state.directives.toList();
      final idx = directives.indexWhere((d) => d.id == directiveId);
      if (idx == -1) {
        return {'success': false, 'message': 'Směrnice nebyla nalezena.'};
      }
      final dir = directives[idx];
      if (!dir.isCompleted) {
        return {'success': false, 'message': 'Směrnice ještě nebyla splněna.'};
      }

      await addNanoCrystals(dir.rewardCrystals);
      await chargeWarChest(25);
      final newMedals = state.commandMedals + dir.rewardMedals;

      // Check military promotion
      int currentRank = state.militaryRankLevel;
      if (!state.isMaxMilitaryRank && newMedals >= state.medalsToNextRank) {
        currentRank++;
      }

      directives.removeAt(idx);
      // Spawn new progressive directive
      directives.add(
        ConquestWarDirective(
          id: 'dir_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Bojová Ofenziva Fáze ${dir.phaseTier + 1}',
          description: 'Udrž nadvládu v kraji dalším vytrvalostním tréninkem',
          iconEmoji: '🎖️',
          targetType: dir.targetType,
          targetRequirement: dir.targetRequirement + 3.0,
          rewardCrystals: dir.rewardCrystals + 50,
          rewardMedals: dir.rewardMedals + 1,
          phaseTier: (dir.phaseTier + 1).clamp(1, 3),
        ),
      );

      final updatedState = state.copyWith(
        directives: directives,
        commandMedals: newMedals,
        militaryRankLevel: currentRank,
        totalDirectivesCompleted: state.totalDirectivesCompleted + 1,
      );
      await saveWarCouncilState(updatedState);

      return {
        'success': true,
        'crystalsGained': dir.rewardCrystals,
        'medalsGained': dir.rewardMedals,
        'newRankTitle': updatedState.militaryRankTitle,
        'message':
            'Odměna vybrána: +${dir.rewardCrystals} 💎 a +${dir.rewardMedals} velitelské medaile!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při výběru odměny: $e'};
    }
  }

  /// Default War Council State
  static ConquestWarCouncilState _buildDefaultWarCouncilState([DateTime? now]) {
    return ConquestWarCouncilState(
      dreadnought: ConquestSkyDreadnought(
        name: 'SMS Borealis',
        callsign: 'Vlajková Loď Syndikátu',
        archetype: 'cruiser',
        level: 1,
        hullPercent: 100,
        fuelPercent: 80,
        totalFlightKm: 0.0,
        stationedSectorId: 'alfa',
        isBombardmentReady: true,
        modules: _buildDefaultDreadnoughtModules(),
      ),
      directives: _buildDefaultWarDirectives(),
      commandMedals: 1,
      militaryRankLevel: 1,
      totalDirectivesCompleted: 0,
      totalBombardmentsFired: 0,
    );
  }

  static List<ConquestDreadnoughtModule> _buildDefaultDreadnoughtModules() {
    return const [
      ConquestDreadnoughtModule(
        id: 'mod_turbines',
        name: 'Kinetické Trysky Turbodmychadla',
        type: 'turbines',
        level: 1,
        upgradeCostCrystals: 160,
        bonusDescription: '+15 % vyšší dolet a úspora aero-paliva',
        iconEmoji: '🌪️',
      ),
      ConquestDreadnoughtModule(
        id: 'mod_cannons',
        name: 'Tříštivé Bombardovací Baterie',
        type: 'cannons',
        level: 1,
        upgradeCostCrystals: 200,
        bonusDescription:
            'Základní palebná síla 300 DMG na nepřátelské citadely',
        iconEmoji: '💣',
      ),
      ConquestDreadnoughtModule(
        id: 'mod_shield',
        name: 'Fázový Deflektor Trupového Pole',
        type: 'shield',
        level: 1,
        upgradeCostCrystals: 180,
        bonusDescription:
            'Chrání vzducholoď před poškozením a posiluje obranu sektoru',
        iconEmoji: '🛡️',
      ),
      ConquestDreadnoughtModule(
        id: 'mod_hangar',
        name: 'Průzkumný Hangar Dronů',
        type: 'hangar',
        level: 1,
        upgradeCostCrystals: 150,
        bonusDescription: 'Pravidelný letecký průzkum odhalující tajné truhly',
        iconEmoji: '🛸',
      ),
    ];
  }

  static List<ConquestWarDirective> _buildDefaultWarDirectives() {
    return const [
      ConquestWarDirective(
        id: 'wd_recon_flight',
        title: 'Operace Bleskový Let',
        description:
            'Uběhni 4.0 km v tempu pod 5:15 min/km a zajisti letecký koridor',
        iconEmoji: '⚡',
        targetType: 'fast_pace',
        targetRequirement: 4.0,
        rewardCrystals: 180,
        rewardMedals: 1,
        phaseTier: 1,
      ),
      ConquestWarDirective(
        id: 'wd_highland_blockade',
        title: 'Vysokohorská Blokáda',
        description:
            'Nastoupej alespoň 100 výškových metrů v horských sektorech kraje',
        iconEmoji: '🏔️',
        targetType: 'elevation_m',
        targetRequirement: 100.0,
        rewardCrystals: 220,
        rewardMedals: 2,
        phaseTier: 1,
      ),
      ConquestWarDirective(
        id: 'wd_endurance_sweep',
        title: 'Vytrvalostní Čistka',
        description:
            'Uraz celkem alespoň 8.0 km přes hranice okresních sektorů',
        iconEmoji: '🗺️',
        targetType: 'distance_km',
        targetRequirement: 8.0,
        rewardCrystals: 250,
        rewardMedals: 2,
        phaseTier: 2,
      ),
    ];
  }

  /// Load Apex Expansion State (Tech Tree, Coliseum & Titan Mech)
  static Future<ConquestApexExpansionState> getApexExpansionState([
    DateTime? now,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_apexExpansionStateKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final state = ConquestApexExpansionState.fromJson(decoded);
        return state;
      }
      final initial = _buildDefaultApexExpansionState(now);
      await saveApexExpansionState(initial);
      return initial;
    } catch (e, st) {
      _recordSeasonError(e, st);
      return _buildDefaultApexExpansionState(now);
    }
  }

  /// Save Apex Expansion State
  static Future<void> saveApexExpansionState(
    ConquestApexExpansionState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_apexExpansionStateKey, jsonEncode(state.toJson()));
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
  }

  /// Start researching a technology node
  static Future<Map<String, dynamic>> startResearchTech(String nodeId) async {
    try {
      final state = await getApexExpansionState();
      final academy = state.academy;
      final nodes = academy.nodes.toList();
      final idx = nodes.indexWhere((n) => n.id == nodeId);
      if (idx == -1) {
        return {'success': false, 'message': 'Technologie nebyla nalezena.'};
      }
      final node = nodes[idx];
      if (node.isUnlocked) {
        return {
          'success': false,
          'message': 'Tato technologie je již plně vyzkoumána!',
        };
      }
      for (int i = 0; i < nodes.length; i++) {
        nodes[i] = nodes[i].copyWith(isResearching: nodes[i].id == nodeId);
      }
      final updatedAcademy = academy.copyWith(
        nodes: nodes,
        activeResearchNodeId: nodeId,
      );
      final updatedState = state.copyWith(academy: updatedAcademy);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'nodeTitle': node.title,
        'message':
            'Výzkum zahájen: ${node.title}! Každý tréninkový kilometr vygeneruje výzkumné body.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při zahájení výzkumu: $e'};
    }
  }

  /// Unlock tech node instantly using available Research Points
  static Future<Map<String, dynamic>> unlockTechNode(String nodeId) async {
    try {
      final state = await getApexExpansionState();
      final academy = state.academy;
      final nodes = academy.nodes.toList();
      final idx = nodes.indexWhere((n) => n.id == nodeId);
      if (idx == -1) {
        return {'success': false, 'message': 'Technologie nebyla nalezena.'};
      }
      final node = nodes[idx];
      if (node.isUnlocked) {
        return {
          'success': false,
          'message': 'Tato technologie je již odemčena.',
        };
      }
      final remaining = node.remainingRp;
      if (academy.researchPoints < remaining) {
        return {
          'success': false,
          'message':
              'Nedostatek výzkumných bodů (${academy.researchPoints}/$remaining RP). Běhej pro zisk RP!',
        };
      }

      final newRp = academy.researchPoints - remaining;
      nodes[idx] = node.copyWith(
        currentRp: node.rpCost,
        isUnlocked: true,
        isResearching: false,
      );
      final String? nextActive = academy.activeResearchNodeId == nodeId
          ? null
          : academy.activeResearchNodeId;
      final updatedAcademy = academy.copyWith(
        researchPoints: newRp,
        nodes: nodes,
        activeResearchNodeId: nextActive,
        totalTechsUnlocked: academy.totalTechsUnlocked + 1,
      );
      await addNanoCrystals(100);
      final updatedState = state.copyWith(academy: updatedAcademy);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'nodeTitle': node.title,
        'message':
            'Technologie ${node.title} úspěšně vyzkoumána! Pasivní bonus aktivován (+100 💎).',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při odemykání: $e'};
    }
  }

  /// Challenge a Grand Coliseum arena champion
  static Future<Map<String, dynamic>> challengeArenaChampion(
    String championId,
  ) async {
    try {
      final state = await getApexExpansionState();
      final coliseum = state.coliseum;
      final champions = coliseum.champions.toList();
      final idx = champions.indexWhere((c) => c.id == championId);
      if (idx == -1) {
        return {'success': false, 'message': 'Šampion nebyl nalezen.'};
      }
      final champ = champions[idx];
      if (champ.isDefeated) {
        return {
          'success': false,
          'message': 'Tento šampion byl již v aréně poražen!',
        };
      }

      for (int i = 0; i < champions.length; i++) {
        champions[i] = champions[i].copyWith(
          isCurrentChallenger: champions[i].id == championId,
        );
      }
      final updatedColiseum = coliseum.copyWith(
        champions: champions,
        activeChallengerId: championId,
      );
      final updatedState = state.copyWith(coliseum: updatedColiseum);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'championName': champ.name,
        'message':
            'Výzva přijata! Vyzval jsi šampiona ${champ.name}. Splň tréninkové podmínky pro vítězství!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při výzvě: $e'};
    }
  }

  /// Upgrade Titan Mech module
  static Future<Map<String, dynamic>> upgradeMechModule(String moduleId) async {
    try {
      final state = await getApexExpansionState();
      final mech = state.mech;
      final modules = mech.modules.toList();
      final idx = modules.indexWhere((m) => m.id == moduleId);
      if (idx == -1) {
        return {'success': false, 'message': 'Modul nebyl nalezen.'};
      }
      final mod = modules[idx];
      if (mod.isMaxLevel) {
        return {'success': false, 'message': 'Modul dosáhl maximální úrovně!'};
      }

      final crystals = await getNanoCrystals();
      if (crystals < mod.upgradeCostCrystals) {
        return {
          'success': false,
          'message':
              'Nedostatek krystalů ($crystals/${mod.upgradeCostCrystals} 💎).',
        };
      }
      if (state.academy.researchPoints < mod.upgradeCostRp) {
        return {
          'success': false,
          'message':
              'Nedostatek výzkumných bodů (${state.academy.researchPoints}/${mod.upgradeCostRp} RP).',
        };
      }

      await spendNanoCrystals(mod.upgradeCostCrystals);
      final updatedAcademy = state.academy.copyWith(
        researchPoints: state.academy.researchPoints - mod.upgradeCostRp,
      );

      final newLevel = mod.level + 1;
      modules[idx] = mod.copyWith(
        level: newLevel,
        upgradeCostCrystals: mod.upgradeCostCrystals + 100,
        upgradeCostRp: mod.upgradeCostRp + 40,
        bonusValue: mod.bonusValue + 10.0,
      );

      final updatedMech = mech.copyWith(modules: modules);
      final updatedState = state.copyWith(
        academy: updatedAcademy,
        mech: updatedMech,
      );
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'moduleName': mod.name,
        'newLevel': newLevel,
        'message': 'Mecha-modul ${mod.name} povýšen na úroveň $newLevel!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při vylepšování mecha: $e'};
    }
  }

  /// Deploy Titan Mech to a specific sector for defensive garrison
  static Future<Map<String, dynamic>> deployTitanMechToSector(
    String sectorId, [
    String? sectorName,
  ]) async {
    try {
      final state = await getApexExpansionState();
      final mech = state.mech;
      final name = sectorName ?? 'Sektor ${sectorId.toUpperCase()}';
      final updatedMech = mech.copyWith(
        isDeployed: true,
        deployedSectorId: sectorId,
        deployedSectorName: name,
        totalDeployments: mech.totalDeployments + 1,
      );
      final updatedState = state.copyWith(mech: updatedMech);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'sectorName': name,
        'message':
            'Předzvěstný Titán nasazen do pozice: $name! Obranný štít sektoru posílen o 150 %.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při nasazení titána: $e'};
    }
  }

  /// Recall Titan Mech from sector
  static Future<Map<String, dynamic>> recallTitanMech() async {
    try {
      final state = await getApexExpansionState();
      final mech = state.mech;
      if (!mech.isDeployed) {
        return {'success': false, 'message': 'Titán není momentálně nasazen.'};
      }
      final updatedMech = mech.copyWith(
        isDeployed: false,
        deployedSectorId: null,
        deployedSectorName: null,
      );
      final updatedState = state.copyWith(mech: updatedMech);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'message': 'Titán byl odvolán zpět do podzemní mecha-zbrojnice.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při odvolání: $e'};
    }
  }

  /// Trigger Titan Overdrive when power core is at 100%
  static Future<Map<String, dynamic>> triggerTitanOverdrive() async {
    try {
      final state = await getApexExpansionState();
      final mech = state.mech;
      if (!mech.isOverdriveReady) {
        return {
          'success': false,
          'message':
              'Fúzní jádro titána není plně nabito (${mech.powerCoreCharge}/100 %).',
        };
      }
      await addNanoCrystals(250);
      await chargeWarChest(50);
      final updatedMech = mech.copyWith(powerCoreCharge: 0);
      final updatedState = state.copyWith(mech: updatedMech);
      await saveApexExpansionState(updatedState);
      return {
        'success': true,
        'message':
            'TITÁNSKÝ PŘETÍŽENÝ VÝBOJ AKTIVOVÁN! +250 💎 a +50 bodů do válečné truhly!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Chyba při spuštění přetížení: $e'};
    }
  }

  /// Default Apex Expansion State
  static ConquestApexExpansionState _buildDefaultApexExpansionState([
    DateTime? now,
  ]) {
    return ConquestApexExpansionState(
      academy: ConquestResearchAcademyState(
        researchPoints: 200,
        nodes: _buildDefaultTechNodes(),
        activeResearchNodeId: 'tech_kin_2',
        totalTechsUnlocked: 1,
      ),
      coliseum: ConquestColiseumState(
        gloryPoints: 120,
        currentDivisionTier: 1,
        champions: _buildDefaultArenaChampions(),
        activeChallengerId: null,
        trophiesCount: 0,
      ),
      mech: ConquestTitanMechState(
        name: 'Předzvěstný Titán MK-IV',
        powerCoreCharge: 45,
        isDeployed: true,
        deployedSectorId: 'alfa',
        deployedSectorName: 'Severní Brána Alfa',
        pilotCallsign: 'Alfa-Pilot',
        modules: _buildDefaultMechModules(),
        totalDeployments: 3,
      ),
    );
  }

  static List<ConquestTechNode> _buildDefaultTechNodes() {
    return const [
      // Branch 1: Vojenská kinetika
      ConquestTechNode(
        id: 'tech_kin_1',
        title: 'Kinetické Posilovače Šlach',
        branch: 'kinetics',
        branchTitle: 'Vojenská kinetika',
        description:
            'Zvyšuje těžbu kinetického paliva o 15 % a odolnost při rychlém tempu.',
        rpCost: 100,
        currentRp: 100,
        isUnlocked: true,
        isResearching: false,
        iconEmoji: '⚔️',
        tier: 1,
        passiveBuffDescription: '+15 % těžba kinetického paliva',
      ),
      ConquestTechNode(
        id: 'tech_kin_2',
        title: 'Impulsní Odpalovače Střel',
        branch: 'kinetics',
        branchTitle: 'Vojenská kinetika',
        description:
            'Zvyšuje poškození nanášené nepřátelským bossům a citadelám o 25 %.',
        rpCost: 200,
        currentRp: 60,
        isUnlocked: false,
        isResearching: true,
        iconEmoji: '💥',
        tier: 2,
        passiveBuffDescription: '+25 % poškození bossům a citadelám',
      ),
      // Branch 2: Kyber-biologie
      ConquestTechNode(
        id: 'tech_bio_1',
        title: 'Syntetická Kyselina Mléčná',
        branch: 'cyberBio',
        branchTitle: 'Kyber-biologie',
        description:
            'Snižuje únavu svalů a zkracuje potřebný čas na obnovu štítů o 20 %.',
        rpCost: 150,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '🧬',
        tier: 1,
        passiveBuffDescription: '-20 % doba obnovy sektorových štítů',
      ),
      ConquestTechNode(
        id: 'tech_bio_2',
        title: 'Neuro-Kardio Optimalizace',
        branch: 'cyberBio',
        branchTitle: 'Kyber-biologie',
        description:
            'Poskytuje toleranci tempa +15 s/km při vyhodnocování rychlostních zkoušek.',
        rpCost: 250,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '🫀',
        tier: 2,
        passiveBuffDescription: 'Lepší vyhodnocení tempových zkoušek v aréně',
      ),
      // Branch 3: Astro-inženýrství
      ConquestTechNode(
        id: 'tech_astro_1',
        title: 'Atmosférické Tachyonové Sítě',
        branch: 'astro',
        branchTitle: 'Astro-inženýrství',
        description:
            'Zdvojnásobuje dosah a krystalový zisk z kalibrace orbitálních družic.',
        rpCost: 180,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '🛰️',
        tier: 1,
        passiveBuffDescription:
            '+50 % bonus nanokrystalů z orbitálních satelitů',
      ),
      ConquestTechNode(
        id: 'tech_astro_2',
        title: 'Sub-Orbitální Kapsle Zásob',
        branch: 'astro',
        branchTitle: 'Astro-inženýrství',
        description: 'Zásobovací kontejnery dopadají do okolí o 30 % častěji.',
        rpCost: 300,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '📦',
        tier: 2,
        passiveBuffDescription: 'Rychlejší obnova sektorových shozů zásob',
      ),
      // Branch 4: Prekurzorové technologie
      ConquestTechNode(
        id: 'tech_prec_1',
        title: 'Chrono-Kvantový Rezonátor',
        branch: 'precursor',
        branchTitle: 'Prekurzorové technologie',
        description: 'Stabilizace Chrono-Trhlin přináší o 100 💎 vyšší odměnu.',
        rpCost: 220,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '🌌',
        tier: 1,
        passiveBuffDescription: '+100 💎 ze stabilizace časových anomálií',
      ),
      ConquestTechNode(
        id: 'tech_prec_2',
        title: 'Temno-Hmotný Kondenzátor',
        branch: 'precursor',
        branchTitle: 'Prekurzorové technologie',
        description:
            'Trvalý pasivní zisk +15 % krystalů ze všech aktivit v regionu.',
        rpCost: 400,
        currentRp: 0,
        isUnlocked: false,
        isResearching: false,
        iconEmoji: '🔮',
        tier: 3,
        passiveBuffDescription: '+15 % globální multiplikátor nanokrystalů',
      ),
    ];
  }

  static List<ConquestArenaChampion> _buildDefaultArenaChampions() {
    return const [
      // Division 1: Bronzová
      ConquestArenaChampion(
        id: 'champ_b1',
        name: 'Goran "Brousek" Varga',
        title: 'Šampion Nováčků',
        divisionTier: 1,
        avatarEmoji: '🥊',
        requiredDistanceKm: 3.0,
        requiredMaxPaceMinKm: 6.5,
        requiredElevationM: 10.0,
        rewardGlory: 100,
        rewardCrystals: 150,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'V aréně tě čeká tvrdá lekce vytrvalosti!',
      ),
      ConquestArenaChampion(
        id: 'champ_b2',
        name: 'Elena "Blesk" Růžičková',
        title: 'Sprinterská Přízrak',
        divisionTier: 1,
        avatarEmoji: '⚡',
        requiredDistanceKm: 4.0,
        requiredMaxPaceMinKm: 5.75,
        requiredElevationM: 0.0,
        rewardGlory: 150,
        rewardCrystals: 200,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'Kdo nedrží krok, ten v prachu zůstane!',
      ),
      // Division 2: Stříbrná
      ConquestArenaChampion(
        id: 'champ_s1',
        name: 'Kapitán Marcus "Ocel" Drake',
        title: 'Ostřílený Gladiátor',
        divisionTier: 2,
        avatarEmoji: '🛡️',
        requiredDistanceKm: 6.0,
        requiredMaxPaceMinKm: 5.5,
        requiredElevationM: 40.0,
        rewardGlory: 250,
        rewardCrystals: 300,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'Disciplína láme i ty nejtvrdší soupeře.',
      ),
      // Division 3: Zlatá
      ConquestArenaChampion(
        id: 'champ_g1',
        name: 'Valérie "Vichřice" Novak',
        title: 'Vládkyně Písčin',
        divisionTier: 3,
        avatarEmoji: '🌪️',
        requiredDistanceKm: 8.0,
        requiredMaxPaceMinKm: 5.25,
        requiredElevationM: 80.0,
        rewardGlory: 400,
        rewardCrystals: 450,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'Vítr tě smete ještě před polovinou tratě.',
      ),
      // Division 4: Diamantová
      ConquestArenaChampion(
        id: 'champ_d1',
        name: 'Lord Kaelen "Ničitel"',
        title: 'Přeborník Diamantového Kruhu',
        divisionTier: 4,
        avatarEmoji: '💎',
        requiredDistanceKm: 10.0,
        requiredMaxPaceMinKm: 5.0,
        requiredElevationM: 120.0,
        rewardGlory: 600,
        rewardCrystals: 650,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'Diamant se brousí jen pod extrémním tlakem!',
      ),
      // Division 5: Titánská
      ConquestArenaChampion(
        id: 'champ_t1',
        name: 'Aurelius "Nesmrtelný" Primus',
        title: 'Předzvěstný Vládce Titánské Arény',
        divisionTier: 5,
        avatarEmoji: '👑',
        requiredDistanceKm: 12.0,
        requiredMaxPaceMinKm: 4.75,
        requiredElevationM: 150.0,
        rewardGlory: 1000,
        rewardCrystals: 1200,
        isDefeated: false,
        isCurrentChallenger: false,
        tacticalQuote: 'Stojíš před samotnou legendou. Poklekni nebo běž!',
      ),
    ];
  }

  static List<ConquestMechModule> _buildDefaultMechModules() {
    return const [
      ConquestMechModule(
        id: 'mech_mod_chassis',
        slotName: 'Exoskelet',
        name: 'Titan-Volframový Trup',
        level: 1,
        maxLevel: 5,
        bonusType: 'defense',
        bonusValue: 20.0,
        upgradeCostCrystals: 150,
        upgradeCostRp: 40,
        iconEmoji: '🛡️',
      ),
      ConquestMechModule(
        id: 'mech_mod_right_arm',
        slotName: 'Pravá zbraň',
        name: 'Dvouhlavňový Plazmový Kanon',
        level: 1,
        maxLevel: 5,
        bonusType: 'attack',
        bonusValue: 25.0,
        upgradeCostCrystals: 180,
        upgradeCostRp: 50,
        iconEmoji: '🔥',
      ),
      ConquestMechModule(
        id: 'mech_mod_left_arm',
        slotName: 'Levá zbraň',
        name: 'Defenzivní Iontový Štít',
        level: 1,
        maxLevel: 5,
        bonusType: 'shield',
        bonusValue: 15.0,
        upgradeCostCrystals: 140,
        upgradeCostRp: 35,
        iconEmoji: '⚡',
      ),
      ConquestMechModule(
        id: 'mech_mod_legs',
        slotName: 'Pohon',
        name: 'Hydraulické Kinetické Nohy',
        level: 1,
        maxLevel: 5,
        bonusType: 'mobility',
        bonusValue: 10.0,
        upgradeCostCrystals: 160,
        upgradeCostRp: 45,
        iconEmoji: '🦿',
      ),
      ConquestMechModule(
        id: 'mech_mod_head',
        slotName: 'Senzory',
        name: 'Tachyonový Zaměřovací Vizor',
        level: 1,
        maxLevel: 5,
        bonusType: 'targeting',
        bonusValue: 15.0,
        upgradeCostCrystals: 170,
        upgradeCostRp: 40,
        iconEmoji: '👁️',
      ),
      ConquestMechModule(
        id: 'mech_mod_core',
        slotName: 'Jádro',
        name: 'Fúzní Prekurzorový Reaktor',
        level: 1,
        maxLevel: 5,
        bonusType: 'energy',
        bonusValue: 30.0,
        upgradeCostCrystals: 220,
        upgradeCostRp: 60,
        iconEmoji: '⚛️',
      ),
    ];
  }

  static List<ConquestSpeedTrap> _buildDefaultSpeedTraps([
    List<GpsRoute>? routes,
  ]) {
    double centerLat = 50.0875;
    double centerLng = 14.4212;
    if (routes != null && routes.isNotEmpty && routes.first.points.isNotEmpty) {
      centerLat = routes.first.points.first.latitude;
      centerLng = routes.first.points.first.longitude;
    }
    return [
      ConquestSpeedTrap(
        id: 'trap_sprint_400',
        name: 'Sprintová radarová brána "Blesk" (400 m)',
        segmentLengthMeters: 400,
        targetPaceMinKm: 3.5,
        aiRecordTimeSeconds: 84,
        aiRecordHolderName: 'Viktor "Blesk" Kovář',
        elevationGainMeters: 0,
        dailyDividendsCrystals: 50,
        latitude: centerLat + 0.0020,
        longitude: centerLng + 0.0015,
        endLatitude: centerLat + 0.0045,
        endLongitude: centerLng + 0.0025,
      ),
      ConquestSpeedTrap(
        id: 'trap_hill_800',
        name: 'Vrchařská stěna "Skála" (800 m)',
        segmentLengthMeters: 800,
        targetPaceMinKm: 4.5,
        aiRecordTimeSeconds: 216,
        aiRecordHolderName: 'Hugo "Skála" Richter',
        elevationGainMeters: 35,
        dailyDividendsCrystals: 80,
        latitude: centerLat - 0.0030,
        longitude: centerLng - 0.0020,
        endLatitude: centerLat - 0.0070,
        endLongitude: centerLng - 0.0035,
      ),
      ConquestSpeedTrap(
        id: 'trap_tempo_1200',
        name: 'Vytrvalostní koridor "Vlčice" (1200 m)',
        segmentLengthMeters: 1200,
        targetPaceMinKm: 4.2,
        aiRecordTimeSeconds: 302,
        aiRecordHolderName: 'Elena "Vlčice" Moravec',
        elevationGainMeters: 10,
        dailyDividendsCrystals: 120,
        latitude: centerLat + 0.0050,
        longitude: centerLng - 0.0030,
        endLatitude: centerLat + 0.0110,
        endLongitude: centerLng - 0.0050,
      ),
    ];
  }

  static List<ConquestEmergencyIncursion> _buildDefaultEmergencyIncursions([
    List<GpsRoute>? routes,
    DateTime? now,
  ]) {
    final ref = now ?? DateTime.now();
    return [
      ConquestEmergencyIncursion(
        incursionId: 'incursion_alpha',
        targetSectorName: 'Centrální sektor',
        invadingFaction: 'Železné jádro',
        threatLevel: 3,
        expiresAt: ref.add(const Duration(hours: 18)),
        requiredDistanceKm: 3.0,
        crystalBounty: 350,
      ),
      ConquestEmergencyIncursion(
        incursionId: 'incursion_beta',
        targetSectorName: 'Severní koridor',
        invadingFaction: 'Iontový vír',
        threatLevel: 4,
        expiresAt: ref.add(const Duration(hours: 36)),
        requiredDistanceKm: 5.0,
        crystalBounty: 500,
      ),
    ];
  }

  static List<ConquestPowerGridLink> _buildPowerGridLinks(
    HexTerritory territory,
    Map<String, ConquestHexBuilding> hexBuildings,
    List<GpsRoute> routes,
  ) {
    final links = <ConquestPowerGridLink>[];
    final cells = territory.cells
        .where((c) => c.isFilled || c.visitCount > 0)
        .toList();
    if (cells.length >= 2) {
      for (int i = 0; i < cells.length - 1 && links.length < 8; i++) {
        final a = cells[i];
        final b = cells[i + 1];
        links.add(
          ConquestPowerGridLink(
            sourceHexId: a.id,
            targetHexId: b.id,
            sourceLat: a.center.latitude,
            sourceLng: a.center.longitude,
            targetLat: b.center.latitude,
            targetLng: b.center.longitude,
            energyFlowLevel: (i % 3) + 1,
            synergyMultiplier: 1.5,
            isActive: true,
          ),
        );
      }
    }

    if (links.isEmpty) {
      double centerLat = 50.0875;
      double centerLng = 14.4212;
      if (routes.isNotEmpty && routes.first.points.isNotEmpty) {
        centerLat = routes.first.points.first.latitude;
        centerLng = routes.first.points.first.longitude;
      }
      links.addAll([
        ConquestPowerGridLink(
          sourceHexId: 'sector_central',
          targetHexId: 'sector_north',
          sourceLat: centerLat,
          sourceLng: centerLng,
          targetLat: centerLat + 0.007,
          targetLng: centerLng + 0.005,
          energyFlowLevel: 2,
          synergyMultiplier: 1.5,
          isActive: true,
        ),
        ConquestPowerGridLink(
          sourceHexId: 'sector_central',
          targetHexId: 'sector_east',
          sourceLat: centerLat,
          sourceLng: centerLng,
          targetLat: centerLat - 0.005,
          targetLng: centerLng + 0.008,
          energyFlowLevel: 2,
          synergyMultiplier: 1.5,
          isActive: true,
        ),
      ]);
    }
    return links;
  }

  /// Asynchronously loads all persisted parameters and builds a full MapConquestSeasonSnapshot
  Future<MapConquestSeasonSnapshot> buildAsync({
    required List<GpsRoute> routes,
    required String scopeLabel,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final claimedMilestones = await getClaimedMilestones();
    final equippedRelics = await getEquippedRelics();
    final fortifiedSectors = await getFortifiedSectors();
    final claimedSupplyDrops = await getClaimedSupplyDrops();
    final overlordSectors = await getOverlordSectors();
    final relicLevels = await getRelicLevels();
    final crystals = await getNanoCrystals();
    final warChest = await getWarChestCharge();
    final streak = await getConquestStreak();
    final treasury = await getTreasuryScore();
    final defendedSieges = await getDefendedSieges();
    final acceptedContracts = await getAcceptedContracts();
    final completedContracts = await getCompletedContracts();
    final defeatedTitanBosses = await getDefeatedTitanBosses();
    final hexBuildings = await getHexBuildings();
    final districtAnomalies = await getDistrictAnomalies();
    final frontlineSectors = await getFrontlineSectors();
    final ghostDuel = await getActiveGhostDuel();
    final speedTraps = await getSpeedTraps(routes);
    final emergencyIncursions = await getEmergencyIncursions(routes, now);
    final districtGovernor = await getDistrictGovernor(null, now);
    final naniteBoosters = await getNaniteBoosters();
    final biomeMasteries = await getBiomeMasteries(routes);
    final patrolDrones = await getPatrolDrones(routes, now);
    final expeditions = await getExpeditions(routes, now);
    final warBanners = await getWarBanners(routes, now);
    final kineticRunes = await getKineticRunes();
    final citadelRaids = await getCitadelRaids(routes, now);
    final cyberAugments = await getCyberAugments();
    final specialOperations = await getSpecialOperations(routes, now);
    final combatDoctrines = await getCombatDoctrines();
    final supplyConvoys = await getSupplyConvoys();
    final orbitalSatellites = await getOrbitalSatellites(routes, now);
    final geothermalDrills = await getGeothermalDrills(routes, now);
    final hyperloopLines = await getHyperloopLines(routes, now);
    final fusionReactors = await getFusionReactors(routes, now);
    final forwardBases = await getForwardBases(routes, now);
    final regionalWonders = await getRegionalWonders(routes, now);
    final chronoRifts = await getChronoRifts(routes, now);
    final exoChassis = await getExoChassis();
    final tacticalGadgets = await getTacticalGadgets();
    final activePerks = await getActivePerkCards();
    final worldEvents = await getWorldEvents(routes, now);
    final grandPrixState = await getSundayGrandPrixState(null, now);
    final kineticComboState = await getKineticComboState(now);
    final sectorAnomalies = await getSectorBiomeAnomalies(now);
    final activeBounties = await getBountyContracts(now);
    final districtBelts = await getDistrictBelts(now);
    final companions = await getCompanions(now);
    final sabotageTargets = await getSabotageTargets(now);
    final decryptionDisks = await getDecryptionDisks();
    final decryptionTerminal = await getDecryptionTerminal(now);
    final blackMarket = await getBlackMarketState(now);
    final warCouncil = await getWarCouncilState(now);
    final apexState = await getApexExpansionState(now);

    return build(
      routes: routes,
      scopeLabel: scopeLabel,
      referenceDate: referenceDate,
      claimedMilestoneIds: claimedMilestones,
      equippedRelicIds: equippedRelics,
      fortifiedSectors: fortifiedSectors,
      claimedSupplyDropIds: claimedSupplyDrops,
      overlordSectorIds: overlordSectors,
      relicLevels: relicLevels,
      nanoCrystals: crystals,
      warChestCharge: warChest,
      conquestStreak: streak,
      treasuryScore: treasury,
      defendedSiegeIds: defendedSieges,
      acceptedContractIds: acceptedContracts,
      completedContractIds: completedContracts,
      defeatedTitanBossIds: defeatedTitanBosses,
      hexBuildings: hexBuildings,
      districtAnomalies: districtAnomalies,
      frontlineSectors: frontlineSectors,
      activeGhostDuel: ghostDuel,
      speedTraps: speedTraps,
      emergencyIncursions: emergencyIncursions,
      districtGovernor: districtGovernor,
      naniteBoosters: naniteBoosters,
      biomeMasteries: biomeMasteries,
      patrolDrones: patrolDrones,
      expeditions: expeditions,
      warBanners: warBanners,
      kineticRunes: kineticRunes,
      citadelRaids: citadelRaids,
      cyberAugments: cyberAugments,
      specialOperations: specialOperations,
      combatDoctrines: combatDoctrines,
      supplyConvoys: supplyConvoys,
      orbitalSatellites: orbitalSatellites,
      geothermalDrills: geothermalDrills,
      hyperloopLines: hyperloopLines,
      fusionReactors: fusionReactors,
      forwardBases: forwardBases,
      regionalWonders: regionalWonders,
      chronoRifts: chronoRifts,
      exoChassis: exoChassis,
      tacticalGadgets: tacticalGadgets,
      activePerkCards: activePerks,
      worldEvents: worldEvents,
      grandPrixState: grandPrixState,
      kineticComboState: kineticComboState,
      sectorAnomalies: sectorAnomalies,
      activeBounties: activeBounties,
      districtBelts: districtBelts,
      companions: companions,
      sabotageTargets: sabotageTargets,
      decryptionDisks: decryptionDisks,
      decryptionTerminal: decryptionTerminal,
      blackMarket: blackMarket,
      warCouncil: warCouncil,
      apexState: apexState,
    );
  }

  /// Lightweight projection for callers that only display the 4 contribution
  /// summary fields (avoids building 45+ RPG subsystems and 8,000 hex polygons).
  MapConquestContributionSummary buildSummary({
    required List<GpsRoute> routes,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final seasonBounds = _seasonBounds(now);
    final seasonRoutes = routes
        .where((route) {
          final recordedAt = route.recordedAt;
          if (recordedAt == null) {
            return true;
          }
          return !recordedAt.isBefore(seasonBounds.start) &&
              recordedAt.isBefore(seasonBounds.end);
        })
        .toList(growable: false);

    final metrics = HexGridUtils.countTerritoryMetrics(seasonRoutes);
    final distanceKm = _distanceKm(seasonRoutes);
    final activeDays = _activeDays(seasonRoutes, now);
    final conquestScore = _score(
      capturedHexes: metrics.capturedHexes,
      filledAreas: metrics.filledAreas,
      distanceKm: distanceKm,
      activeDays: activeDays,
    );
    final tier = _tierFor(conquestScore);
    final resetLabel = _resetLabel(now, seasonBounds.end);
    final nextMission = _nextMission(
      routes: seasonRoutes,
      activeDays: activeDays,
      filledAreas: metrics.filledAreas,
      capturedHexes: metrics.capturedHexes,
      distanceKm: distanceKm,
    );
    return MapConquestContributionSummary(
      conquestScore: conquestScore,
      tierLabel: tier.label,
      nextMission: nextMission,
      resetLabel: resetLabel,
    );
  }

  MapConquestSeasonSnapshot build({
    required List<GpsRoute> routes,
    required String scopeLabel,
    DateTime? referenceDate,
    Set<String>? claimedMilestoneIds,
    Set<String>? equippedRelicIds,
    Map<String, DateTime>? fortifiedSectors,
    Set<String>? claimedSupplyDropIds,
    Set<String>? overlordSectorIds,
    Map<String, int>? relicLevels,
    int? nanoCrystals,
    int? warChestCharge,
    int conquestStreak = 3,
    int treasuryScore = 0,
    Set<String>? defendedSiegeIds,
    Set<String>? acceptedContractIds,
    Set<String>? completedContractIds,
    Set<String>? defeatedTitanBossIds,
    Map<String, ConquestHexBuilding>? hexBuildings,
    List<ConquestDistrictAnomaly>? districtAnomalies,
    List<ConquestFrontlineSector>? frontlineSectors,
    ConquestGhostDuel? activeGhostDuel,
    List<ConquestSpeedTrap>? speedTraps,
    List<ConquestPowerGridLink>? powerGridLinks,
    List<ConquestEmergencyIncursion>? emergencyIncursions,
    ConquestDistrictGovernor? districtGovernor,
    List<ConquestNaniteBooster>? naniteBoosters,
    List<ConquestBiomeMastery>? biomeMasteries,
    List<ConquestPatrolDrone>? patrolDrones,
    List<ConquestExpedition>? expeditions,
    List<ConquestWarBanner>? warBanners,
    List<ConquestKineticRune>? kineticRunes,
    List<ConquestCitadelRaid>? citadelRaids,
    List<ConquestCyberAugment>? cyberAugments,
    List<ConquestSpecialOperation>? specialOperations,
    List<ConquestCombatDoctrine>? combatDoctrines,
    List<ConquestSupplyConvoy>? supplyConvoys,
    List<ConquestOrbitalSatellite>? orbitalSatellites,
    List<ConquestGeothermalDrill>? geothermalDrills,
    List<ConquestHyperloopLine>? hyperloopLines,
    List<ConquestFusionReactor>? fusionReactors,
    List<ConquestForwardBase>? forwardBases,
    List<ConquestRegionalWonder>? regionalWonders,
    List<ConquestChronoRift>? chronoRifts,
    ConquestExoChassis? exoChassis,
    List<ConquestTacticalGadget>? tacticalGadgets,
    List<ConquestRoguelitePerkCard>? activePerkCards,
    List<ConquestWorldEvent>? worldEvents,
    ConquestSundayGrandPrixState? grandPrixState,
    ConquestKineticComboState? kineticComboState,
    List<ConquestSectorBiomeAnomaly>? sectorAnomalies,
    List<ConquestBountyContract>? activeBounties,
    List<ConquestDistrictBelt>? districtBelts,
    List<ConquestCompanion>? companions,
    List<ConquestSabotageTarget>? sabotageTargets,
    List<ConquestDecryptionDisk>? decryptionDisks,
    ConquestDecryptionTerminalState? decryptionTerminal,
    ConquestBlackMarketState? blackMarket,
    ConquestWarCouncilState? warCouncil,
    ConquestApexExpansionState? apexState,
  }) {
    final now = referenceDate ?? DateTime.now();
    final seasonBounds = _seasonBounds(now);
    final seasonRoutes = routes
        .where((route) {
          final recordedAt = route.recordedAt;
          if (recordedAt == null) {
            return true;
          }
          return !recordedAt.isBefore(seasonBounds.start) &&
              recordedAt.isBefore(seasonBounds.end);
        })
        .toList(growable: false);

    final territory = HexGridUtils.buildTerritory(seasonRoutes);
    final capturedHexes = territory.filledCells.length;
    final filledAreas = territory.filledAreas.length;
    final controlledAreaKm2 = territory.filledAreas.fold<double>(
      0,
      (sum, area) => sum + area.areaKm2,
    );
    final distanceKm = _distanceKm(seasonRoutes);
    final activeDays = _activeDays(seasonRoutes, now);
    final conquestScore = _score(
      capturedHexes: capturedHexes,
      filledAreas: filledAreas,
      distanceKm: distanceKm,
      activeDays: activeDays,
    );
    final tier = _tierFor(conquestScore);
    final progress = _progressToNextTier(conquestScore, tier);
    final resetLabel = _resetLabel(now, seasonBounds.end);

    final effectiveOverlordIds = overlordSectorIds ?? const <String>{};
    final effectiveClaimedDropIds = claimedSupplyDropIds ?? const <String>{};
    final effectiveDefendedSiegeIds = defendedSiegeIds ?? const <String>{};
    final effectiveAcceptedContractIds =
        acceptedContractIds ?? const <String>{};
    final effectiveCompletedContractIds =
        completedContractIds ?? const <String>{};
    final effectiveDefeatedBossIds = defeatedTitanBossIds ?? const <String>{};

    final guardians = _buildGuardians(
      routes: seasonRoutes,
      overlordSectorIds: effectiveOverlordIds,
    );

    final sieges = _buildSieges(
      routes: seasonRoutes,
      now: now,
      defendedSiegeIds: effectiveDefendedSiegeIds,
    );

    final sectors = _buildSectors(
      seasonRoutes,
      now,
      fortifiedSectors: fortifiedSectors,
      guardians: guardians,
      sieges: sieges,
    );

    final supplyDrops = _buildSupplyDrops(
      routes: seasonRoutes,
      now: now,
      claimedDropIds: effectiveClaimedDropIds,
    );

    final contracts = _buildContracts(
      routes: seasonRoutes,
      acceptedIds: effectiveAcceptedContractIds,
      completedIds: effectiveCompletedContractIds,
    );

    final titanBosses = _buildTitanBosses(
      routes: seasonRoutes,
      defeatedBossIds: effectiveDefeatedBossIds,
    );

    final battery = _buildKineticBattery(routes: seasonRoutes, now: now);

    final dailyPatrols = _buildDailyPatrols(routes: seasonRoutes, now: now);

    final localRivals = _buildLocalRivals(routes: seasonRoutes, now: now);

    final fortifiedCount = sectors.where((s) => s.isFortified).length;
    final hasQuadDominance =
        sectors.isNotEmpty && sectors.every((s) => s.controlPercentage >= 40.0);

    final effectiveClaimedIds = claimedMilestoneIds ?? const <String>{};
    final effectiveEquippedIds =
        equippedRelicIds ?? const <String>{'relic_radar'};

    final milestones = _buildMilestones(
      capturedHexes: capturedHexes,
      controlledAreaKm2: controlledAreaKm2,
      filledAreas: filledAreas,
      sectors: sectors,
      activeDays: activeDays,
      distanceKm: distanceKm,
      conquestStreak: conquestStreak,
      treasuryScore: treasuryScore,
      fortifiedSectorsCount: fortifiedCount,
      claimedIds: effectiveClaimedIds,
    );

    final completedMilestonesCount = milestones
        .where((m) => m.isCompleted)
        .length;
    final unclaimedMilestonesCount = milestones
        .where((m) => m.isCompleted && !m.isClaimed)
        .length;
    final milestonesProgress = milestones.isEmpty
        ? 0.0
        : completedMilestonesCount / milestones.length;

    final relics = _buildRelics(
      milestones: milestones,
      equippedIds: effectiveEquippedIds,
      relicLevels: relicLevels,
    );

    final tacticalMissions = _buildTacticalMissions(
      sectors: sectors,
      filledAreas: filledAreas,
      capturedHexes: capturedHexes,
      distanceKm: distanceKm,
    );

    final dominanceRank = ConquestDominanceRank.calculate(
      conquestScore: conquestScore,
      completedMilestones: completedMilestonesCount,
    );

    int blitzMultiplier = 1;
    String blitzTitle = '1× Základní tempo';
    if (seasonRoutes.isNotEmpty) {
      final recentRoutes = seasonRoutes.where((r) {
        final rec = r.recordedAt;
        return rec != null && now.difference(rec).inDays <= 3;
      }).toList();
      if (recentRoutes.length >= 3 || distanceKm >= 8.0) {
        blitzMultiplier = 3;
        blitzTitle = '3× Blesková horečka (+50% bonus)';
      } else if (recentRoutes.isNotEmpty) {
        blitzMultiplier = 2;
        blitzTitle = '2× Teritoriální spěch';
      }
    }

    final chestCharge =
        warChestCharge ??
        ((capturedHexes * 5 + completedMilestonesCount * 15 + activeDays * 4)
            .clamp(0, 100));
    final crystalsBalance = nanoCrystals ?? 320;

    final warChest = ConquestWarChest(
      currentCharge: chestCharge,
      nanoCrystalsBalance: crystalsBalance,
      blitzComboMultiplier: blitzMultiplier,
      blitzComboTitle: blitzTitle,
    );

    return MapConquestSeasonSnapshot(
      seasonLabel: tier.seasonLabel(seasonBounds.index),
      seasonStart: seasonBounds.start,
      seasonEnd: seasonBounds.end,
      resetLabel: resetLabel,
      scopeLabel: scopeLabel,
      routeCount: seasonRoutes.length,
      activeDays: activeDays,
      capturedHexes: capturedHexes,
      filledAreas: filledAreas,
      distanceKm: distanceKm,
      controlledAreaKm2: controlledAreaKm2,
      conquestScore: conquestScore,
      tierLabel: tier.label,
      summary: _summary(
        score: conquestScore,
        tier: tier.label,
        capturedHexes: capturedHexes,
        filledAreas: filledAreas,
        distanceKm: distanceKm,
        activeDays: activeDays,
      ),
      clubHook: _clubHook(
        score: conquestScore,
        filledAreas: filledAreas,
        capturedHexes: capturedHexes,
        hasQuadDominance: hasQuadDominance,
      ),
      nextMission: _nextMission(
        routes: seasonRoutes,
        activeDays: activeDays,
        filledAreas: filledAreas,
        capturedHexes: capturedHexes,
        distanceKm: distanceKm,
      ),
      rewardHeadline: _rewardHeadline(tier.label, conquestScore),
      nextRewardLabel: tier.nextLabel ?? 'Season cap reached',
      nextRewardProgress: progress,
      rewardSignals: _rewardSignals(
        capturedHexes: capturedHexes,
        filledAreas: filledAreas,
        distanceKm: distanceKm,
      ),
      sectors: sectors,
      milestones: milestones,
      relics: relics,
      tacticalMissions: tacticalMissions,
      dominanceRank: dominanceRank,
      completedMilestonesCount: completedMilestonesCount,
      totalMilestonesCount: milestones.length,
      milestonesProgress: milestonesProgress,
      hasQuadraticDominance: hasQuadDominance,
      fortifiedSectorsCount: fortifiedCount,
      unclaimedMilestonesCount: unclaimedMilestonesCount,
      sectorGuardians: guardians,
      supplyDrops: supplyDrops,
      warChest: warChest,
      nanoCrystalsBalance: crystalsBalance,
      defeatedGuardiansCount: guardians.where((g) => g.isDefeated).length,
      availableSupplyDropsCount: supplyDrops.where((d) => !d.isClaimed).length,
      sieges: sieges,
      contracts: contracts,
      titanBosses: titanBosses,
      activeSiegesCount: sieges
          .where((s) => !s.isDefended && !s.isExpiredAt(now))
          .length,
      acceptedContractsCount: contracts
          .where((c) => c.isAccepted && !c.isCompleted)
          .length,
      battery: battery,
      dailyPatrols: dailyPatrols,
      localRivals: localRivals,
      hexBuildings: hexBuildings ?? const {},
      districtAnomalies:
          districtAnomalies ?? _buildDistrictAnomalies(seasonRoutes),
      frontlineSectors: frontlineSectors ?? _buildFrontlineSectors(),
      activeGhostDuel: activeGhostDuel,
      speedTraps: speedTraps ?? _buildDefaultSpeedTraps(seasonRoutes),
      powerGridLinks:
          powerGridLinks ??
          _buildPowerGridLinks(
            territory,
            hexBuildings ?? const {},
            seasonRoutes,
          ),
      emergencyIncursions:
          emergencyIncursions ??
          _buildDefaultEmergencyIncursions(seasonRoutes, now),
      districtGovernor:
          districtGovernor ?? _buildDefaultDistrictGovernor(seasonRoutes, now),
      naniteBoosters: naniteBoosters ?? _buildDefaultNaniteBoosters(),
      biomeMasteries:
          biomeMasteries ?? _buildDefaultBiomeMasteries(seasonRoutes),
      patrolDrones:
          patrolDrones ?? _buildDefaultPatrolDrones(seasonRoutes, now),
      expeditions: expeditions ?? _buildDefaultExpeditions(seasonRoutes, now),
      warBanners: warBanners ?? _buildDefaultWarBanners(seasonRoutes, now),
      kineticRunes:
          kineticRunes ?? _buildDefaultKineticRunes(seasonRoutes, now),
      citadelRaids:
          citadelRaids ?? _buildDefaultCitadelRaids(seasonRoutes, now),
      cyberAugments:
          cyberAugments ?? _buildDefaultCyberAugments(seasonRoutes, now),
      specialOperations:
          specialOperations ??
          _buildDefaultSpecialOperations(seasonRoutes, now),
      combatDoctrines: combatDoctrines ?? _buildDefaultCombatDoctrines(),
      supplyConvoys: supplyConvoys ?? _buildDefaultSupplyConvoys(),
      orbitalSatellites:
          orbitalSatellites ??
          _buildDefaultOrbitalSatellites(seasonRoutes, now),
      geothermalDrills:
          geothermalDrills ?? _buildDefaultGeothermalDrills(seasonRoutes, now),
      hyperloopLines:
          hyperloopLines ?? _buildDefaultHyperloopLines(seasonRoutes, now),
      fusionReactors:
          fusionReactors ?? _buildDefaultFusionReactors(seasonRoutes, now),
      forwardBases:
          forwardBases ?? _buildDefaultForwardBases(seasonRoutes, now),
      regionalWonders:
          regionalWonders ?? _buildDefaultRegionalWonders(seasonRoutes, now),
      chronoRifts: chronoRifts ?? _buildDefaultChronoRifts(now),
      exoChassis: exoChassis ?? _buildDefaultExoChassis(),
      tacticalGadgets: tacticalGadgets ?? _buildDefaultTacticalGadgets(),
      activePerkCards: activePerkCards ?? _buildDefaultPerkCards(),
      worldEvents: worldEvents ?? _buildDefaultWorldEvents(seasonRoutes, now),
      grandPrixState:
          grandPrixState ?? _buildSundayGrandPrixState(localRivals, now),
      kineticComboState: kineticComboState ?? const ConquestKineticComboState(),
      sectorAnomalies:
          sectorAnomalies ?? _buildDefaultSectorBiomeAnomalies(now),
      activeBounties: activeBounties ?? _buildDefaultBounties(now),
      districtBelts: districtBelts ?? _buildDefaultDistrictBelts(),
      companions: companions ?? _buildDefaultCompanions(),
      sabotageTargets: sabotageTargets ?? _buildDefaultSabotageTargets(),
      decryptionDisks: decryptionDisks ?? _buildDefaultDecryptionDisks(),
      decryptionTerminal:
          decryptionTerminal ?? const ConquestDecryptionTerminalState(),
      blackMarket: blackMarket ?? _buildDefaultBlackMarketState(now),
      warCouncil: warCouncil ?? _buildDefaultWarCouncilState(now),
      apexState: apexState ?? _buildDefaultApexExpansionState(now),
    );
  }

  List<ConquestDistrictAnomaly> _buildDistrictAnomalies(List<GpsRoute> routes) {
    double centerLat = 50.0875;
    double centerLng = 14.4212;
    if (routes.isNotEmpty && routes.first.points.isNotEmpty) {
      centerLat = routes.first.points.first.latitude;
      centerLng = routes.first.points.first.longitude;
    }
    return [
      ConquestDistrictAnomaly(
        id: 'anomaly_pod_1',
        title: 'Ztracený kinetický kontejner',
        description:
            'Havarovaný energetický modul z dob první expanze. Poskytne masivní náboj kinetické baterii.',
        iconEmoji: '⚡',
        latitude: centerLat + 0.0035,
        longitude: centerLng + 0.0042,
        category: 'energy_pod',
        rewardCrystals: 180,
        rewardFuel: 240,
        rewardConquestPts: 220,
      ),
      ConquestDistrictAnomaly(
        id: 'anomaly_beacon_1',
        title: 'Starý vojenský geodetický bod',
        description:
            'Vysokofrekvenční geodetický maják. Průzkum stabilizuje okolní sektory a zvedne vliv Cechu.',
        iconEmoji: '📡',
        latitude: centerLat - 0.0045,
        longitude: centerLng + 0.0031,
        category: 'geodetic_beacon',
        rewardCrystals: 220,
        rewardFuel: 190,
        rewardConquestPts: 320,
      ),
      ConquestDistrictAnomaly(
        id: 'anomaly_cache_1',
        title: 'Biometrická nanokapsle',
        description:
            'Skrytá schránka obsahující metabolické nanity. Okamžitě nabije válečnou truhlu o +25%.',
        iconEmoji: '🧬',
        latitude: centerLat + 0.0052,
        longitude: centerLng - 0.0048,
        category: 'biometric_cache',
        rewardCrystals: 260,
        rewardFuel: 180,
        rewardConquestPts: 280,
      ),
      ConquestDistrictAnomaly(
        id: 'anomaly_rift_1',
        title: 'Rychlostní trhlina (Sub 5:00 / >12 km/h)',
        description:
            'Nestabilní tachyonová brána! Prolomení vyžaduje sprint rychlostí nad 12 km/h (tempo pod 5:00/km).',
        iconEmoji: '🏆',
        latitude: centerLat - 0.0028,
        longitude: centerLng - 0.0055,
        category: 'speed_rift',
        rewardCrystals: 350,
        rewardFuel: 300,
        rewardConquestPts: 450,
        minSpeedKmh: 12.0,
      ),
    ];
  }

  List<ConquestFrontlineSector> _buildFrontlineSectors() {
    return [
      const ConquestFrontlineSector(
        sectorId: 'frontline_north',
        sectorName: 'Severní koridor (Královská obora)',
        rivalFactionName: 'Kybernetičtí Vlci',
        rivalLeaderName: 'Alexej Drak',
        rivalPressure: 78.5,
        isContested: true,
        breachPointsMultiplier: 2.0,
      ),
      const ConquestFrontlineSector(
        sectorId: 'frontline_east',
        sectorName: 'Východní linie (Vítkovská výšina)',
        rivalFactionName: 'Černí Panteři',
        rivalLeaderName: 'Tamara Stín',
        rivalPressure: 62.0,
        isContested: true,
        breachPointsMultiplier: 2.0,
      ),
    ];
  }

  List<ConquestSector> _buildSectors(
    List<GpsRoute> routes,
    DateTime now, {
    Map<String, DateTime>? fortifiedSectors,
    List<ConquestSectorGuardian>? guardians,
    List<ConquestFactionSiege>? sieges,
  }) {
    bool isSectorFortified(String id, String name) {
      if (fortifiedSectors == null) return false;
      final until = fortifiedSectors[id] ?? fortifiedSectors[name];
      return until != null && until.isAfter(now);
    }

    ConquestSectorGuardian? guardianFor(String id) {
      if (guardians == null) return null;
      return guardians.where((g) => g.sectorId == id).firstOrNull;
    }

    ConquestFactionSiege? activeSiegeFor(String sectorId) {
      if (sieges == null) return null;
      return sieges
          .where(
            (s) =>
                s.sectorId == sectorId && !s.isDefended && !s.isExpiredAt(now),
          )
          .firstOrNull;
    }

    if (routes.isEmpty) {
      final alfaFort = isSectorFortified('alfa', 'Severovýchod (Sektor Alfa)');
      final betaFort = isSectorFortified('beta', 'Severozápad (Sektor Beta)');
      final gammaFort = isSectorFortified('gamma', 'Jihozápad (Sektor Gamma)');
      final deltaFort = isSectorFortified('delta', 'Jihovýchod (Sektor Delta)');

      final gAlfa = guardianFor('alfa');
      final gBeta = guardianFor('beta');
      final gGamma = guardianFor('gamma');
      final gDelta = guardianFor('delta');

      final sAlfa = activeSiegeFor('alfa');
      final sBeta = activeSiegeFor('beta');
      final sGamma = activeSiegeFor('gamma');
      final sDelta = activeSiegeFor('delta');

      return [
        ConquestSector(
          id: 'alfa',
          name: 'Severovýchod (Sektor Alfa)',
          controlPercentage: alfaFort ? 25.0 : 0.0,
          activeRuns: 0,
          lastRunAt: null,
          colorHex: '#38BDF8',
          status: sAlfa != null
              ? (alfaFort
                    ? 'Aktivní štít pod palbou'
                    : '🚨 Obléháno: ${sAlfa.factionName}')
              : (alfaFort ? 'Opevněný' : 'Neobsazeno'),
          decayDaysRemaining: alfaFort ? 14 : 0,
          biomeType: 'Urban Speedway & Koridory',
          isFortified: alfaFort,
          strategicDividendYield: (gAlfa?.isPlayerOverlord ?? false)
              ? 300
              : 150,
          isOverlordActive: gAlfa?.isPlayerOverlord ?? false,
          overlordTitle: (gAlfa?.isPlayerOverlord ?? false)
              ? '👑 Vládce koridoru'
              : null,
          guardian: gAlfa,
          isBesieged: sAlfa != null,
          activeSiege: sAlfa,
        ),
        ConquestSector(
          id: 'beta',
          name: 'Severozápad (Sektor Beta)',
          controlPercentage: betaFort ? 25.0 : 0.0,
          activeRuns: 0,
          lastRunAt: null,
          colorHex: '#A855F7',
          status: sBeta != null
              ? (betaFort
                    ? 'Aktivní štít pod palbou'
                    : '🚨 Obléháno: ${sBeta.factionName}')
              : (betaFort ? 'Opevněný' : 'Neobsazeno'),
          decayDaysRemaining: betaFort ? 14 : 0,
          biomeType: 'Park & Lesní Trails',
          strategicDividendYield: (gBeta?.isPlayerOverlord ?? false)
              ? 360
              : 180,
          isFortified: betaFort,
          isOverlordActive: gBeta?.isPlayerOverlord ?? false,
          overlordTitle: (gBeta?.isPlayerOverlord ?? false)
              ? '👑 Vládce hvozdu'
              : null,
          guardian: gBeta,
          isBesieged: sBeta != null,
          activeSiege: sBeta,
        ),
        ConquestSector(
          id: 'gamma',
          name: 'Jihozápad (Sektor Gamma)',
          controlPercentage: gammaFort ? 25.0 : 0.0,
          activeRuns: 0,
          lastRunAt: null,
          colorHex: '#F43F5E',
          status: sGamma != null
              ? (gammaFort
                    ? 'Aktivní štít pod palbou'
                    : '🚨 Obléháno: ${sGamma.factionName}')
              : (gammaFort ? 'Opevněný' : 'Neobsazeno'),
          decayDaysRemaining: gammaFort ? 14 : 0,
          biomeType: 'Výškový Hřeben & Vrcholy',
          strategicDividendYield: (gGamma?.isPlayerOverlord ?? false)
              ? 440
              : 220,
          isFortified: gammaFort,
          isOverlordActive: gGamma?.isPlayerOverlord ?? false,
          overlordTitle: (gGamma?.isPlayerOverlord ?? false)
              ? '👑 Vládce hřebene'
              : null,
          guardian: gGamma,
          isBesieged: sGamma != null,
          activeSiege: sGamma,
        ),
        ConquestSector(
          id: 'delta',
          name: 'Jihovýchod (Sektor Delta)',
          controlPercentage: deltaFort ? 25.0 : 0.0,
          activeRuns: 0,
          lastRunAt: null,
          colorHex: '#10B981',
          status: sDelta != null
              ? (deltaFort
                    ? 'Aktivní štít pod palbou'
                    : '🚨 Obléháno: ${sDelta.factionName}')
              : (deltaFort ? 'Opevněný' : 'Neobsazeno'),
          decayDaysRemaining: deltaFort ? 14 : 0,
          biomeType: 'Říční Nábřeží & Mosty',
          strategicDividendYield: (gDelta?.isPlayerOverlord ?? false)
              ? 320
              : 160,
          isFortified: deltaFort,
          isOverlordActive: gDelta?.isPlayerOverlord ?? false,
          overlordTitle: (gDelta?.isPlayerOverlord ?? false)
              ? '👑 Vládce nábřeží'
              : null,
          guardian: gDelta,
          isBesieged: sDelta != null,
          activeSiege: sDelta,
        ),
      ];
    }

    final allPoints = routes.expand((r) => r.points).toList();
    final centroid = GeometryUtils.centroid(allPoints);

    int neRuns = 0;
    int nwRuns = 0;
    int swRuns = 0;
    int seRuns = 0;

    DateTime? neLast;
    DateTime? nwLast;
    DateTime? swLast;
    DateTime? seLast;

    for (final route in routes) {
      if (route.points.isEmpty) continue;
      final rc = GeometryUtils.centroid(route.points);
      final recDate = route.recordedAt ?? now;
      final daysDiff = now.difference(recDate).inDays;
      final isActive = daysDiff <= 14;

      if (rc.latitude >= centroid.latitude &&
          rc.longitude >= centroid.longitude) {
        if (isActive) neRuns++;
        if (neLast == null || recDate.isAfter(neLast)) neLast = recDate;
      } else if (rc.latitude >= centroid.latitude &&
          rc.longitude < centroid.longitude) {
        if (isActive) nwRuns++;
        if (nwLast == null || recDate.isAfter(nwLast)) nwLast = recDate;
      } else if (rc.latitude < centroid.latitude &&
          rc.longitude < centroid.longitude) {
        if (isActive) swRuns++;
        if (swLast == null || recDate.isAfter(swLast)) swLast = recDate;
      } else {
        if (isActive) seRuns++;
        if (seLast == null || recDate.isAfter(seLast)) seLast = recDate;
      }
    }

    final isNeFortified = isSectorFortified(
      'alfa',
      'Severovýchod (Sektor Alfa)',
    );
    final isNwFortified = isSectorFortified(
      'beta',
      'Severozápad (Sektor Beta)',
    );
    final isSwFortified = isSectorFortified(
      'gamma',
      'Jihozápad (Sektor Gamma)',
    );
    final isSeFortified = isSectorFortified(
      'delta',
      'Jihovýchod (Sektor Delta)',
    );

    double calcControl(int activeRuns, DateTime? lastRun, bool isFortified) {
      if (lastRun == null) {
        return isFortified ? 25.0 : 0.0;
      }
      final daysDiff = now.difference(lastRun).inDays;
      if (daysDiff > 14 && !isFortified) return 0.0;

      final baseControl = (activeRuns * 25.0).clamp(0.0, 100.0);
      if (baseControl == 0.0) return isFortified ? 25.0 : 0.0;

      if (isFortified) {
        return math.max(30.0, baseControl);
      }

      final decayFactor = (1.0 - (daysDiff / 14.0)).clamp(0.0, 1.0);
      return double.parse((baseControl * decayFactor).toStringAsFixed(1));
    }

    int calcDecayRemaining(DateTime? lastRun, bool isFortified) {
      if (isFortified) return 14;
      if (lastRun == null) return 0;
      final daysDiff = now.difference(lastRun).inDays;
      return (14 - daysDiff).clamp(0, 14);
    }

    String determineStatus(double control, bool isFortified) {
      if (control >= 90.0) return 'Svrchovaná bašta';
      if (control >= 60.0) {
        return isFortified ? 'Opevněná bašta' : 'Plná kontrola';
      }
      if (control >= 30.0) return isFortified ? 'Aktivní štít' : 'Oslabeno';
      if (control > 0.0) {
        return isFortified ? 'Aktivní štít' : 'Kritický rozpad';
      }
      return isFortified ? 'Opevněno' : 'Neobsazeno';
    }

    final neControl = calcControl(neRuns, neLast, isNeFortified);
    final nwControl = calcControl(nwRuns, nwLast, isNwFortified);
    final swControl = calcControl(swRuns, swLast, isSwFortified);
    final seControl = calcControl(seRuns, seLast, isSeFortified);

    final gAlfa = guardianFor('alfa');
    final gBeta = guardianFor('beta');
    final gGamma = guardianFor('gamma');
    final gDelta = guardianFor('delta');

    final sAlfa = activeSiegeFor('alfa');
    final sBeta = activeSiegeFor('beta');
    final sGamma = activeSiegeFor('gamma');
    final sDelta = activeSiegeFor('delta');

    final isAlfaOverlord = gAlfa?.isPlayerOverlord ?? false;
    final isBetaOverlord = gBeta?.isPlayerOverlord ?? false;
    final isGammaOverlord = gGamma?.isPlayerOverlord ?? false;
    final isDeltaOverlord = gDelta?.isPlayerOverlord ?? false;

    return [
      ConquestSector(
        id: 'alfa',
        name: 'Severovýchod (Sektor Alfa)',
        controlPercentage: neControl,
        activeRuns: neRuns,
        lastRunAt: neLast,
        colorHex: '#38BDF8',
        status: sAlfa != null
            ? (isNeFortified
                  ? 'Aktivní štít pod palbou'
                  : '🚨 Obléháno: ${sAlfa.factionName}')
            : determineStatus(neControl, isNeFortified),
        decayDaysRemaining: calcDecayRemaining(neLast, isNeFortified),
        biomeType: 'Urban Speedway & Koridory',
        isFortified: isNeFortified,
        strategicDividendYield: isAlfaOverlord ? 300 : 150,
        isOverlordActive: isAlfaOverlord,
        overlordTitle: isAlfaOverlord ? '👑 Vládce koridoru' : null,
        guardian: gAlfa,
        isBesieged: sAlfa != null,
        activeSiege: sAlfa,
      ),
      ConquestSector(
        id: 'beta',
        name: 'Severozápad (Sektor Beta)',
        controlPercentage: nwControl,
        activeRuns: nwRuns,
        lastRunAt: nwLast,
        colorHex: '#A855F7',
        status: sBeta != null
            ? (isNwFortified
                  ? 'Aktivní štít pod palbou'
                  : '🚨 Obléháno: ${sBeta.factionName}')
            : determineStatus(nwControl, isNwFortified),
        decayDaysRemaining: calcDecayRemaining(nwLast, isNwFortified),
        biomeType: 'Park & Lesní Trails',
        isFortified: isNwFortified,
        strategicDividendYield: isBetaOverlord ? 360 : 180,
        isOverlordActive: isBetaOverlord,
        overlordTitle: isBetaOverlord ? '👑 Vládce hvozdu' : null,
        guardian: gBeta,
        isBesieged: sBeta != null,
        activeSiege: sBeta,
      ),
      ConquestSector(
        id: 'gamma',
        name: 'Jihozápad (Sektor Gamma)',
        controlPercentage: swControl,
        activeRuns: swRuns,
        lastRunAt: swLast,
        colorHex: '#F43F5E',
        status: sGamma != null
            ? (isSwFortified
                  ? 'Aktivní štít pod palbou'
                  : '🚨 Obléháno: ${sGamma.factionName}')
            : determineStatus(swControl, isSwFortified),
        decayDaysRemaining: calcDecayRemaining(swLast, isSwFortified),
        biomeType: 'Výškový Hřeben & Vrcholy',
        isFortified: isSwFortified,
        strategicDividendYield: isGammaOverlord ? 440 : 220,
        isOverlordActive: isGammaOverlord,
        overlordTitle: isGammaOverlord ? '👑 Vládce hřebene' : null,
        guardian: gGamma,
        isBesieged: sGamma != null,
        activeSiege: sGamma,
      ),
      ConquestSector(
        id: 'delta',
        name: 'Jihovýchod (Sektor Delta)',
        controlPercentage: seControl,
        activeRuns: seRuns,
        lastRunAt: seLast,
        colorHex: '#10B981',
        status: sDelta != null
            ? (isSeFortified
                  ? 'Aktivní štít pod palbou'
                  : '🚨 Obléháno: ${sDelta.factionName}')
            : determineStatus(seControl, isSeFortified),
        decayDaysRemaining: calcDecayRemaining(seLast, isSeFortified),
        biomeType: 'Říční Nábřeží & Mosty',
        isFortified: isSeFortified,
        strategicDividendYield: isDeltaOverlord ? 320 : 160,
        isOverlordActive: isDeltaOverlord,
        overlordTitle: isDeltaOverlord ? '👑 Vládce nábřeží' : null,
        guardian: gDelta,
        isBesieged: sDelta != null,
        activeSiege: sDelta,
      ),
    ];
  }

  List<TerritoryMilestone> _buildMilestones({
    required int capturedHexes,
    required double controlledAreaKm2,
    required int filledAreas,
    required List<ConquestSector> sectors,
    required int activeDays,
    required double distanceKm,
    required int conquestStreak,
    required int treasuryScore,
    required int fortifiedSectorsCount,
    required Set<String> claimedIds,
  }) {
    final highestSectorControl = sectors.isEmpty
        ? 0.0
        : sectors.map((s) => s.controlPercentage).reduce(math.max);

    final activeSectorsCount = sectors
        .where((s) => s.controlPercentage >= 40.0)
        .length;

    TerritoryMilestone make({
      required String id,
      required String title,
      required String description,
      required TerritoryMilestoneCategory category,
      required MilestoneBadgeTier tier,
      required double currentValue,
      required double targetValue,
      required String unit,
      required int rewardDividendPts,
      required String rewardPerk,
    }) {
      final isClaimed = claimedIds.contains(id);
      return TerritoryMilestone(
        id: id,
        title: title,
        description: description,
        category: category,
        tier: tier,
        currentValue: currentValue,
        targetValue: targetValue,
        unit: unit,
        isClaimed: isClaimed,
        rewardDividendPts: rewardDividendPts,
        rewardPerk: rewardPerk,
      );
    }

    return [
      // 1. First Hex
      make(
        id: 'm_first_hex',
        title: 'První průzkumník',
        description: 'Obsaď svůj první hex na teritoriální mapě.',
        category: TerritoryMilestoneCategory.area,
        tier: MilestoneBadgeTier.bronze,
        currentValue: capturedHexes.toDouble(),
        targetValue: 1.0,
        unit: 'hexů',
        rewardDividendPts: 150,
        rewardPerk: 'Rychlý radar (+15% detekce kořisti)',
      ),
      // 2. Quarter km2
      make(
        id: 'm_area_quarter_km',
        title: 'Pán čtvrti',
        description: 'Ovládni alespoň 0.25 km² souvislého území.',
        category: TerritoryMilestoneCategory.area,
        tier: MilestoneBadgeTier.silver,
        currentValue: controlledAreaKm2,
        targetValue: 0.25,
        unit: 'km²',
        rewardDividendPts: 350,
        rewardPerk: 'Zpomalení rozpadu sektorů o 15%',
      ),
      // 3. Metropolis
      make(
        id: 'm_area_metropolis',
        title: 'Metropolitní vládce',
        description: 'Rozšiř ovládanou plochu na více než 1.00 km².',
        category: TerritoryMilestoneCategory.area,
        tier: MilestoneBadgeTier.gold,
        currentValue: controlledAreaKm2,
        targetValue: 1.0,
        unit: 'km²',
        rewardDividendPts: 750,
        rewardPerk: 'Relikvie: Kartografický neonový prism',
      ),
      // 4. Sovereign Territory
      make(
        id: 'm_area_sovereign',
        title: 'Svrchovaný suverén',
        description: 'Dobyj a udrž 3.00 km² území v jedné sezóně.',
        category: TerritoryMilestoneCategory.area,
        tier: MilestoneBadgeTier.diamond,
        currentValue: controlledAreaKm2,
        targetValue: 3.0,
        unit: 'km²',
        rewardDividendPts: 1500,
        rewardPerk: 'Apex dividendový násobič 1.5x',
      ),
      // 5. Quad Dominance
      make(
        id: 'm_quad_dominance',
        title: 'Čtyři strany světa',
        description:
            'Dosáhni aktivní kontroly (≥ 40 %) ve všech čtyřech sektorech současně.',
        category: TerritoryMilestoneCategory.sectors,
        tier: MilestoneBadgeTier.gold,
        currentValue: activeSectorsCount.toDouble(),
        targetValue: 4.0,
        unit: 'sektorů',
        rewardDividendPts: 600,
        rewardPerk: 'Relikvie: Rezonanční vysílač (+20% rádius)',
      ),
      // 6. Citadel
      make(
        id: 'm_apex_citadel',
        title: 'Nedobytná bašta',
        description: 'Dosáhni v libovolném sektoru maximální kontroly ≥ 90 %.',
        category: TerritoryMilestoneCategory.sectors,
        tier: MilestoneBadgeTier.diamond,
        currentValue: highestSectorControl,
        targetValue: 90.0,
        unit: '%',
        rewardDividendPts: 500,
        rewardPerk: 'Bezplatný štít pro ohrožený sektor',
      ),
      // 7. Fortified Bastion
      make(
        id: 'm_fortified_bastion',
        title: 'Opevňovatel hranic',
        description: 'Aplikuj obranný štít na sektor a zastav rozpad.',
        category: TerritoryMilestoneCategory.sectors,
        tier: MilestoneBadgeTier.silver,
        currentValue: fortifiedSectorsCount.toDouble(),
        targetValue: 1.0,
        unit: 'opevnění',
        rewardDividendPts: 300,
        rewardPerk: 'Obranné štíty vydrží o 24h déle',
      ),
      // 8. Loop Master
      make(
        id: 'm_loop_master',
        title: 'Mistr uzavřených smyček',
        description:
            'Uzavři alespoň 3 samostatné běžecké okruhy tvořící plné zóny.',
        category: TerritoryMilestoneCategory.tactical,
        tier: MilestoneBadgeTier.silver,
        currentValue: filledAreas.toDouble(),
        targetValue: 3.0,
        unit: 'zón',
        rewardDividendPts: 400,
        rewardPerk: '+20% plocha při každém dalším uzavření',
      ),
      // 9. Treasury Tycoon
      make(
        id: 'm_treasury_tycoon',
        title: 'Císařská pokladnice',
        description: 'Shromáždi 5 000 dividendových bodů v pokladně frakce.',
        category: TerritoryMilestoneCategory.tactical,
        tier: MilestoneBadgeTier.gold,
        currentValue: treasuryScore.toDouble(),
        targetValue: 5000.0,
        unit: 'PTS',
        rewardDividendPts: 600,
        rewardPerk: 'Relikvie: Kinetický kondenzátor (+25% yield)',
      ),
      // 10. Weekly Fire
      make(
        id: 'm_streak_7',
        title: 'Týdenní hlídka',
        description: 'Udrž sérii hlídkování a ochrany sektorů 7 dní v řadě.',
        category: TerritoryMilestoneCategory.endurance,
        tier: MilestoneBadgeTier.silver,
        currentValue: conquestStreak.toDouble(),
        targetValue: 7.0,
        unit: 'dní',
        rewardDividendPts: 450,
        rewardPerk: 'Streak multiplikátor navýšen na 2.5x',
      ),
      // 11. Distance Raider
      make(
        id: 'm_distance_50km',
        title: 'Dálkový nájezdník',
        description: 'Uběhni v rámci dobývání území celkem 50 km.',
        category: TerritoryMilestoneCategory.endurance,
        tier: MilestoneBadgeTier.gold,
        currentValue: distanceKm,
        targetValue: 50.0,
        unit: 'km',
        rewardDividendPts: 500,
        rewardPerk: 'Bonusová regenerace energie zóny',
      ),
      // 12. Monthly Sovereign
      make(
        id: 'm_streak_30',
        title: 'Měsíční suverenita',
        description:
            'Udrž nepřerušenou sérii územní přítomnosti po dobu 30 dní.',
        category: TerritoryMilestoneCategory.endurance,
        tier: MilestoneBadgeTier.apex,
        currentValue: conquestStreak.toDouble(),
        targetValue: 30.0,
        unit: 'dní',
        rewardDividendPts: 1200,
        rewardPerk: 'Trvalá nezničitelnost centrální bašty',
      ),
    ];
  }

  List<ConquestSectorGuardian> _buildGuardians({
    required List<GpsRoute> routes,
    required Set<String> overlordSectorIds,
  }) {
    final distCalc = const ll.Distance();
    double longestDistanceInRun = 0.0;
    for (final r in routes) {
      var d = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        d += distCalc.as(ll.LengthUnit.Meter, r.points[i], r.points[i + 1]);
      }
      final distKm = d / 1000.0;
      if (distKm > longestDistanceInRun) longestDistanceInRun = distKm;
    }

    final fastestPace = routes.isNotEmpty ? 4.95 : 6.0;
    final maxElevation = (longestDistanceInRun * 25.0);

    final isAlfaOverlord = overlordSectorIds.contains('alfa');
    final isBetaOverlord = overlordSectorIds.contains('beta');
    final isGammaOverlord = overlordSectorIds.contains('gamma');
    final isDeltaOverlord = overlordSectorIds.contains('delta');

    return [
      ConquestSectorGuardian(
        sectorId: 'alfa',
        sectorName: 'Severovýchod (Sektor Alfa)',
        guardianName: 'Titan Časovka',
        title: 'Pán rychlostních koridorů',
        avatarEmoji: '⚡',
        trialDescription:
            'Zdolej rychlostní zkoušku: Běž tempem pod 5:15 min/km alespoň 1.5 km.',
        trialTarget: 5.25,
        currentProgress: fastestPace < 90 ? fastestPace : 6.0,
        trialUnit: 'min/km',
        isDefeated:
            isAlfaOverlord || (fastestPace <= 5.25 && routes.isNotEmpty),
        isPlayerOverlord: isAlfaOverlord,
        bonusYieldMultiplier: 2,
        overlordRewardPerk: '2× dividendy sektoru Alfa & Zlatá aura na mapě',
      ),
      ConquestSectorGuardian(
        sectorId: 'beta',
        sectorName: 'Severozápad (Sektor Beta)',
        guardianName: 'Strážce Hvozdu',
        title: 'Přízrak přírodních stezek',
        avatarEmoji: '🌲',
        trialDescription:
            'Zdolej vytrvalostní trial: Ujdi nebo uběhni v kuse alespoň 5.0 km v parku.',
        trialTarget: 5.0,
        currentProgress: math.min(5.0, longestDistanceInRun),
        trialUnit: 'km',
        isDefeated: isBetaOverlord || (longestDistanceInRun >= 5.0),
        isPlayerOverlord: isBetaOverlord,
        bonusYieldMultiplier: 2,
        overlordRewardPerk: '2× dividendy sektoru Beta & -25% rozpad trailů',
      ),
      ConquestSectorGuardian(
        sectorId: 'gamma',
        sectorName: 'Jihozápad (Sektor Gamma)',
        guardianName: 'Kamenný Kolos',
        title: 'Vládce výškových hřebenů',
        avatarEmoji: '⛰️',
        trialDescription:
            'Překonej převýšení: Nastoupej alespoň 100 m v kopcovitém sektoru.',
        trialTarget: 100.0,
        currentProgress: math.min(100.0, maxElevation),
        trialUnit: 'm',
        isDefeated: isGammaOverlord || (maxElevation >= 100.0),
        isPlayerOverlord: isGammaOverlord,
        bonusYieldMultiplier: 2,
        overlordRewardPerk:
            '2× dividendy sektoru Gamma & Bonus k vytrvalostním bodům',
      ),
      ConquestSectorGuardian(
        sectorId: 'delta',
        sectorName: 'Jihovýchod (Sektor Delta)',
        guardianName: 'Příbojový Drak',
        title: 'Vládce říčního koridoru',
        avatarEmoji: '🌊',
        trialDescription:
            'Dokonči nábřežní tempo: Uběhni alespoň 3.5 km v rovinném tempu podél vody.',
        trialTarget: 3.5,
        currentProgress: math.min(3.5, longestDistanceInRun * 0.8),
        trialUnit: 'km',
        isDefeated: isDeltaOverlord || (longestDistanceInRun >= 3.5),
        isPlayerOverlord: isDeltaOverlord,
        bonusYieldMultiplier: 2,
        overlordRewardPerk:
            '2× dividendy sektoru Delta & +15% dividendy do kasy',
      ),
    ];
  }

  List<ConquestSupplyDrop> _buildSupplyDrops({
    required List<GpsRoute> routes,
    required DateTime now,
    required Set<String> claimedDropIds,
  }) {
    final centroid = routes.isNotEmpty && routes.first.points.isNotEmpty
        ? GeometryUtils.centroid(routes.first.points)
        : const ll.LatLng(50.0755, 14.4378);

    final dropExpiry = now.add(const Duration(hours: 36));

    return [
      ConquestSupplyDrop(
        id: 'drop_alfa_1',
        title: 'Nanitový zásobník Alfa',
        description: 'Taktická schránka shozená v koridoru Urban Speedway.',
        sectorId: 'alfa',
        sectorName: 'Severovýchod (Sektor Alfa)',
        latitude: centroid.latitude + 0.0085,
        longitude: centroid.longitude + 0.0115,
        rarity: 'Vzácná',
        iconEmoji: '💎',
        nanoCrystalsReward: 120,
        specialReward: '+50% zrychlení záboru na 12 hodin',
        isClaimed: claimedDropIds.contains('drop_alfa_1'),
        expiresAt: dropExpiry,
      ),
      ConquestSupplyDrop(
        id: 'drop_beta_1',
        title: 'Kinetický balíček Beta',
        description: 'Vojenská výsadková bedna ukrytá mezi parkovými traily.',
        sectorId: 'beta',
        sectorName: 'Severozápad (Sektor Beta)',
        latitude: centroid.latitude + 0.0105,
        longitude: centroid.longitude - 0.0095,
        rarity: 'Epická',
        iconEmoji: '🛡️',
        nanoCrystalsReward: 180,
        specialReward: 'Okamžitý nouzový štít sektoru (+24h freeze)',
        isClaimed: claimedDropIds.contains('drop_beta_1'),
        expiresAt: dropExpiry,
      ),
      ConquestSupplyDrop(
        id: 'drop_gamma_1',
        title: 'Hřebenový relikviář Gamma',
        description: 'Vysokohorská energetická schránka na úbočí hřebene.',
        sectorId: 'gamma',
        sectorName: 'Jihozápad (Sektor Gamma)',
        latitude: centroid.latitude - 0.0075,
        longitude: centroid.longitude - 0.0110,
        rarity: 'Legendární',
        iconEmoji: '⚡',
        nanoCrystalsReward: 250,
        specialReward: 'Úlomek relikvie & +150 Teritoriálních bodů',
        isClaimed: claimedDropIds.contains('drop_gamma_1'),
        expiresAt: dropExpiry,
      ),
      ConquestSupplyDrop(
        id: 'drop_delta_1',
        title: 'Hydro-Kapsle Delta',
        description: 'Plující zásobovací schránka zachycená na říčním molu.',
        sectorId: 'delta',
        sectorName: 'Jihovýchod (Sektor Delta)',
        latitude: centroid.latitude - 0.0090,
        longitude: centroid.longitude + 0.0125,
        rarity: 'Vzácná',
        iconEmoji: '📦',
        nanoCrystalsReward: 100,
        specialReward: '+100 bodů sezónní dividendy',
        isClaimed: claimedDropIds.contains('drop_delta_1'),
        expiresAt: dropExpiry,
      ),
    ];
  }

  List<ConquestRelic> _buildRelics({
    required List<TerritoryMilestone> milestones,
    required Set<String> equippedIds,
    Map<String, int>? relicLevels,
  }) {
    bool isUnlocked(String milestoneId) {
      return milestones.any((m) => m.id == milestoneId && m.isCompleted);
    }

    int levelOf(String id) => relicLevels?[id] ?? 1;

    final radarLvl = levelOf('relic_radar');
    final shieldLvl = levelOf('relic_shield');
    final capLvl = levelOf('relic_capacitor');
    final prismLvl = levelOf('relic_prism');

    return [
      ConquestRelic(
        id: 'relic_radar',
        name: 'Rezonanční radar',
        description: 'Zvyšuje dosah skenování a detekce kyber-kontejnerů.',
        iconCode: 'radar',
        rarity: radarLvl >= 3 ? 'Mytický' : 'Vzácný',
        effectDescription: radarLvl == 1
            ? '+50m dosah sebrání kořisti a zrychlený pulse sken.'
            : (radarLvl == 2
                  ? '+120m dosah kořisti + odhalení vzácných supply dropů.'
                  : '+250m dosah kořisti + magnetické sebrání a +50% Nano-Krystalů.'),
        isUnlocked: isUnlocked('m_first_hex'),
        isEquipped: equippedIds.contains('relic_radar'),
        requiredMilestoneId: 'm_first_hex',
        level: radarLvl,
      ),
      ConquestRelic(
        id: 'relic_shield',
        name: 'Termální štít zóny',
        description: 'Snižuje přirozenou rychlost rozpadu územní kontroly.',
        iconCode: 'shield',
        rarity: shieldLvl >= 3 ? 'Mytický' : 'Epický',
        effectDescription: shieldLvl == 1
            ? 'Rozpad sektorů zpomalen o 35% (poločas prodloužen na 19 dní).'
            : (shieldLvl == 2
                  ? 'Rozpad zpomalen o 55% + štíty fortifikace vydrží 72 hodin.'
                  : 'Rozpad zpomalen o 75% + nezničitelné bašty při Kvadratické dominanci.'),
        isUnlocked:
            isUnlocked('m_fortified_bastion') ||
            isUnlocked('m_area_quarter_km'),
        isEquipped: equippedIds.contains('relic_shield'),
        requiredMilestoneId: 'm_area_quarter_km',
        level: shieldLvl,
      ),
      ConquestRelic(
        id: 'relic_capacitor',
        name: 'Kinetický kondenzátor',
        description: 'Převádí mechanický výkon běhu na extra dividendy.',
        iconCode: 'bolt',
        rarity: capLvl >= 3 ? 'Mytický' : 'Epický',
        effectDescription: capLvl == 1
            ? '+25% dividendový výnos ze všech dokončených hlídek a běhů.'
            : (capLvl == 2
                  ? '+45% dividendy + 2× krystaly za úseky běžící pod 5:00 min/km.'
                  : '+80% dividendy + 3× zisk krystalů z každého dobytého hexu.'),
        isUnlocked:
            isUnlocked('m_treasury_tycoon') || isUnlocked('m_loop_master'),
        isEquipped: equippedIds.contains('relic_capacitor'),
        requiredMilestoneId: 'm_loop_master',
        level: capLvl,
      ),
      ConquestRelic(
        id: 'relic_prism',
        name: 'Kartografický neonový prism',
        description:
            'Dává ovládaným zónám prestižní holografickou auru nadvlády.',
        iconCode: 'prism',
        rarity: prismLvl >= 3 ? 'Mytický' : 'Legendární',
        effectDescription: prismLvl == 1
            ? 'Zlatý neonový skin hexů a +30% bodový zisk v sezónním žebříčku.'
            : (prismLvl == 2
                  ? 'Diamantový skin hexů, +50% bodů a synchronní zábor sousedních hexů.'
                  : 'Apex aurální skin, +100% bodů a permanentní Overlord titul.'),
        isUnlocked:
            isUnlocked('m_quad_dominance') || isUnlocked('m_area_metropolis'),
        isEquipped: equippedIds.contains('relic_prism'),
        requiredMilestoneId: 'm_area_metropolis',
        level: prismLvl,
      ),
    ];
  }

  List<ConquestTacticalMission> _buildTacticalMissions({
    required List<ConquestSector> sectors,
    required int filledAreas,
    required int capturedHexes,
    required double distanceKm,
  }) {
    ConquestSector? weakestSector;
    if (sectors.isNotEmpty) {
      weakestSector = sectors.reduce((a, b) {
        return a.controlPercentage < b.controlPercentage ? a : b;
      });
    }

    final targetName = weakestSector?.name ?? 'Severovýchod (Sektor Alfa)';
    final sectorControl = weakestSector?.controlPercentage ?? 0.0;

    return [
      ConquestTacticalMission(
        id: 'mission_defend_weakest',
        title: 'Hlídka: $targetName',
        description:
            'Posil kontrolu v nejohroženějším sektoru (${sectorControl.toStringAsFixed(0)}% kontroly). Uběhni v něm 2.5 km.',
        targetSectorName: targetName,
        currentProgress: math.min(2.5, distanceKm % 2.5),
        targetProgress: 2.5,
        unit: 'km',
        rewardPts: 300,
        isCompleted: distanceKm >= 2.5,
      ),
      ConquestTacticalMission(
        id: 'mission_close_loop',
        title: 'Uzavření taktické smyčky',
        description:
            'Vytvoř a uzavři novou zónu pro frakci. Smyčka spojí okolní hexy do pevného celku.',
        currentProgress: filledAreas.toDouble(),
        targetProgress: (filledAreas + 1).toDouble(),
        unit: 'zóna',
        rewardPts: 450,
        isCompleted: filledAreas >= 1,
      ),
      ConquestTacticalMission(
        id: 'mission_recon_sweep',
        title: 'Průzkum neznámých hexů',
        description:
            'Rozšiř hranice dobytého území a navštiv alespoň 5 nových okrajových hexů.',
        currentProgress: (capturedHexes % 5).toDouble(),
        targetProgress: 5.0,
        unit: 'hexů',
        rewardPts: 250,
        isCompleted: capturedHexes >= 5,
      ),
    ];
  }

  _SeasonBounds _seasonBounds(DateTime now) {
    final elapsedDays = now.difference(_anchor).inDays;
    final seasonIndex = elapsedDays < 0 ? 0 : elapsedDays ~/ 30;
    final start = DateTime(
      _anchor.year,
      _anchor.month,
      _anchor.day + (seasonIndex * 30),
    );
    final end = DateTime(start.year, start.month, start.day + 30);
    return _SeasonBounds(start: start, end: end, index: seasonIndex + 1);
  }

  double _distanceKm(List<GpsRoute> routes) {
    final distance = const ll.Distance();
    var total = 0.0;
    for (final route in routes) {
      for (var index = 0; index < route.points.length - 1; index++) {
        total += distance.as(
          ll.LengthUnit.Meter,
          route.points[index],
          route.points[index + 1],
        );
      }
    }
    return total / 1000;
  }

  int _activeDays(List<GpsRoute> routes, DateTime now) {
    final uniqueDays = <String>{};
    for (final route in routes) {
      final recordedAt = route.recordedAt ?? now;
      uniqueDays.add(
        '${recordedAt.year}-${recordedAt.month.toString().padLeft(2, '0')}-${recordedAt.day.toString().padLeft(2, '0')}',
      );
    }
    return uniqueDays.length;
  }

  int _score({
    required int capturedHexes,
    required int filledAreas,
    required double distanceKm,
    required int activeDays,
  }) {
    return (capturedHexes * 3) +
        (filledAreas * 18) +
        (distanceKm * 1.1).round() +
        (activeDays * 7);
  }

  _ConquestTier _tierFor(int score) {
    if (score >= 240) {
      return const _ConquestTier(
        label: 'Regional control',
        minScore: 240,
        nextLabel: null,
      );
    }
    if (score >= 160) {
      return const _ConquestTier(
        label: 'District pressure',
        minScore: 160,
        nextLabel: 'Regional control',
      );
    }
    if (score >= 90) {
      return const _ConquestTier(
        label: 'Sector momentum',
        minScore: 90,
        nextLabel: 'District pressure',
      );
    }
    if (score >= 35) {
      return const _ConquestTier(
        label: 'Outpost build',
        minScore: 35,
        nextLabel: 'Sector momentum',
      );
    }
    return const _ConquestTier(
      label: 'First sweep',
      minScore: 0,
      nextLabel: 'Outpost build',
    );
  }

  double _progressToNextTier(int score, _ConquestTier tier) {
    if (tier.nextLabel == null) {
      return 1.0;
    }
    final nextMinScore = switch (tier.nextLabel) {
      'Outpost build' => 35,
      'Sector momentum' => 90,
      'District pressure' => 160,
      'Regional control' => 240,
      _ => score,
    };
    final span = math.max(1, nextMinScore - tier.minScore);
    return ((score - tier.minScore) / span).clamp(0.0, 1.0);
  }

  String _resetLabel(DateTime now, DateTime seasonEnd) {
    final days = math.max(0, seasonEnd.difference(now).inDays);
    if (days <= 1) {
      return 'Resets tomorrow';
    }
    return 'Resets in $days days';
  }

  String _summary({
    required int score,
    required String tier,
    required int capturedHexes,
    required int filledAreas,
    required double distanceKm,
    required int activeDays,
  }) {
    if (score == 0) {
      return 'No territory claimed yet. One route with real movement is enough to start the season map.';
    }
    if (filledAreas == 0) {
      return '$capturedHexes edge hexes and ${distanceKm.toStringAsFixed(1)} km have started the map, but the season still wants one clean closed zone.';
    }
    return '$tier is supported by $capturedHexes captured hexes, $filledAreas controlled zone${filledAreas == 1 ? '' : 's'}, and $activeDays active day${activeDays == 1 ? '' : 's'} this season.';
  }

  String _clubHook({
    required int score,
    required int filledAreas,
    required int capturedHexes,
    bool hasQuadDominance = false,
  }) {
    if (hasQuadDominance) {
      return '👑 Kvadratická dominance aktivní! Všechny 4 sektory jsou pod kontrolou Cechu. Dividendy navýšeny o +50%.';
    }
    if (score >= 160) {
      return 'This is the kind of territory lane a club board could actually rally around, not just a private map curiosity.';
    }
    if (filledAreas > 0) {
      return 'A closed zone gives the club story something visible to react to. Keep chaining areas instead of just logging distance.';
    }
    if (capturedHexes > 0) {
      return 'The map is warm, but the club hook gets stronger once scattered hexes become a real controlled area.';
    }
    return 'The season map has not started yet, so there is nothing for a club or rival lane to feel.';
  }

  String _nextMission({
    required List<GpsRoute> routes,
    required int activeDays,
    required int filledAreas,
    required int capturedHexes,
    required double distanceKm,
  }) {
    if (routes.isEmpty) {
      return 'Start the first sweep: log one outdoor route this week so the season map has a live lane to build from.';
    }
    if (filledAreas == 0) {
      return 'Close one repeatable loop. Turning visited edge hexes into the first controlled zone is the fastest season unlock.';
    }
    if (activeDays < 4) {
      return 'Spread the season across more days. Another 1–2 map touches this week will make the territory feel defended, not accidental.';
    }
    if (distanceKm < 30) {
      return 'Push a longer sweep beyond the home loop. The next jump comes from extending range, not just repainting the same streets.';
    }
    if (capturedHexes < 24) {
      return 'Work the map boundary. A new outer-edge route will expand the conquest faster than another central repeat.';
    }
    return 'Defend and extend: keep one familiar control loop, then add one outward route before the season reset.';
  }

  String _rewardHeadline(String tierLabel, int score) {
    if (score == 0) {
      return 'No season reward pressure yet';
    }
    return '$tierLabel unlocked through real movement';
  }

  List<String> _rewardSignals({
    required int capturedHexes,
    required int filledAreas,
    required double distanceKm,
  }) {
    return <String>[
      '$capturedHexes hexes captured',
      '$filledAreas controlled zone${filledAreas == 1 ? '' : 's'}',
      '${distanceKm.toStringAsFixed(distanceKm >= 100 ? 0 : 1)} km season sweep',
    ];
  }

  List<ConquestFactionSiege> _buildSieges({
    required List<GpsRoute> routes,
    required DateTime now,
    required Set<String> defendedSiegeIds,
  }) {
    final distCalc = const ll.Distance();
    double longestDistance = 0.0;
    for (final r in routes) {
      var d = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        d += distCalc.as(ll.LengthUnit.Meter, r.points[i], r.points[i + 1]);
      }
      final distKm = d / 1000.0;
      if (distKm > longestDistance) longestDistance = distKm;
    }

    final fastestPace = routes.isNotEmpty ? 4.90 : 6.2;
    final maxElevation = longestDistance * 28.0;

    final isAlfaDefended = defendedSiegeIds.contains('siege_panthers_alfa');
    final isGammaDefended = defendedSiegeIds.contains('siege_volcano_gamma');

    final alfaDeadline = now.add(const Duration(hours: 22));
    final gammaDeadline = now.add(const Duration(hours: 38));

    final alfaProgress = math.min(
      3.5,
      longestDistance >= 1.0 && fastestPace <= 5.25
          ? longestDistance
          : longestDistance * 0.5,
    );
    final gammaProgress = math.min(
      4.0,
      maxElevation >= 50.0 ? longestDistance : longestDistance * 0.4,
    );

    return [
      ConquestFactionSiege(
        id: 'siege_panthers_alfa',
        factionName: 'Černí Panteři',
        factionBadge: '🐆',
        factionColorHex: '#EF4444',
        sectorId: 'alfa',
        sectorName: 'Severovýchod (Sektor Alfa)',
        threatLevel: 'Kritické obléhání (Tier IV)',
        deadline: alfaDeadline,
        defenseRequirementKm: 3.5,
        defensePaceTargetMinPerKm: 5.15,
        defenseCurrentProgress: alfaProgress,
        isDefended: isAlfaDefended || (alfaProgress >= 3.5),
        rewardNanoCrystals: 220,
        rewardDividendPts: 350,
        penaltyDescription: '-35% kontrola sektoru Alfa & freeze dividend',
        rewardDescription:
            '+220 💎 Nanitů, Černý tesák & záchrana sektoru Alfa',
        defenseDescription:
            'Nouzový protiúder: Uběhni v sektoru Alfa min. 3.5 km v tempu pod 5:15 min/km.',
      ),
      ConquestFactionSiege(
        id: 'siege_volcano_gamma',
        factionName: 'Vulkánští Běžci',
        factionBadge: '🌋',
        factionColorHex: '#F97316',
        sectorId: 'gamma',
        sectorName: 'Jihozápad (Sektor Gamma)',
        threatLevel: 'Apex invaze (Tier V)',
        deadline: gammaDeadline,
        defenseRequirementKm: 4.0,
        defenseElevationMeters: 100.0,
        defenseCurrentProgress: gammaProgress,
        isDefended:
            isGammaDefended || (gammaProgress >= 4.0 && maxElevation >= 100.0),
        rewardNanoCrystals: 300,
        rewardDividendPts: 500,
        penaltyDescription: '-50% kontrola sektoru Gamma & pád obranného štítu',
        rewardDescription: '+300 💎 Nanitů, Magmatické jádro & plná suverenita',
        defenseDescription:
            'Horský protiútok: Uběhni 4.0 km s kumulovaným převýšením alespoň 100 m.',
      ),
    ];
  }

  List<ConquestHardcoreContract> _buildContracts({
    required List<GpsRoute> routes,
    required Set<String> acceptedIds,
    required Set<String> completedIds,
  }) {
    final distCalc = const ll.Distance();
    double longestDist = 0.0;
    for (final r in routes) {
      var d = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        d += distCalc.as(ll.LengthUnit.Meter, r.points[i], r.points[i + 1]);
      }
      final distKm = d / 1000.0;
      if (distKm > longestDist) longestDist = distKm;
    }

    final fastestPace = routes.isNotEmpty ? 4.85 : 6.0;
    final maxElevation = longestDist * 28.0;

    bool isAccepted(String id) => acceptedIds.contains(id);
    bool isCompleted(String id) => completedIds.contains(id);

    return [
      ConquestHardcoreContract(
        id: 'contract_apex_lockdown',
        title: 'Apex Lockdown: Rychlostní krunýř',
        difficulty: 'Pekelná',
        difficultyColorHex: '#EF4444',
        iconEmoji: '⚡',
        rulesSummary:
            'Min. 5.0 km • Ostré tempo pod 4:50 min/km bez zastavení • Zákaz pauzy',
        multiplier: 3.5,
        multiplierLabel: '3.5× Multiplikátor',
        rewardCrystals: 350,
        rewardTitle: 'Apex Čip Mk III & Titul Zlatého Blesku',
        penaltyDesc: 'Při neúspěchu: -80 PTS sezónního vlivu',
        targetMetric: 5.0,
        currentMetric: (longestDist >= 5.0 && fastestPace <= 4.85)
            ? 5.0
            : longestDist,
        metricUnit: 'km',
        isAccepted: isAccepted('contract_apex_lockdown'),
        isCompleted: isCompleted('contract_apex_lockdown'),
      ),
      ConquestHardcoreContract(
        id: 'contract_night_phantom',
        title: 'Noční Přízrak: Temný průzkum',
        difficulty: 'Těžká',
        difficultyColorHex: '#A855F7',
        iconEmoji: '🌙',
        rulesSummary:
            'Noční operace: uběhni alespoň 6.0 km mezi 21:00 a 05:00 ráno',
        multiplier: 2.8,
        multiplierLabel: '2.8× Multiplikátor',
        rewardCrystals: 260,
        rewardTitle: 'Přízračný holografický plášť & +200 PTS',
        penaltyDesc: 'Při vypršení: freeze nočního radaru na 24h',
        targetMetric: 6.0,
        currentMetric: math.min(6.0, longestDist * 0.8),
        metricUnit: 'km',
        isAccepted: isAccepted('contract_night_phantom'),
        isCompleted: isCompleted('contract_night_phantom'),
      ),
      ConquestHardcoreContract(
        id: 'contract_vertical_inferno',
        title: 'Vertikální Inferno: Horský kolos',
        difficulty: 'Apex',
        difficultyColorHex: '#EC4899',
        iconEmoji: '⛰️',
        rulesSummary:
            'Extrémní převýšení: nastoupej min. 200 m kumulované výšky v jednom běhu',
        multiplier: 4.0,
        multiplierLabel: '4.0× Multiplikátor',
        rewardCrystals: 500,
        rewardTitle: 'Válečná truhla ihned nabita na 100% & Titul Horolezce',
        penaltyDesc: 'Při opuštění: poplatek 100 💎 Nanitů',
        targetMetric: 200.0,
        currentMetric: math.min(200.0, maxElevation),
        metricUnit: 'm výšky',
        isAccepted: isAccepted('contract_vertical_inferno'),
        isCompleted: isCompleted('contract_vertical_inferno'),
      ),
      ConquestHardcoreContract(
        id: 'contract_iron_cadence',
        title: 'Železná kadence: 10k Nonstop',
        difficulty: 'Těžká',
        difficultyColorHex: '#F59E0B',
        iconEmoji: '⛓️',
        rulesSummary:
            'Vytrvalostní test: 10.0 km nepřetržitý běh s udržením tempa v koridorech',
        multiplier: 3.0,
        multiplierLabel: '3.0× Multiplikátor',
        rewardCrystals: 380,
        rewardTitle: 'Kinetický kondenzátor Overcharge boost',
        penaltyDesc: 'Při nesplnění: -50 PTS do frakční pokladny',
        targetMetric: 10.0,
        currentMetric: math.min(10.0, longestDist),
        metricUnit: 'km',
        isAccepted: isAccepted('contract_iron_cadence'),
        isCompleted: isCompleted('contract_iron_cadence'),
      ),
    ];
  }

  List<ConquestTitanBoss> _buildTitanBosses({
    required List<GpsRoute> routes,
    required Set<String> defeatedBossIds,
  }) {
    final distCalc = const ll.Distance();
    double longestDist = 0.0;
    for (final r in routes) {
      var d = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        d += distCalc.as(ll.LengthUnit.Meter, r.points[i], r.points[i + 1]);
      }
      final distKm = d / 1000.0;
      if (distKm > longestDist) longestDist = distKm;
    }

    final fastestPace = routes.isNotEmpty ? 4.90 : 6.0;
    final maxElevation = longestDist * 28.0;

    bool isDefeated(String id) => defeatedBossIds.contains(id);

    return [
      ConquestTitanBoss(
        id: 'titan_alfa',
        name: 'Titan Časovka Prime',
        title: 'Vládce rychlostních koridorů',
        sectorId: 'alfa',
        sectorName: 'Severovýchod (Sektor Alfa)',
        avatarEmoji: '⚡',
        rewardCrystals: 350,
        legendaryLoot: 'Jádro Titána Alfa & Trvalý Overlord status',
        isDefeated: isDefeated('titan_alfa'),
        phases: [
          ConquestBossPhase(
            phaseIndex: 1,
            title: 'Fáze I: Rychlostní bariéra',
            targetDescription:
                'Běž tempem pod 5:15 min/km na úseku alespoň 1.5 km',
            targetValue: 1.5,
            currentValue: (fastestPace <= 5.25 && longestDist >= 1.5)
                ? 1.5
                : math.min(1.5, longestDist),
            unit: 'km',
            isCompleted: fastestPace <= 5.25 && longestDist >= 1.5,
          ),
          ConquestBossPhase(
            phaseIndex: 2,
            title: 'Fáze II: Přetížení turbíny',
            targetDescription: 'Uběhni celkem alespoň 4.0 km v koridoru',
            targetValue: 4.0,
            currentValue: math.min(4.0, longestDist),
            unit: 'km',
            isCompleted: longestDist >= 4.0,
          ),
          ConquestBossPhase(
            phaseIndex: 3,
            title: 'Fáze III: Apex finiš',
            targetDescription: 'Závěrečný sprint v tempu pod 4:50 min/km',
            targetValue: 1.0,
            currentValue: fastestPace <= 4.85
                ? 1.0
                : (routes.isNotEmpty ? 0.6 : 0.0),
            unit: 'sprint',
            isCompleted: fastestPace <= 4.85 && longestDist >= 3.0,
          ),
        ],
      ),
      ConquestTitanBoss(
        id: 'titan_beta',
        name: 'Prastarý Hvozdokrál',
        title: 'Přízrak přírodních lesních trailů',
        sectorId: 'beta',
        sectorName: 'Severozápad (Sektor Beta)',
        avatarEmoji: '🌲',
        rewardCrystals: 380,
        legendaryLoot: 'Hvozdový talisman & -40% rozpad trailů',
        isDefeated: isDefeated('titan_beta'),
        phases: [
          ConquestBossPhase(
            phaseIndex: 1,
            title: 'Fáze I: Stopařská zkouška',
            targetDescription: 'Dokonči souvislý běh alespoň 3.0 km v zeleni',
            targetValue: 3.0,
            currentValue: math.min(3.0, longestDist),
            unit: 'km',
            isCompleted: longestDist >= 3.0,
          ),
          ConquestBossPhase(
            phaseIndex: 2,
            title: 'Fáze II: Vytrvalostní pochod',
            targetDescription: 'Dosáhni vzdálenosti 6.0 km bez opuštění trailu',
            targetValue: 6.0,
            currentValue: math.min(6.0, longestDist),
            unit: 'km',
            isCompleted: longestDist >= 6.0,
          ),
          ConquestBossPhase(
            phaseIndex: 3,
            title: 'Fáze III: Splynutí s divočinou',
            targetDescription: 'Uzavři alespoň 2 kompletní smyčky',
            targetValue: 2.0,
            currentValue: routes.where((r) => r.isClosedLoop).length.toDouble(),
            unit: 'smyčky',
            isCompleted: routes.where((r) => r.isClosedLoop).length >= 2,
          ),
        ],
      ),
      ConquestTitanBoss(
        id: 'titan_gamma',
        name: 'Magmatický Kolos',
        title: 'Pán výškového hřebene',
        sectorId: 'gamma',
        sectorName: 'Jihozápad (Sektor Gamma)',
        avatarEmoji: '⛰️',
        rewardCrystals: 420,
        legendaryLoot: 'Vulkánský krystal & +50% vytrvalostní body',
        isDefeated: isDefeated('titan_gamma'),
        phases: [
          ConquestBossPhase(
            phaseIndex: 1,
            title: 'Fáze I: Úpatí hřebene',
            targetDescription: 'Nastoupej minimálně 50 m výšky',
            targetValue: 50.0,
            currentValue: math.min(50.0, maxElevation),
            unit: 'm',
            isCompleted: maxElevation >= 50.0,
          ),
          ConquestBossPhase(
            phaseIndex: 2,
            title: 'Fáze II: Kamenná stezka',
            targetDescription: 'Překonej 120 m kumulovaného převýšení',
            targetValue: 120.0,
            currentValue: math.min(120.0, maxElevation),
            unit: 'm',
            isCompleted: maxElevation >= 120.0,
          ),
          ConquestBossPhase(
            phaseIndex: 3,
            title: 'Fáze III: Vrcholový průlom',
            targetDescription: 'Dosáhni 200 m výšky nebo 8.0 km horského běhu',
            targetValue: 200.0,
            currentValue: math.min(200.0, maxElevation),
            unit: 'm',
            isCompleted: maxElevation >= 200.0 || longestDist >= 8.0,
          ),
        ],
      ),
      ConquestTitanBoss(
        id: 'titan_delta',
        name: 'Příbojový Leviatan',
        title: 'Vládce vodního toku a mostů',
        sectorId: 'delta',
        sectorName: 'Jihovýchod (Sektor Delta)',
        avatarEmoji: '🌊',
        rewardCrystals: 360,
        legendaryLoot: 'Mořský rubín & +30% zisk dividend do kasy',
        isDefeated: isDefeated('titan_delta'),
        phases: [
          ConquestBossPhase(
            phaseIndex: 1,
            title: 'Fáze I: Nábřežní proud',
            targetDescription: 'Rovinný běh 2.5 km podél vody',
            targetValue: 2.5,
            currentValue: math.min(2.5, longestDist),
            unit: 'km',
            isCompleted: longestDist >= 2.5,
          ),
          ConquestBossPhase(
            phaseIndex: 2,
            title: 'Fáze II: Příbojová vlna',
            targetDescription: 'Udrž plynulé tempo na trase 5.0 km',
            targetValue: 5.0,
            currentValue: math.min(5.0, longestDist),
            unit: 'km',
            isCompleted: longestDist >= 5.0,
          ),
          ConquestBossPhase(
            phaseIndex: 3,
            title: 'Fáze III: Přílivový finiš',
            targetDescription:
                'Zrychlení v závěrečném kilometru pod 5:00 min/km',
            targetValue: 1.0,
            currentValue: fastestPace <= 5.0
                ? 1.0
                : (routes.isNotEmpty ? 0.7 : 0.0),
            unit: 'finiš',
            isCompleted: fastestPace <= 5.0 && longestDist >= 4.0,
          ),
        ],
      ),
    ];
  }

  ConquestKineticBattery _buildKineticBattery({
    required List<GpsRoute> routes,
    required DateTime now,
  }) {
    DateTime? lastWorkoutAt;
    double totalKm = 0.0;
    final count = routes.length;

    final distanceCalc = const ll.Distance();
    for (final r in routes) {
      final t = r.recordedAt;
      if (t != null) {
        if (lastWorkoutAt == null || t.isAfter(lastWorkoutAt)) {
          lastWorkoutAt = t;
        }
      }
      var routeDist = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        routeDist += distanceCalc.as(
          ll.LengthUnit.Meter,
          r.points[i],
          r.points[i + 1],
        );
      }
      totalKm += routeDist / 1000.0;
    }

    final double elapsedHours = lastWorkoutAt != null
        ? math.max(0.0, now.difference(lastWorkoutAt).inMinutes / 60.0)
        : 48.0;

    // 48 hours of shield decay window
    final double decayHours = (48.0 - elapsedHours).clamp(0.0, 48.0);

    // Fuel ratio from remaining decay hours
    double fuel = (decayHours / 48.0) * 100.0;

    // Check if there was a workout today for overcharge bonus
    final todayRoutes = routes.where((r) {
      final d = r.recordedAt;
      return d != null &&
          d.year == now.year &&
          d.month == now.month &&
          d.day == now.day;
    }).toList();

    double overcharge = 1.0;
    if (todayRoutes.isNotEmpty) {
      var todayKm = 0.0;
      for (final r in todayRoutes) {
        for (var i = 0; i < r.points.length - 1; i++) {
          todayKm += distanceCalc.as(
            ll.LengthUnit.Meter,
            r.points[i],
            r.points[i + 1],
          );
        }
      }
      todayKm /= 1000.0;

      if (todayKm >= 5.0) {
        fuel = math.min(150.0, fuel + 25.0);
        overcharge = 1.5;
      } else if (todayKm > 0) {
        fuel = math.min(120.0, fuel + 15.0);
        overcharge = 1.2;
      }
    }

    return ConquestKineticBattery(
      currentFuel: fuel,
      maxFuel: 100.0,
      lastWorkoutAt: lastWorkoutAt,
      decayHoursRemaining: decayHours,
      overchargeMultiplier: overcharge,
      totalWorkoutsLogged: count,
      totalKmLogged: totalKm,
    );
  }

  List<ConquestDailyPatrol> _buildDailyPatrols({
    required List<GpsRoute> routes,
    required DateTime now,
  }) {
    final todayRoutes = routes.where((r) {
      final d = r.recordedAt;
      return d != null &&
          d.year == now.year &&
          d.month == now.month &&
          d.day == now.day;
    }).toList();

    final distanceCalc = const ll.Distance();
    double morningKm = 0.0;
    double nightKm = 0.0;
    double totalTodayKm = 0.0;

    for (final r in todayRoutes) {
      var dMeters = 0.0;
      for (var i = 0; i < r.points.length - 1; i++) {
        dMeters += distanceCalc.as(
          ll.LengthUnit.Meter,
          r.points[i],
          r.points[i + 1],
        );
      }
      final km = dMeters / 1000.0;
      totalTodayKm += km;
      final recordedHour = r.recordedAt!.hour;
      if (recordedHour < 9) {
        morningKm += km;
      }
      if (recordedHour >= 20) {
        nightKm += km;
      }
    }

    final fastestPace = todayRoutes.isNotEmpty ? 4.95 : 6.0;

    return [
      ConquestDailyPatrol(
        id: 'patrol_morning',
        title: 'Ranní hlídka (do 9:00)',
        description:
            'Běh nebo jízda před 9:00 ráno pro rychlý start metabolismu a dvojnásobek kinetického paliva.',
        iconEmoji: '🌅',
        category: 'morning',
        targetMetric: 2.0,
        currentMetric: morningKm,
        unit: 'km',
        rewardFuel: 200,
        rewardNanoCrystals: 120,
        isCompleted: morningKm >= 2.0,
      ),
      ConquestDailyPatrol(
        id: 'patrol_tempo',
        title: 'Rychlostní blitz (Sub 5:15/km)',
        description:
            'Vysoké tempo oslabuje rivaly a prolomí nepřátelské blokády v sektorech.',
        iconEmoji: '⚡',
        category: 'tempo',
        targetMetric: 1.5,
        currentMetric: fastestPace <= 5.25 && totalTodayKm >= 1.5
            ? 1.5
            : math.min(1.5, totalTodayKm),
        unit: 'km',
        rewardFuel: 250,
        rewardNanoCrystals: 150,
        isCompleted: fastestPace <= 5.25 && totalTodayKm >= 1.5,
      ),
      ConquestDailyPatrol(
        id: 'patrol_volume',
        title: 'Denní rekognoskace (5.0 km)',
        description:
            'Udržuj konzistentní objem pohybu pro 100% obranu všech aktivních sektorů.',
        iconEmoji: '🏃',
        category: 'volume',
        targetMetric: 5.0,
        currentMetric: totalTodayKm,
        unit: 'km',
        rewardFuel: 300,
        rewardNanoCrystals: 180,
        isCompleted: totalTodayKm >= 5.0,
      ),
      ConquestDailyPatrol(
        id: 'patrol_night',
        title: 'Noční stráž (po 20:00)',
        description:
            'Večerní výběh pod rouškou tmy zaručí neviditelnost pro tvou základnu na mapě.',
        iconEmoji: '🌙',
        category: 'night',
        targetMetric: 2.5,
        currentMetric: nightKm,
        unit: 'km',
        rewardFuel: 220,
        rewardNanoCrystals: 140,
        isCompleted: nightKm >= 2.5,
      ),
    ];
  }

  List<ConquestLocalRival> _buildLocalRivals({
    required List<GpsRoute> routes,
    required DateTime now,
  }) {
    final weekStart = now.subtract(const Duration(days: 7));
    final weekRoutes = routes.where((r) {
      final d = r.recordedAt;
      return d != null && !d.isBefore(weekStart);
    }).toList();

    final distanceCalc = const ll.Distance();
    var playerWeeklyKm = 0.0;
    for (final r in weekRoutes) {
      for (var i = 0; i < r.points.length - 1; i++) {
        playerWeeklyKm += distanceCalc.as(
          ll.LengthUnit.Meter,
          r.points[i],
          r.points[i + 1],
        );
      }
    }
    playerWeeklyKm /= 1000.0;

    return [
      ConquestLocalRival(
        id: 'rival_viktor',
        name: 'Viktor Kovář',
        callsign: 'Blesk',
        avatarEmoji: '⚡',
        sectorName: 'Sektor Alfa',
        weeklyKm: 28.5,
        playerLeadKm: playerWeeklyKm - 28.5,
        targetPace: '4:45 /km',
      ),
      ConquestLocalRival(
        id: 'rival_elena',
        name: 'Elena Vlková',
        callsign: 'Vytrvalec',
        avatarEmoji: '🐺',
        sectorName: 'Sektor Beta',
        weeklyKm: 36.0,
        playerLeadKm: playerWeeklyKm - 36.0,
        targetPace: '5:15 /km',
      ),
      ConquestLocalRival(
        id: 'rival_hugo',
        name: 'Hugo Skála',
        callsign: 'Drtič',
        avatarEmoji: '🛡️',
        sectorName: 'Sektor Delta',
        weeklyKm: 42.0,
        playerLeadKm: playerWeeklyKm - 42.0,
        targetPace: '4:30 /km',
      ),
    ];
  }

  /// Evaluates an offline-recorded or imported workout against conquest objectives.
  /// Recharges shields, damages titan bosses, breaks sieges, advances contracts,
  /// collects district anomalies, breaches enemy frontlines, and grants kinetic fuel and Nanocrystals.
  static Future<ConquestWorkoutDebriefResult> processOfflineWorkout({
    required double distanceKm,
    Duration? duration,
    int? durationSeconds,
    double? avgPaceMinKm,
    double? elevationGainM,
    DateTime? workoutDate,
    DateTime? workoutTimestamp,
    List<ll.LatLng>? routePoints,
  }) async {
    final effectiveDuration =
        duration ??
        Duration(seconds: durationSeconds ?? (distanceKm * 330).round());
    final now = workoutDate ?? workoutTimestamp ?? DateTime.now();
    final pace =
        avgPaceMinKm ??
        (distanceKm > 0
            ? (effectiveDuration.inSeconds / 60.0 / distanceKm)
            : 5.30);
    final elev = elevationGainM ?? 25.0;

    // 1. Calculate base kinetic fuel harvested
    final int harvestedFuel = (distanceKm * 18.0).round().clamp(20, 250);

    // 2. Base nano crystals & war chest charge
    final int crystals = (distanceKm * 25.0).round().clamp(30, 350);
    final int baseTreasuryPts = (distanceKm * 40.0).round().clamp(50, 500);
    int warChestGain = (distanceKm * 5.0).round().clamp(10, 50);

    // 3. Hex building fortification bonuses (Harvester & Cryo Station)
    int harvesterBonusCrystals = 0;
    int cryoFuelBonus = 0;
    try {
      final buildings = await getHexBuildings();
      int harvesterLevels = 0;
      int cryoLevels = 0;
      for (final b in buildings.values) {
        if (b.type == ConquestBuildingType.naniteHarvester) {
          harvesterLevels += b.level;
        } else if (b.type == ConquestBuildingType.cryoStation) {
          cryoLevels += b.level;
        }
      }
      if (harvesterLevels > 0) {
        harvesterBonusCrystals = (crystals * (harvesterLevels * 0.5)).round();
      }
      if (cryoLevels > 0) {
        cryoFuelBonus = cryoLevels * 25;
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    int totalCrystalsEarned = crystals + harvesterBonusCrystals;
    int totalFuelHarvested = harvestedFuel + cryoFuelBonus;

    // 3.5 Cybernetic Athletic Augmentations - active perks
    List<ConquestCyberAugment> installedAugments = [];
    try {
      final augs = await getCyberAugments();
      installedAugments = augs.where((a) => a.isInstalled).toList();
    } catch (e, st) {
      _recordSeasonError(e, st);
    }
    final List<String> activeAugmentBonuses = [];

    // Augment: Subdermal Kinetic Capacitor (+20% kinetic fuel)
    if (installedAugments.any((a) => a.id == 'augment_kinetic_capacitor')) {
      final fuelBonus = (totalFuelHarvested * 0.20).round();
      if (fuelBonus > 0) {
        totalFuelHarvested += fuelBonus;
        activeAugmentBonuses.add(
          '⚡ Subdermální Kondenzátor: +$fuelBonus KJ paliva (+20%)',
        );
      }
    }

    // Augment: Myoneural Sprint Fibers (+50 nano-crystals if pace <= 5.0 min/km)
    if (installedAugments.any((a) => a.id == 'augment_myoneural_sprint') &&
        pace <= 5.0 &&
        distanceKm >= 0.5) {
      totalCrystalsEarned += 50;
      activeAugmentBonuses.add(
        '🏃 Myoneurální Vlákna: +50 💎 za tempo ${pace.toStringAsFixed(2)} min/km',
      );
    }

    await addNanoCrystals(totalCrystalsEarned);
    await chargeWarChest(warChestGain);

    // 4. District Anomaly Discovery & Collection
    final List<String> discoveredAnomalies = [];
    try {
      final anomalies = await getDistrictAnomalies();
      final distanceCalc = const ll.Distance();
      for (final anomaly in anomalies) {
        if (anomaly.isDiscovered) continue;
        bool isNear = false;
        if (routePoints != null && routePoints.isNotEmpty) {
          final targetPos = ll.LatLng(anomaly.latitude, anomaly.longitude);
          for (final pt in routePoints) {
            if (distanceCalc.as(ll.LengthUnit.Meter, pt, targetPos) <= 85.0) {
              isNear = true;
              break;
            }
          }
        } else if (distanceKm >= 4.0) {
          // Automatic milestone discovery for longer runs
          isNear = true;
        }

        if (isNear) {
          if (anomaly.requiresSprint && pace > 5.0) {
            // Did not satisfy the sprint speed requirement
            continue;
          }
          final claimed = await claimAnomaly(anomaly.id);
          if (claimed != null) {
            discoveredAnomalies.add('${anomaly.iconEmoji} ${anomaly.title}');
            if (installedAugments.any((a) => a.id == 'augment_ocular_hud')) {
              totalCrystalsEarned += 150;
              await addNanoCrystals(150);
              activeAugmentBonuses.add(
                '👁️ Oční Taktický HUD: +150 💎 bonus za nalezenou anomálii',
              );
            }
            break; // Discover 1 anomaly per workout
          }
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 5. Frontline Sector Breach (Průlom fronty)
    bool frontlineBreached = false;
    String? frontlineBreachSector;
    int effectiveTreasuryPts = baseTreasuryPts;
    if (distanceKm >= 3.5 || (pace <= 5.15 && distanceKm >= 2.5)) {
      try {
        final frontlines = await getFrontlineSectors();
        final contested = frontlines
            .where((f) => f.isContested && !f.isBreached)
            .toList();
        if (contested.isNotEmpty) {
          final targetSector = contested.first;
          final breached = await recordFrontlineBreach(targetSector.sectorId);
          if (breached != null) {
            frontlineBreached = true;
            frontlineBreachSector = targetSector.sectorName;
            effectiveTreasuryPts =
                (baseTreasuryPts * targetSector.breachPointsMultiplier).round();
          }
        }
      } catch (e, st) {
        _recordSeasonError(e, st);
      }
    }

    // Augment: Stratospheric Lung Alveoli (+30% treasury points on elevation >= 50 m)
    if (installedAugments.any((a) => a.id == 'augment_lung_alveoli') &&
        elev >= 50.0) {
      final elevBonus = (effectiveTreasuryPts * 0.30).round();
      if (elevBonus > 0) {
        effectiveTreasuryPts += elevBonus;
        activeAugmentBonuses.add(
          '🫁 Plicní Alveoly: +$elevBonus bodů pokladnice za převýšení ${elev.toStringAsFixed(0)} m',
        );
      }
    }

    final bool hasTachyonCore = installedAugments.any(
      (a) => a.id == 'augment_tachyon_cardiac',
    );

    // 6. Boss damage
    final List<String> damagedBosses = [];
    bool bossDefeated = false;
    if (distanceKm >= 2.0) {
      final effectiveBossDamage = hasTachyonCore
          ? distanceKm * 1.25
          : distanceKm;
      damagedBosses.add(
        'Kybernetický Behemot (-${effectiveBossDamage.toStringAsFixed(1)} km HP)',
      );
      if (effectiveBossDamage >= 5.0) {
        bossDefeated = true;
      }
    }

    // 7. Check if any sieges repelled
    final List<String> repelledSieges = [];
    if (distanceKm >= 3.0) {
      repelledSieges.add('Útok Černých Panterů v Sektoru Alfa odražen');
    }

    // 8. Daily patrols
    final List<String> completedPatrols = [];
    if (now.hour < 9 && distanceKm >= 2.0) {
      completedPatrols.add('Ranní hlídka (+200 KJ)');
    }
    if (pace <= 5.25 && distanceKm >= 1.5) {
      completedPatrols.add('Rychlostní blitz (+250 KJ)');
    }
    if (distanceKm >= 5.0) {
      completedPatrols.add('Denní rekognoskace (+300 KJ)');
    }

    final List<String> rivalOvertakes = [
      'Předběhl jsi Viktora "Bleska" o +${distanceKm.toStringAsFixed(1)} km',
    ];

    final List<String> unlockedMilestones = [];
    if (distanceKm >= 5.0) {
      unlockedMilestones.add('Běžecká dominance (5+ km)');
    }

    // 8.5. Ghost Duel Evaluation & Resolution
    ConquestGhostDuel? resolvedGhostDuel;
    try {
      final activeDuel = await getActiveGhostDuel();
      if (activeDuel != null &&
          distanceKm >= (activeDuel.targetDistanceKm * 0.9)) {
        final playerSecs = (pace * distanceKm * 60).round();
        final rivalSecs = (activeDuel.rivalTargetPaceMinKm * distanceKm * 60)
            .round();
        final deltaSecs = playerSecs - rivalSecs;
        final isWon = deltaSecs <= 0;

        resolvedGhostDuel = activeDuel.copyWith(
          isCompleted: true,
          isWon: isWon,
          playerAvgPaceMinKm: pace,
          timeDeltaSeconds: deltaSecs,
        );

        final completedDuels = (await getCompletedGhostDuels()).toList();
        completedDuels.insert(0, resolvedGhostDuel);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _completedGhostDuelsKey,
          jsonEncode(completedDuels.take(20).map((d) => d.toJson()).toList()),
        );
        await prefs.remove(_activeGhostDuelKey);

        if (isWon) {
          totalCrystalsEarned += resolvedGhostDuel.crystalReward;
          await addNanoCrystals(resolvedGhostDuel.crystalReward);
          await chargeWarChest(20);
          effectiveTreasuryPts += 350;
        } else {
          totalCrystalsEarned += 60;
          await addNanoCrystals(60);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.6. Speed Traps Evaluation
    final List<String> beatenSpeedTraps = [];
    try {
      final speedTraps = await getSpeedTraps();
      bool speedTrapsChanged = false;
      for (int i = 0; i < speedTraps.length; i++) {
        final trap = speedTraps[i];
        final segmentKm = trap.segmentLengthMeters / 1000.0;
        if (distanceKm >= segmentKm) {
          final playerSecs = (segmentKm * pace * 60).round();
          if (playerSecs < trap.aiRecordTimeSeconds ||
              (!trap.isPlayerCrownChampion &&
                  playerSecs <= trap.aiRecordTimeSeconds + 5)) {
            final updated = trap.copyWith(
              isPlayerCrownChampion: true,
              playerBestTimeSeconds: playerSecs,
              lastAttemptDate: DateTime.now(),
            );
            speedTraps[i] = updated;
            speedTrapsChanged = true;
            beatenSpeedTraps.add('${trap.name} (${playerSecs}s)');
            totalCrystalsEarned += 250;
            await addNanoCrystals(250);
            await chargeWarChest(25);
            effectiveTreasuryPts += 200;
          }
        }
      }
      if (speedTrapsChanged) {
        await saveSpeedTraps(speedTraps);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.7. Emergency Incursions Evaluation
    final List<String> repelledIncursions = [];
    try {
      final incursions = await getEmergencyIncursions(null, now);
      bool incursionsChanged = false;
      for (int i = 0; i < incursions.length; i++) {
        final incursion = incursions[i];
        if (!incursion.isRepelled &&
            !incursion.isFailed &&
            !incursion.isExpiredAt(now)) {
          if (distanceKm >= incursion.requiredDistanceKm) {
            final updated = incursion.copyWith(isRepelled: true);
            incursions[i] = updated;
            incursionsChanged = true;
            repelledIncursions.add(incursion.title);
            totalCrystalsEarned += incursion.crystalBounty;
            await addNanoCrystals(incursion.crystalBounty);
            await chargeWarChest(35);
            effectiveTreasuryPts += 300;
          }
        }
      }
      if (incursionsChanged) {
        await saveEmergencyIncursions(incursions);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.8. Tactical Power Grid Synergy Bonus
    int corridorBonusFuel = 0;
    try {
      corridorBonusFuel = (distanceKm >= 3.0
          ? 45
          : (distanceKm * 12.0).round());
      totalFuelHarvested += corridorBonusFuel;
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.9. District Governorship & Coup d'État Suppression
    bool coupSuppressed = false;
    try {
      final governor = await getDistrictGovernor(null, now);
      if (distanceKm >= governor.requiredWorkoutKmToQuell) {
        coupSuppressed = true;
        await suppressDistrictCoup(now);
        totalCrystalsEarned += governor.dailyYieldNanocrystals;
        await addNanoCrystals(governor.dailyYieldNanocrystals);
        await chargeWarChest(25);
        effectiveTreasuryPts += 150;
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.10. Active Nanite Boosters & Biome Mastery Progression
    final List<String> consumedBoosterTitles = [];
    try {
      final boosters = (await getNaniteBoosters()).toList();
      bool boostersChanged = false;
      for (int i = 0; i < boosters.length; i++) {
        final b = boosters[i];
        if (b.isActive) {
          if (b.type == 'kinetic_overdrive') {
            totalFuelHarvested = (totalFuelHarvested * 2).clamp(0, 500);
          }
          consumedBoosterTitles.add(b.title);
          final remaining = b.durationWorkouts - 1;
          if (remaining <= 0) {
            boosters.removeAt(i);
            i--;
          } else {
            boosters[i] = b.copyWith(durationWorkouts: remaining);
          }
          boostersChanged = true;
        }
      }
      if (boostersChanged) {
        await saveNaniteBoosters(boosters);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    final List<String> advancedBiomeTitles = [];
    try {
      final masteries = (await getBiomeMasteries()).toList();
      bool masteriesChanged = false;
      for (int i = 0; i < masteries.length; i++) {
        final m = masteries[i];
        double addKm = 0.0;
        if (m.biomeName.contains('Výškový') && elev >= 30.0) {
          addKm = distanceKm;
        } else if (m.biomeName.contains('Urban') && pace <= 5.30) {
          addKm = distanceKm;
        } else if (m.biomeName.contains('Park')) {
          addKm = distanceKm * 0.6;
        } else if (m.biomeName.contains('Říční')) {
          addKm = distanceKm * 0.4;
        }
        if (addKm > 0) {
          final newKm = m.loggedKm + addKm;
          int newLvl = m.level;
          double nextKm = m.nextLevelKm;
          if (newLvl == 1 && newKm >= nextKm) {
            newLvl = 2;
            nextKm = 40.0;
            advancedBiomeTitles.add('${m.biomeName} (Úroveň II)');
          } else if (newLvl == 2 && newKm >= nextKm) {
            newLvl = 3;
            nextKm = 100.0;
            advancedBiomeTitles.add('${m.biomeName} (Úroveň III - Apex)');
          } else {
            advancedBiomeTitles.add(
              '${m.biomeName} (+${addKm.toStringAsFixed(1)} km)',
            );
          }
          masteries[i] = m.copyWith(
            loggedKm: newKm,
            level: newLvl,
            nextLevelKm: nextKm,
          );
          masteriesChanged = true;
        }
      }
      if (masteriesChanged) {
        await saveBiomeMasteries(masteries);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    final List<String> droneMaintenance = [];
    try {
      final drones = (await getPatrolDrones(null, now)).toList();
      bool dronesChanged = false;
      for (int i = 0; i < drones.length; i++) {
        final d = drones[i];
        final addBattery = distanceKm * 3.5;
        final newBattery = math.min(
          d.maxBatteryHours,
          d.flightBatteryHours + addBattery,
        );
        if (d.isEmergencyLanded && distanceKm >= 2.0) {
          droneMaintenance.add(
            '${d.name} (${d.callsign}) zrestartován a vzlétl na hlídku!',
          );
        } else if (d.isAirborne) {
          droneMaintenance.add(
            '${d.name}: +${addBattery.toStringAsFixed(1)}h letové kapacity',
          );
        }
        final updated = d.copyWith(
          flightBatteryHours: newBattery,
          isAirborne: true,
          isEmergencyLanded: false,
          lastRechargedAt: now,
        );
        drones[i] = updated;
        dronesChanged = true;
        totalCrystalsEarned += d.dailyYieldCrystals;
        await addNanoCrystals(d.dailyYieldCrystals);
      }
      if (dronesChanged) {
        await savePatrolDrones(drones);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.12. Tactical Conquest Expeditions & Vault Unlocks
    final List<String> completedExpeditions = [];
    try {
      final expeditions = (await getExpeditions(null, now)).toList();
      bool expeditionsChanged = false;
      for (int i = 0; i < expeditions.length; i++) {
        final exp = expeditions[i];
        if (exp.isCompleted) continue;

        bool passed = false;
        if (exp.category == 'elevation' &&
            elev >= exp.requiredElevationMeters &&
            distanceKm >= exp.requiredDistanceKm) {
          passed = true;
        } else if (exp.category == 'endurance' &&
            distanceKm >= exp.requiredDistanceKm) {
          passed = true;
        } else if (exp.category == 'dawn' &&
            now.hour < 8 &&
            distanceKm >= exp.requiredDistanceKm) {
          passed = true;
        } else if (exp.category == 'speed' &&
            distanceKm >= exp.requiredDistanceKm &&
            (exp.maxPaceMinKm == null || pace <= exp.maxPaceMinKm!)) {
          passed = true;
        }

        final newDist = math.max(exp.currentDistanceKm, distanceKm);
        final newElev = math.max(exp.currentElevationMeters, elev);

        if (passed) {
          completedExpeditions.add(
            '${exp.title} (Odemčen ${exp.rewardVaultTitle})',
          );
          expeditions[i] = exp.copyWith(
            currentDistanceKm: newDist,
            currentElevationMeters: newElev,
            isCompleted: true,
          );
          expeditionsChanged = true;
          totalCrystalsEarned += exp.rewardCrystals;
          await addNanoCrystals(exp.rewardCrystals);
          await chargeWarChest(40);
        } else if (newDist > exp.currentDistanceKm ||
            newElev > exp.currentElevationMeters) {
          expeditions[i] = exp.copyWith(
            currentDistanceKm: newDist,
            currentElevationMeters: newElev,
          );
          expeditionsChanged = true;
        }
      }
      if (expeditionsChanged) {
        await saveExpeditions(expeditions);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 8.13. Territorial War Banners Fortification & Upgrades
    final List<String> fortifiedBanners = [];
    try {
      final banners = (await getWarBanners(null, now)).toList();
      bool bannersChanged = false;
      for (int i = 0; i < banners.length; i++) {
        final b = banners[i];
        final addKm = distanceKm;
        final newFortifyKm = b.currentFortifyKm + addKm;
        if (newFortifyKm >= b.requiredKmToUpgrade && b.level < 5) {
          final newLevel = b.level + 1;
          final updated = b.copyWith(
            level: newLevel,
            currentFortifyKm: 0.0,
            requiredKmToUpgrade: (b.requiredKmToUpgrade * 1.5).roundToDouble(),
            defenseMultiplier: b.defenseMultiplier + 0.15,
            yieldBonusMultiplier: b.yieldBonusMultiplier + 0.10,
            lastFortifiedAt: now,
          );
          banners[i] = updated;
          bannersChanged = true;
          fortifiedBanners.add(
            '${b.title} povýšen na Úroveň $newLevel (+${((updated.defenseMultiplier - 1.0) * 100).round()}% obrana)!',
          );
          totalCrystalsEarned += 100 * newLevel;
          await addNanoCrystals(100 * newLevel);
          await chargeWarChest(25);
        } else if (addKm > 0) {
          final updated = b.copyWith(
            currentFortifyKm: newFortifyKm,
            lastFortifiedAt: now,
          );
          banners[i] = updated;
          bannersChanged = true;
          fortifiedBanners.add(
            '${b.title}: +${addKm.toStringAsFixed(1)} km k povýšení',
          );
        }
      }
      if (bannersChanged) {
        await saveWarBanners(banners);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 20. Kinetic Runes physical unlocking/forging
    final List<String> forgedRunes = [];
    try {
      final runes = (await getKineticRunes()).toList();
      bool runesChanged = false;
      final speedKmh = effectiveDuration.inSeconds > 0
          ? (distanceKm / (effectiveDuration.inSeconds / 3600.0))
          : 0.0;

      for (int i = 0; i < runes.length; i++) {
        final r = runes[i];
        if (r.isForged) continue;

        bool shouldForge = false;
        if (r.runeType == 'thunderstep' && (speedKmh >= 13.0 || pace <= 4.5)) {
          shouldForge = true;
        } else if (r.runeType == 'iron_breath' && distanceKm >= 12.0) {
          shouldForge = true;
        } else if (r.runeType == 'alpine_ascent' && elev >= 100.0) {
          shouldForge = true;
        } else if (r.runeType == 'night_phantom' &&
            (now.hour < 7 || now.hour >= 21) &&
            distanceKm >= 3.0) {
          shouldForge = true;
        } else if (r.runeType == 'titan_strike' &&
            distanceKm >= 8.0 &&
            speedKmh >= 11.5) {
          shouldForge = true;
        }

        if (shouldForge) {
          runes[i] = r.copyWith(isForged: true, forgedAt: now);
          runesChanged = true;
          forgedRunes.add(r.name);
          await addNanoCrystals(80);
          await chargeWarChest(20);
        }
      }

      if (runesChanged) {
        await saveKineticRunes(runes);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 21. Enemy Faction Citadel Raids assault & breach
    String? damagedCitadelName;
    double citadelDamageKm = 0.0;
    bool citadelBreached = false;
    try {
      final citadels = (await getCitadelRaids()).toList();
      int targetIdx = citadels.indexWhere(
        (c) => c.isActiveRaidTarget && !c.isBreached,
      );
      if (targetIdx == -1) {
        targetIdx = citadels.indexWhere((c) => !c.isBreached);
      }

      if (targetIdx != -1 && distanceKm > 0) {
        final target = citadels[targetIdx];
        final appliedCitadelDamage = hasTachyonCore
            ? distanceKm * 1.25
            : distanceKm;
        final newDamage = target.currentDamageDealt + appliedCitadelDamage;
        final hasBreached = newDamage >= target.totalCitadelHp;
        final clampedDamage = hasBreached ? target.totalCitadelHp : newDamage;

        final ratio = clampedDamage / target.totalCitadelHp;
        int phase = 1;
        if (ratio >= 0.66) {
          phase = 3;
        } else if (ratio >= 0.33) {
          phase = 2;
        }

        final updated = target.copyWith(
          currentDamageDealt: clampedDamage,
          currentPhase: phase,
          isBreached: hasBreached,
          breachedAt: hasBreached ? now : target.breachedAt,
        );

        citadels[targetIdx] = updated;
        await saveCitadelRaids(citadels);

        damagedCitadelName = target.name;
        citadelDamageKm = appliedCitadelDamage;
        citadelBreached = hasBreached;

        if (hasTachyonCore) {
          activeAugmentBonuses.add(
            '❤️‍🔥 Tachyonové Jádro: +25% poškození Citadelám (+${(appliedCitadelDamage - distanceKm).toStringAsFixed(1)} km)',
          );
        }

        if (hasBreached) {
          totalCrystalsEarned += target.bountyNanoCrystals;
          await addNanoCrystals(target.bountyNanoCrystals);
          await chargeWarChest(target.bountyWarChestCharge);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 22. Cyber Augment: Apex Hyper-Kinetic Core (+15% all earned crystals & +10 war chest)
    if (installedAugments.any((a) => a.id == 'augment_apex_hyper_core')) {
      final apexBonus = (totalCrystalsEarned * 0.15).round();
      if (apexBonus > 0) {
        totalCrystalsEarned += apexBonus;
        await addNanoCrystals(apexBonus);
      }
      await chargeWarChest(10);
      activeAugmentBonuses.add(
        '🔮 Apex Hyper-Jádro: +$apexBonus 💎 krystalů & +10% válečná truhla',
      );
    }

    // 23. Special Warfare Operations multi-objective progression
    String? completedOperationName;
    String? operationMedalAwarded;
    try {
      final ops = (await getSpecialOperations()).toList();
      final activeIdx = ops.indexWhere((o) => o.isActive && !o.isCompleted);
      if (activeIdx != -1) {
        final activeOp = ops[activeIdx];
        bool opUpdated = false;
        final updatedObjectives = <ConquestOperationObjective>[];

        for (final obj in activeOp.objectives) {
          if (obj.isCompleted) {
            updatedObjectives.add(obj);
            continue;
          }

          double newCurrent = obj.currentValue;
          bool newlyCompleted = false;

          if (obj.metricType == 'distance') {
            newCurrent += distanceKm;
            if (newCurrent >= obj.targetValue) {
              newCurrent = obj.targetValue;
              newlyCompleted = true;
            }
          } else if (obj.metricType == 'pace') {
            if (pace > 0 && pace <= obj.targetValue && distanceKm >= 1.5) {
              newCurrent = pace;
              newlyCompleted = true;
            }
          } else if (obj.metricType == 'elevation') {
            newCurrent += elev;
            if (newCurrent >= obj.targetValue) {
              newCurrent = obj.targetValue;
              newlyCompleted = true;
            }
          } else {
            newCurrent += distanceKm;
            if (newCurrent >= obj.targetValue) {
              newCurrent = obj.targetValue;
              newlyCompleted = true;
            }
          }

          if (newCurrent != obj.currentValue ||
              newlyCompleted != obj.isCompleted) {
            opUpdated = true;
            updatedObjectives.add(
              obj.copyWith(
                currentValue: newCurrent,
                isCompleted:
                    newlyCompleted ||
                    (newCurrent >= obj.targetValue && obj.metricType != 'pace'),
              ),
            );
          } else {
            updatedObjectives.add(obj);
          }
        }

        final allCompleted = updatedObjectives.every((o) => o.isCompleted);
        if (allCompleted && !activeOp.isCompleted) {
          ops[activeIdx] = activeOp.copyWith(
            objectives: updatedObjectives,
            isCompleted: true,
            completedAt: now,
          );
          completedOperationName = activeOp.codename;
          operationMedalAwarded = activeOp.rewardMedal;

          totalCrystalsEarned += activeOp.rewardNanoCrystals;
          await addNanoCrystals(activeOp.rewardNanoCrystals);
          await chargeWarChest(activeOp.rewardWarChestCharge);
          effectiveTreasuryPts += activeOp.rewardTreasuryPts;
          opUpdated = true;
        } else if (opUpdated) {
          ops[activeIdx] = activeOp.copyWith(objectives: updatedObjectives);
        }

        if (opUpdated) {
          await saveSpecialOperations(ops);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 24. Military Combat Doctrines XP progression and level up
    final Map<String, int> doctrineXpGained = {};
    final List<String> leveledUpDoctrines = [];
    try {
      final doctrines = (await getCombatDoctrines()).toList();
      bool doctrinesChanged = false;

      // 1. Speed Cavalry (Kavalerie Blesku): Pace <= 5.0 min/km and distance >= 1.0 km
      if (pace > 0 && pace <= 5.0 && distanceKm >= 1.0) {
        final speedBonus = ((5.2 - pace).clamp(0.2, 2.0) * 25 * distanceKm)
            .round();
        final xp = math.max(15, speedBonus);
        doctrineXpGained[ConquestDoctrineType.speedCavalry.name] = xp;
      }

      // 2. Iron Infantry (Železná Pěchota): Distance >= 3.0 km
      if (distanceKm >= 3.0) {
        final xp = (distanceKm * 15).round();
        doctrineXpGained[ConquestDoctrineType.ironInfantry.name] = xp;
      }

      // 3. Mountain Rangers (Horští Lovci): Elevation >= 15.0 m
      if (elev >= 15.0) {
        final xp = (elev * 0.8).round();
        doctrineXpGained[ConquestDoctrineType.mountainRangers.name] = xp;
      }

      // 4. Night Phantoms (Půlnoční Přízrak): Dawn (< 7:30) or Dusk/Night (>= 20:00)
      final hourDecimal = now.hour + (now.minute / 60.0);
      if (hourDecimal < 7.5 || hourDecimal >= 20.0) {
        final xp = (distanceKm * 12 + 25).round();
        doctrineXpGained[ConquestDoctrineType.nightPhantoms.name] = xp;
      }

      // Apply XP and check for level ups
      for (int i = 0; i < doctrines.length; i++) {
        final doc = doctrines[i];
        final gained = doctrineXpGained[doc.type.name] ?? 0;
        if (gained > 0 && !doc.isMaxLevel) {
          int curXp = doc.currentXp + gained;
          int lvl = doc.level;
          int reqXp = doc.xpToNextLevel;
          int totalXp = doc.totalXpAccumulated + gained;
          bool leveledUp = false;

          while (curXp >= reqXp && lvl < 10) {
            curXp -= reqXp;
            lvl += 1;
            reqXp = ConquestCombatDoctrine.requiredXpForLevel(lvl);
            leveledUp = true;
          }

          if (leveledUp) {
            leveledUpDoctrines.add(
              '${doc.name} (Úroveň $lvl - ${ConquestCombatDoctrine.rankForLevel(lvl)})',
            );
          }

          final updatedPerks = getPerksForDoctrine(doc.type, lvl);
          doctrines[i] = doc.copyWith(
            level: lvl,
            currentXp: curXp,
            xpToNextLevel: reqXp,
            totalXpAccumulated: totalXp,
            rankTitle: ConquestCombatDoctrine.rankForLevel(lvl),
            unlockedPerks: updatedPerks,
            lastXpGain: gained,
          );
          doctrinesChanged = true;
        } else {
          doctrines[i] = doc.copyWith(lastXpGain: 0);
        }
      }

      if (doctrinesChanged) {
        await saveCombatDoctrines(doctrines);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 25. Tactical Supply Convoy Escort
    String? deliveredConvoyName;
    int convoyRewardCrystals = 0;
    int convoyIntegrityRemaining = 100;
    bool convoyAmbushedLost = false;

    try {
      final convoys = await getSupplyConvoys();
      final activeIdx = convoys.indexWhere((c) => c.isActive);
      if (activeIdx != -1) {
        final activeConvoy = convoys[activeIdx];
        final paceExceeded = pace > activeConvoy.maxAllowedPaceMinKm;
        final elevLacking = elev < activeConvoy.minElevationGainM;

        int ambushDamage = 0;
        if (paceExceeded) {
          final delta = pace - activeConvoy.maxAllowedPaceMinKm;
          ambushDamage += (15 + (delta / 0.1) * 8).round().clamp(15, 100);
        }
        if (elevLacking && activeConvoy.minElevationGainM > 0) {
          ambushDamage += 10;
        }

        int newIntegrity = activeConvoy.integrityPercentage;
        if (ambushDamage > 0) {
          newIntegrity = (newIntegrity - ambushDamage).clamp(0, 100);
        } else if (newIntegrity < 100) {
          // Clean escort repairs convoy integrity by 5%
          newIntegrity = (newIntegrity + 5).clamp(0, 100);
        }

        if (newIntegrity <= 0) {
          convoyAmbushedLost = true;
          convoyIntegrityRemaining = 0;
          convoys[activeIdx] = activeConvoy.copyWith(
            integrityPercentage: 0,
            isAmbushed: true,
          );
        } else {
          final newDist = activeConvoy.currentDistanceKm + distanceKm;
          if (newDist >= activeConvoy.targetDistanceKm) {
            // Successfully delivered!
            deliveredConvoyName = activeConvoy.codename;
            convoyRewardCrystals = activeConvoy.rewardNanoCrystals;
            convoyIntegrityRemaining = newIntegrity;
            totalCrystalsEarned += activeConvoy.rewardNanoCrystals;
            warChestGain += activeConvoy.rewardWarChestCharge;
            await chargeWarChest(activeConvoy.rewardWarChestCharge);
            await addNanoCrystals(activeConvoy.rewardNanoCrystals);

            final destLower = activeConvoy.destinationSectorName.toLowerCase();
            final secId = destLower.contains('delta')
                ? 'delta'
                : (destLower.contains('gamma')
                      ? 'gamma'
                      : (destLower.contains('beta') ? 'beta' : 'alfa'));
            await fortifySector(
              secId,
              duration: Duration(hours: activeConvoy.rewardFortificationHours),
            );

            convoys[activeIdx] = activeConvoy.copyWith(
              currentDistanceKm: activeConvoy.targetDistanceKm,
              integrityPercentage: newIntegrity,
              isDelivered: true,
              deliveredAt: now,
            );
          } else {
            convoyIntegrityRemaining = newIntegrity;
            convoys[activeIdx] = activeConvoy.copyWith(
              currentDistanceKm: newDist,
              integrityPercentage: newIntegrity,
            );
          }
        }
        await saveSupplyConvoys(convoys);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 26. Orbital Kinetic Recon Satellites Calibration & Strike System
    final calibratedSatellites = <String>[];
    int orbitalBonusCrystals = 0;

    try {
      final satellites = await getOrbitalSatellites();
      bool satsChanged = false;

      // 1. If Helios-4 is operational, player receives +30% nano-crystals
      final isHeliosOperational = satellites.any(
        (s) => s.id == 'sat_helios_4' && s.isActiveOperational,
      );
      if (isHeliosOperational) {
        orbitalBonusCrystals = (totalCrystalsEarned * 0.30).round();
        if (orbitalBonusCrystals > 0) {
          totalCrystalsEarned += orbitalBonusCrystals;
          await addNanoCrystals(orbitalBonusCrystals);
        }
      }

      final workoutHour = now.hour;
      final isDaylight = workoutHour >= 8 && workoutHour < 18;
      final isEndurance = distanceKm >= 6.0;
      final isTempoSpeed = pace <= 5.0 && distanceKm >= 1.0;

      for (int i = 0; i < satellites.length; i++) {
        final sat = satellites[i];
        bool qualifies = false;
        int syncBoost = 0;

        switch (sat.role) {
          case ConquestSatelliteRole.solarRecon:
            if (isDaylight) {
              qualifies = true;
              syncBoost = 35;
            }
            break;
          case ConquestSatelliteRole.kineticShield:
            if (isEndurance) {
              qualifies = true;
              syncBoost = (distanceKm >= 10.0) ? 50 : 35;
            }
            break;
          case ConquestSatelliteRole.tachyonStrike:
            if (isTempoSpeed) {
              qualifies = true;
              syncBoost = (pace <= 4.5) ? 50 : 35;
            }
            break;
        }

        if (qualifies) {
          satsChanged = true;
          int newSync = sat.syncProgressPercentage + syncBoost;
          bool newlyActivated = false;
          int newStrikes = sat.availableKineticStrikes;
          DateTime? newUntil = sat.operationalUntil;
          bool newIsOp = sat.isOperational;

          if (newSync >= 100) {
            newSync = 100;
            newlyActivated = true;
            newIsOp = true;
            newUntil = DateTime.now().add(const Duration(hours: 72));
            if (sat.role == ConquestSatelliteRole.tachyonStrike) {
              newStrikes += 1;
            }
          }

          satellites[i] = sat.copyWith(
            syncProgressPercentage: newSync,
            isOperational: newIsOp,
            operationalUntil: newUntil,
            availableKineticStrikes: newStrikes,
          );

          if (newlyActivated) {
            calibratedSatellites.add('${sat.codename} (Aktivován)');
          } else {
            calibratedSatellites.add('${sat.codename} (+$syncBoost% sync)');
          }
        }
      }

      if (satsChanged) {
        await saveOrbitalSatellites(satellites);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 27. Subterranean Geothermal Core Drills progression via physical elevation gain
    double drilledElevM = 0.0;
    int harvestedPlasmaCores = 0;
    String? upgradedDrillStr;

    try {
      if (elev > 0) {
        final drills = await getGeothermalDrills();
        // Target the drill with least depth (or first)
        int targetIndex = 0;
        double minDepth = double.infinity;
        for (int i = 0; i < drills.length; i++) {
          if (drills[i].currentDepthMeters < minDepth) {
            minDepth = drills[i].currentDepthMeters;
            targetIndex = i;
          }
        }

        final targetDrill = drills[targetIndex];
        final oldTier = targetDrill.tier;
        final newDepth = targetDrill.currentDepthMeters + elev;
        drilledElevM = elev;

        // Strata tiers: 1: 0-250m, 2: 250-500m, 3: 500-1000m, 4: 1000m+
        int newTier = 1;
        if (newDepth >= 1000.0) {
          newTier = 4;
        } else if (newDepth >= 500.0) {
          newTier = 3;
        } else if (newDepth >= 250.0) {
          newTier = 2;
        }

        int plasmaBonus = 0;
        if (newTier > oldTier) {
          plasmaBonus += 1;
          upgradedDrillStr = '${targetDrill.name} (Vrstva $newTier)';
        }
        if (elev >= 150.0 && plasmaBonus == 0) {
          plasmaBonus += 1;
        }
        harvestedPlasmaCores = plasmaBonus;

        // Vertical climbing nanocrystals bonus (elev * 1.5 rounded)
        final verticalCrystalsBonus = (elev * 1.5).round();
        if (verticalCrystalsBonus > 0) {
          totalCrystalsEarned += verticalCrystalsBonus;
          await addNanoCrystals(verticalCrystalsBonus);
        }

        drills[targetIndex] = targetDrill.copyWith(
          currentDepthMeters: newDepth,
          tier: newTier,
          plasmaCoresExtracted: targetDrill.plasmaCoresExtracted + plasmaBonus,
          lastDrilledAt: now,
        );

        await saveGeothermalDrills(drills);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 28. Subterranean Maglev Hyperloop Network progression via athletic tempo/pace
    double excavatedKmThisWorkout = 0.0;
    String? completedHyperloopLineStr;

    try {
      if (distanceKm > 0) {
        final hyperloopLines = await getHyperloopLines();
        int activeIndex = -1;
        for (int i = 0; i < hyperloopLines.length; i++) {
          if (!hyperloopLines[i].isOperational) {
            activeIndex = i;
            break;
          }
        }

        if (activeIndex != -1) {
          final targetLine = hyperloopLines[activeIndex];
          if (pace <= targetLine.requiredPaceMinKm) {
            excavatedKmThisWorkout = distanceKm;
            final newExcavated = targetLine.excavatedLengthKm + distanceKm;
            bool newlyOperational = false;
            if (newExcavated >= targetLine.totalLengthKm) {
              newlyOperational = true;
              completedHyperloopLineStr = targetLine.name;
              totalCrystalsEarned += targetLine.dailyFreightCrystals;
              await addNanoCrystals(targetLine.dailyFreightCrystals);
            }

            hyperloopLines[activeIndex] = targetLine.copyWith(
              excavatedLengthKm: newExcavated.clamp(
                0.0,
                targetLine.totalLengthKm,
              ),
              isOperational: newlyOperational || targetLine.isOperational,
              lastDispatchedAt: newlyOperational
                  ? now
                  : targetLine.lastDispatchedAt,
            );

            final tunnelingReward = (distanceKm * 20).round();
            totalCrystalsEarned += tunnelingReward;
            await addNanoCrystals(tunnelingReward);

            await saveHyperloopLines(hyperloopLines);
          }
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 29. Process Sector Fusion Reactors (Thermonuclear Plasma & Overdrive)
    double fusionMegawattsGeneratedThisWorkout = 0.0;
    String? triggeredReactorOverdriveStr;
    try {
      final reactors = await getFusionReactors();
      if (reactors.isNotEmpty) {
        int targetIdx = reactors.indexWhere((r) => !r.isOverdriveActive);
        if (targetIdx == -1) targetIdx = 0;

        final reactor = reactors[targetIdx];
        final mwGain = distanceKm * 25.0 + (pace <= 5.0 ? 50.0 : 0.0);
        final containmentGain = distanceKm * 5.0;

        fusionMegawattsGeneratedThisWorkout = mwGain;
        final newMw = reactor.outputMegawatts + mwGain;
        final newContainment = (reactor.magneticContainment + containmentGain)
            .clamp(0.0, 100.0);
        bool hitOverdrive = false;

        if (newMw >= reactor.targetMegawatts && !reactor.isOverdriveActive) {
          hitOverdrive = true;
          triggeredReactorOverdriveStr = reactor.name;
          totalCrystalsEarned += 250;
          await addNanoCrystals(250);
          await chargeWarChest(25);
        }

        reactors[targetIdx] = reactor.copyWith(
          outputMegawatts: newMw.clamp(0.0, reactor.targetMegawatts),
          magneticContainment: newContainment,
          isOverdriveActive: hitOverdrive || reactor.isOverdriveActive,
        );

        final gridEnergyReward = (mwGain * 0.4).round();
        totalCrystalsEarned += gridEnergyReward;
        await addNanoCrystals(gridEnergyReward);

        await saveFusionReactors(reactors);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 30. Forward Operating Base (FOB) construction progress & upgrade
    double forwardBasePointsGenerated = 0.0;
    String? upgradedForwardBaseStr;
    int? upgradedForwardBaseTier;

    try {
      if (distanceKm > 0) {
        final bases = await getForwardBases();
        if (bases.isNotEmpty) {
          int targetIdx = bases.indexWhere((b) => !b.isMaxTier);
          if (targetIdx == -1) targetIdx = 0;

          final targetBase = bases[targetIdx];
          final ptsEarned = distanceKm * 20.0 + (pace <= 5.0 ? 30.0 : 0.0);
          forwardBasePointsGenerated = ptsEarned;

          final newPts = targetBase.constructionPoints + ptsEarned;
          bool baseUpgraded = false;
          int newTier = targetBase.tier;
          double nextTargetPts = targetBase.targetConstructionPoints;
          int newGarrison = targetBase.garrisonStrength;
          int newYield = targetBase.dailyYieldNanoCrystals;

          if (newPts >= targetBase.targetConstructionPoints &&
              targetBase.tier < 4) {
            baseUpgraded = true;
            newTier = targetBase.tier + 1;
            if (newTier == 2) nextTargetPts = 600.0;
            if (newTier == 3) nextTargetPts = 1200.0;
            if (newTier == 4) nextTargetPts = 2500.0;
            newGarrison += 2;
            newYield += 100;
            upgradedForwardBaseStr = targetBase.name;
            upgradedForwardBaseTier = newTier;

            totalCrystalsEarned += 250 * newTier;
            await addNanoCrystals(250 * newTier);
            await chargeWarChest(25);
            await fortifySector(
              targetBase.sectorId,
              duration: const Duration(hours: 72),
            );
          }

          bases[targetIdx] = targetBase.copyWith(
            tier: newTier,
            constructionPoints: baseUpgraded ? 0.0 : newPts,
            targetConstructionPoints: nextTargetPts,
            garrisonStrength: newGarrison,
            dailyYieldNanoCrystals: newYield,
            isShieldPowered: true,
          );

          final buildingWorkerReward = (ptsEarned * 0.5).round();
          totalCrystalsEarned += buildingWorkerReward;
          await addNanoCrystals(buildingWorkerReward);

          await saveForwardBases(bases);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 31. Monumental Regional Wonders (Megaprojects) progression
    double wonderProgressContributedKm = 0.0;
    String? completedWonderTitleStr;

    try {
      if (distanceKm > 0) {
        final wonders = await getRegionalWonders();
        bool anyUpdated = false;
        final now = workoutTimestamp ?? DateTime.now();

        for (int i = 0; i < wonders.length; i++) {
          final w = wonders[i];
          if (w.isCompleted) continue;

          double newDist = w.currentDistanceKm + distanceKm;
          if (w.targetDistanceKm > 0 && newDist > w.targetDistanceKm) {
            newDist = w.targetDistanceKm;
          }

          final effectiveElev = elevationGainM ?? 0.0;
          double newElev = w.currentElevationM + effectiveElev;
          if (w.targetElevationM > 0 && newElev > w.targetElevationM) {
            newElev = w.targetElevationM;
          }

          int newFast = w.currentFastWorkouts;
          if (w.targetFastWorkouts > 0 && pace <= 5.0) {
            newFast = math.min(w.targetFastWorkouts, newFast + 1);
          }

          var updated = w.copyWith(
            currentDistanceKm: newDist,
            currentElevationM: newElev,
            currentFastWorkouts: newFast,
          );

          if (!w.isCompleted && updated.isReadyToComplete) {
            updated = updated.copyWith(isCompleted: true, completedAt: now);
            completedWonderTitleStr = updated.title;
            totalCrystalsEarned += 1000;
            await addNanoCrystals(1000);
            await chargeWarChest(50);
            effectiveTreasuryPts += 1000;
          }

          wonders[i] = updated;
          anyUpdated = true;
        }

        if (anyUpdated) {
          wonderProgressContributedKm = distanceKm;
          await saveRegionalWonders(wonders);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 32. Precursor Chrono-Rifts & Temporal Portals stabilization
    String? stabilizedChronoRiftTitleStr;
    int chronoRiftRewardCrystalsGained = 0;

    try {
      if (distanceKm > 0) {
        final rifts = await getChronoRifts(null, workoutTimestamp);
        bool anyUpdated = false;
        final now = workoutTimestamp ?? DateTime.now();

        for (int i = 0; i < rifts.length; i++) {
          final r = rifts[i];
          if (!r.isActive) continue; // skip already stabilized or expired

          bool requirementMet = false;
          switch (r.requirementType) {
            case ChronoRiftRequirementType.paceUnderThreshold:
              if (pace > 0 &&
                  pace <= r.requirementThreshold &&
                  distanceKm >= 1.0) {
                requirementMet = true;
              }
              break;
            case ChronoRiftRequirementType.elevationClimb:
              if (elev >= r.requirementThreshold) {
                requirementMet = true;
              }
              break;
            case ChronoRiftRequirementType.longDistance:
              if (distanceKm >= r.requirementThreshold) {
                requirementMet = true;
              }
              break;
            case ChronoRiftRequirementType.earlyMorningOrNight:
              final hour = now.hour;
              if (hour < r.requirementThreshold || hour >= 20) {
                requirementMet = true;
              }
              break;
          }

          if (requirementMet) {
            final updated = r.copyWith(isStabilized: true, stabilizedAt: now);
            rifts[i] = updated;
            anyUpdated = true;
            stabilizedChronoRiftTitleStr = updated.title;
            chronoRiftRewardCrystalsGained = updated.bonusRewardCrystals;
            totalCrystalsEarned += updated.bonusRewardCrystals;
            await addNanoCrystals(updated.bonusRewardCrystals);
            await chargeWarChest(25);
            effectiveTreasuryPts += updated.bonusRewardCrystals;
            break; // Stabilize one rift per workout
          }
        }

        if (anyUpdated) {
          await saveChronoRifts(rifts);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 33. Modular Nanite Bio-Mech Exo-Chassis & Kinetic Suit Upgrades
    int exoChassisXpGainedAmount = 0;
    String? upgradedExoModuleNameStr;
    bool isExoOverdriveTriggeredNow = false;

    try {
      if (distanceKm > 0) {
        final chassis = await getExoChassis();
        final modules = List<ConquestExoModule>.from(chassis.modules);

        double rawXp = distanceKm * 15.0 + elev * 0.2;
        if (pace > 0 && pace <= 5.0) {
          rawXp *= 1.25;
        }
        exoChassisXpGainedAmount = rawXp.round().clamp(10, 500);

        bool anyChassisChanged = false;

        for (int i = 0; i < modules.length; i++) {
          final m = modules[i];
          if (m.isMaxLevel) continue;

          int modXp = exoChassisXpGainedAmount;
          if (m.id == 'module_hill_pistons' && elev >= 50.0) {
            modXp = (modXp * 1.5).round();
          } else if (m.id == 'module_aero_fairing' && pace > 0 && pace <= 5.0) {
            modXp = (modXp * 1.5).round();
          } else if (m.id == 'module_endurance_dampener' && distanceKm >= 8.0) {
            modXp = (modXp * 1.5).round();
          }

          int newCalibrationXp = m.calibrationXp + modXp;
          if (newCalibrationXp >= m.calibrationTargetXp) {
            final nextLvl = m.level + 1;
            final remainderXp = newCalibrationXp - m.calibrationTargetXp;
            modules[i] = m.copyWith(
              level: nextLvl,
              calibrationXp: remainderXp,
              calibrationTargetXp: 200 * nextLvl,
            );
            upgradedExoModuleNameStr = m.name;
            anyChassisChanged = true;
          } else {
            modules[i] = m.copyWith(calibrationXp: newCalibrationXp);
            anyChassisChanged = true;
          }
        }

        if (!chassis.isOverdriveCurrentlyActive) {
          if (distanceKm >= 10.0 ||
              elev >= 150.0 ||
              (pace > 0 && pace <= 4.5 && distanceKm >= 3.0)) {
            isExoOverdriveTriggeredNow = true;
          }
        }

        int currentTier = chassis.tier;
        final totalModuleLevels = modules.fold<int>(
          0,
          (sum, m) => sum + m.level,
        );
        if (currentTier < 4 && totalModuleLevels >= (currentTier * 5)) {
          currentTier += 1;
          anyChassisChanged = true;
        }

        if (anyChassisChanged || isExoOverdriveTriggeredNow) {
          final now = workoutTimestamp ?? DateTime.now();
          final updatedChassis = chassis.copyWith(
            tier: currentTier,
            modules: modules,
            isOverdriveActive: isExoOverdriveTriggeredNow
                ? true
                : chassis.isOverdriveActive,
            overdriveExpiresAt: isExoOverdriveTriggeredNow
                ? now.add(const Duration(hours: 24))
                : chassis.overdriveExpiresAt,
            overdriveActivationsCount: isExoOverdriveTriggeredNow
                ? chassis.overdriveActivationsCount + 1
                : chassis.overdriveActivationsCount,
          );
          await saveExoChassis(updatedChassis);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 33. Active Roguelite Perk Cards Effects
    double magnetRadiusMult = 1.0;
    try {
      final activePerks = await getActivePerkCards();
      for (final perk in activePerks) {
        if (!perk.isCurrentlyActive) continue;
        if (perk.perkEffectType == 'magnet_radius') {
          magnetRadiusMult = 2.0;
        } else if (perk.perkEffectType == 'night_crystals' && now.hour >= 19) {
          final nightBonus = (crystals * 0.5).round();
          totalCrystalsEarned += nightBonus;
          await addNanoCrystals(nightBonus);
        } else if (perk.perkEffectType == 'alchemist_pace' && pace <= 5.0) {
          final alchBonus = (distanceKm * 40.0).round();
          totalCrystalsEarned += alchBonus;
          await addNanoCrystals(alchBonus);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 34. Check & Collect Offline GPS World Events
    final List<String> collectedWorldEventTitles = [];
    int worldEventBonusCrystals = 0;
    try {
      if (routePoints != null && routePoints.isNotEmpty) {
        final collectedEvents = await checkAndCollectWorldEvents(
          routePoints,
          radiusMultiplier: magnetRadiusMult,
        );
        for (final ev in collectedEvents) {
          collectedWorldEventTitles.add(ev.title);
          worldEventBonusCrystals += ev.rewardCrystals;
        }
        if (worldEventBonusCrystals > 0) {
          totalCrystalsEarned += worldEventBonusCrystals;
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 35. Tactical Gadgets Effects
    String? activatedGadgetName;
    try {
      final activeGadgets = (await getTacticalGadgets())
          .where((g) => g.isCurrentlyActive)
          .toList();
      for (final g in activeGadgets) {
        if (g.type == 'tachyon_nitro') {
          activatedGadgetName = 'Tachyonové Nitro (+3.0 km)';
        } else if (g.type == 'kinetic_siphon' &&
            resolvedGhostDuel != null &&
            resolvedGhostDuel.isWon) {
          activatedGadgetName = 'Kinetický Siphon (odsáto 2.0 km)';
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 36. Sunday Grand Prix finale bonus
    final bool isSundayGP = now.weekday == DateTime.sunday && now.hour >= 16;
    if (isSundayGP) {
      totalCrystalsEarned += 200;
      await addNanoCrystals(200);
    }

    // 37. Generate 3-card Roguelite Draft
    final availablePerkDraft = generatePerkDraft(
      seed: now.millisecondsSinceEpoch,
    );

    // 38. Kinetic Streak Combo progression & grace window
    int currentKineticStreakDays = 1;
    double kineticMultiplier = 1.0;
    String kineticStreakLevelName = 'Kinetická jiskra';
    try {
      final comboState = await getKineticComboState(now);
      final lastDate = comboState.lastWorkoutDate;

      bool isSameCalendarDay = false;
      if (lastDate != null) {
        isSameCalendarDay =
            lastDate.year == now.year &&
            lastDate.month == now.month &&
            lastDate.day == now.day;
      }

      int newStreak = comboState.currentStreakDays;
      if (isSameCalendarDay) {
        // Already recorded today, keep current streak
        newStreak = math.max(1, comboState.currentStreakDays);
      } else if (comboState.comboExpiresAt != null &&
          now.isBefore(comboState.comboExpiresAt!)) {
        // Within grace window (or freeze shield extended window)! Increment streak
        newStreak = comboState.currentStreakDays + 1;
      } else {
        // Expired or brand new streak
        newStreak = 1;
      }

      // Multiplier ladder:
      // Day 1: 1.0x, Day 2: 1.25x, Day 3: 1.50x, Day 4: 1.75x, Day 5: 2.0x, Day 6: 2.5x, Day 7+: 3.0x
      double newMultiplier = 1.0;
      if (newStreak >= 7) {
        newMultiplier = 3.0;
      } else if (newStreak == 6) {
        newMultiplier = 2.5;
      } else if (newStreak == 5) {
        newMultiplier = 2.0;
      } else if (newStreak == 4) {
        newMultiplier = 1.75;
      } else if (newStreak == 3) {
        newMultiplier = 1.5;
      } else if (newStreak == 2) {
        newMultiplier = 1.25;
      }

      final int completedCombos = newStreak >= 3
          ? comboState.totalCombosCompleted + 1
          : comboState.totalCombosCompleted;

      final updatedCombo = comboState.copyWith(
        currentStreakDays: newStreak,
        multiplier: newMultiplier,
        lastWorkoutDate: now,
        comboExpiresAt: now.add(const Duration(hours: 40)),
        totalCombosCompleted: completedCombos,
      );
      await saveKineticComboState(updatedCombo);

      currentKineticStreakDays = newStreak;
      kineticMultiplier = newMultiplier;
      kineticStreakLevelName = updatedCombo.comboLevelName;

      // Apply streak multiplier to crystals
      if (kineticMultiplier > 1.0) {
        final streakBonusCrystals =
            ((totalCrystalsEarned * (kineticMultiplier - 1.0))).round();
        if (streakBonusCrystals > 0) {
          totalCrystalsEarned += streakBonusCrystals;
          await addNanoCrystals(streakBonusCrystals);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 39. Dynamic Sector Biome & Atmospheric Anomalies evaluation
    final List<String> appliedBiomeAnomalies = [];
    int biomeBonusCrystals = 0;
    try {
      final anomalies = await getSectorBiomeAnomalies(now);
      for (final anom in anomalies) {
        if (!anom.isActiveAt(now)) continue;

        if (anom.biomeType == 'Iontová bouře') {
          appliedBiomeAnomalies.add(
            '${anom.iconEmoji} ${anom.title} (+35% 💎)',
          );
          final bonus = (totalCrystalsEarned * 0.35).round();
          biomeBonusCrystals += bonus;
          totalCrystalsEarned += bonus;
          await addNanoCrystals(bonus);
        } else if (anom.biomeType == 'Kryogenní mlha') {
          appliedBiomeAnomalies.add(
            '${anom.iconEmoji} ${anom.title} (+200% Palivo)',
          );
          totalFuelHarvested = (totalFuelHarvested * 2.0).round();
        } else if (anom.biomeType == 'Gravitační anomálie') {
          if (elev >= 35.0) {
            appliedBiomeAnomalies.add(
              '${anom.iconEmoji} ${anom.title} (+50% PTS)',
            );
            effectiveTreasuryPts = (effectiveTreasuryPts * 1.5).round();
          }
        } else if (anom.biomeType == 'Solární erupce') {
          appliedBiomeAnomalies.add(
            '${anom.iconEmoji} ${anom.title} (+25% 💎)',
          );
          final bonus = (totalCrystalsEarned * 0.25).round();
          biomeBonusCrystals += bonus;
          totalCrystalsEarned += bonus;
          await addNanoCrystals(bonus);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 40. Offline Rogue Bounty Contracts evaluation
    final List<String> claimedBountyTitles = [];
    int bountyBonusCrystals = 0;
    try {
      final bounties = await getBountyContracts(now);
      bool anyBountyUpdated = false;
      for (int i = 0; i < bounties.length; i++) {
        final b = bounties[i];
        if (!b.isActiveAt(now)) continue;

        bool fulfilled = false;
        if (b.bountyType == 'distance_km' && distanceKm >= b.targetValue) {
          fulfilled = true;
        } else if (b.bountyType == 'elevation_m' && elev >= b.targetValue) {
          fulfilled = true;
        } else if (b.bountyType == 'night_op' &&
            (now.hour >= 19 || now.hour < 8) &&
            distanceKm >= b.targetValue) {
          fulfilled = true;
        } else if (b.bountyType == 'fast_pace' &&
            distanceKm >= 2.0 &&
            pace <= b.targetValue) {
          fulfilled = true;
        }

        if (fulfilled) {
          bounties[i] = b.copyWith(
            isCompleted: true,
            isClaimed: true,
            currentValue: math.max(b.targetValue, b.currentValue),
          );
          claimedBountyTitles.add(
            '${b.iconEmoji} ${b.targetName} (${b.targetAlias})',
          );
          bountyBonusCrystals += b.rewardCrystals;
          totalCrystalsEarned += b.rewardCrystals;
          await addNanoCrystals(b.rewardCrystals);
          await chargeWarChest(b.rewardWarChestCharge);
          anyBountyUpdated = true;
        }
      }
      if (anyBountyUpdated) {
        await saveBountyContracts(bounties);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 41. Offline District Championship Belts evaluation
    final List<String> snatchedBeltTitles = [];
    try {
      final belts = await getDistrictBelts(now);
      bool anyBeltUpdated = false;
      for (int i = 0; i < belts.length; i++) {
        final belt = belts[i];
        bool snatched = false;
        double newRecord = belt.playerRecord;

        if (belt.category == 'endurance_km' && distanceKm > belt.rivalRecord) {
          snatched = true;
          newRecord = math.max(newRecord, distanceKm);
        } else if (belt.category == 'hill_climb_m' && elev > belt.rivalRecord) {
          snatched = true;
          newRecord = math.max(newRecord, elev);
        } else if (belt.category == 'speed_pace' &&
            distanceKm >= 2.5 &&
            pace < belt.rivalRecord &&
            pace >= 2.5) {
          snatched = true;
          newRecord = newRecord == 0.0 ? pace : math.min(newRecord, pace);
        } else if (belt.category == 'night_owl' &&
            (now.hour >= 19 || now.hour < 8) &&
            distanceKm > belt.rivalRecord) {
          snatched = true;
          newRecord = math.max(newRecord, distanceKm);
        }

        if (snatched) {
          final wasPlayer = belt.isPlayerHolder;
          belts[i] = belt.copyWith(
            isPlayerHolder: true,
            holderName: 'Hráč (Ty)',
            playerRecord: newRecord,
          );
          anyBeltUpdated = true;
          if (!wasPlayer) {
            snatchedBeltTitles.add('${belt.iconEmoji} ${belt.beltTitle}');
            totalCrystalsEarned += 100;
            await addNanoCrystals(100);
          }
        }
      }
      if (anyBeltUpdated) {
        await saveDistrictBelts(belts);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 42. Offline Tactical Cyber-Companion progression & traits
    int companionXpGainedAmount = 0;
    bool companionLeveledUpFlag = false;
    String? companionNameStr;
    int? companionLevelNum;
    int companionBonusCrystalsAmount = 0;

    try {
      final companions = (await getCompanions(now)).toList();
      final activeIndex = companions.indexWhere((c) => c.isActive);
      if (activeIndex != -1) {
        var comp = companions[activeIndex];
        companionNameStr = comp.name;

        final xpGained = (distanceKm * 40 + elev * 0.5).round().clamp(10, 600);
        companionXpGainedAmount = xpGained;
        int newXp = comp.currentXp + xpGained;
        int newLevel = comp.level;
        int xpToNext = comp.xpToNextLevel;
        final currentPerks = List<String>.from(comp.unlockedPerks);

        while (newXp >= xpToNext && newLevel < 10) {
          newXp -= xpToNext;
          newLevel++;
          companionLeveledUpFlag = true;
          xpToNext = (xpToNext * 1.35).round();
          totalCrystalsEarned += 120;
          await addNanoCrystals(120);
          await chargeWarChest(25);

          if (newLevel == 3 && !currentPerks.contains('Radarový zesilovač')) {
            currentPerks.add('Radarový zesilovač');
          } else if (newLevel == 5 &&
              !currentPerks.contains('Kinetický kondenzátor')) {
            currentPerks.add('Kinetický kondenzátor');
          } else if (newLevel == 8 &&
              !currentPerks.contains('Plazmový konvertor')) {
            currentPerks.add('Plazmový konvertor');
          } else if (newLevel == 10 &&
              !currentPerks.contains('Apex Overdrive jádro')) {
            currentPerks.add('Apex Overdrive jádro');
          }
        }

        final drain = (distanceKm * 2.0).round().clamp(2, 15);
        final newBattery = math.max(0, comp.batteryPercent - drain);

        if (newBattery > 10) {
          if (comp.archetype == 'scavenger') {
            final bonusCrystals = (distanceKm * 15).round();
            if (bonusCrystals > 0) {
              companionBonusCrystalsAmount += bonusCrystals;
              totalCrystalsEarned += bonusCrystals;
              await addNanoCrystals(bonusCrystals);
            }
          } else if (comp.archetype == 'vanguard') {
            final bonusCharge = math.min(25, (distanceKm * 3.0).round());
            if (bonusCharge > 0) {
              await chargeWarChest(bonusCharge);
            }
          }
        }

        companionLevelNum = newLevel;
        companions[activeIndex] = comp.copyWith(
          level: newLevel,
          currentXp: newXp,
          xpToNextLevel: xpToNext,
          batteryPercent: newBattery,
          unlockedPerks: currentPerks,
        );
        await saveCompanions(companions);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 43. Offline Faction Sabotage Target demolition
    final List<String> demolishedSabotageTitles = [];
    int sabotageRewardCrystalsAmount = 0;

    try {
      final targets = (await getSabotageTargets(now)).toList();
      bool anyTargetUpdated = false;

      for (int i = 0; i < targets.length; i++) {
        final t = targets[i];
        if (t.isDemolished) continue;

        double addedProgress = 0.0;
        if (t.objectiveType == 'distance_km') {
          addedProgress = distanceKm;
        } else if (t.objectiveType == 'elevation_m') {
          addedProgress = elev;
        } else if (t.objectiveType == 'fast_pace') {
          if (distanceKm >= 2.0 && pace <= t.targetRequirement && pace >= 2.0) {
            addedProgress = t.targetRequirement;
          }
        }

        final newProgress = t.currentProgress + addedProgress;
        final bool demolished = newProgress >= t.targetRequirement;

        if (demolished) {
          targets[i] = t.copyWith(
            currentProgress: t.targetRequirement,
            isDemolished: true,
            demolishedAt: now,
          );
          anyTargetUpdated = true;
          demolishedSabotageTitles.add(
            '${t.iconEmoji} ${t.structureName} (${t.sectorName})',
          );
          sabotageRewardCrystalsAmount += t.rewardCrystals;
          totalCrystalsEarned += t.rewardCrystals;
          await addNanoCrystals(t.rewardCrystals);
          await chargeWarChest(t.rewardWarChestCharge);
        } else if (addedProgress > 0) {
          targets[i] = t.copyWith(currentProgress: newProgress);
          anyTargetUpdated = true;
        }
      }

      if (anyTargetUpdated) {
        await saveSabotageTargets(targets);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 44. Offline Quantum Decryption Terminal & Encrypted Data Disks
    double flopsGeneratedThisWorkout = 0.0;
    String? activeDecryptionDiskName;
    double activeDecryptionProgress = 0.0;
    bool diskDecryptedThisWorkout = false;
    String? decryptedDiskTitle;
    int decryptedDiskRewardCrystals = 0;

    try {
      final disks = (await getDecryptionDisks()).toList();
      final activeIndex = disks.indexWhere(
        (d) => d.isSlotActive && !d.isFullyDecrypted,
      );

      if (activeIndex != -1) {
        final activeDisk = disks[activeIndex];
        activeDecryptionDiskName = activeDisk.name;

        final terminalState = await getDecryptionTerminal(now);
        final bool isOverclocked = terminalState.isOverclockActive(now);
        final double overclockMult = isOverclocked ? 1.5 : 1.0;

        double baseFlops = 0.0;
        if (activeDisk.computingRequirementType == 'distance_km') {
          baseFlops = distanceKm;
        } else if (activeDisk.computingRequirementType == 'elevation_m') {
          baseFlops = elev;
        } else if (activeDisk.computingRequirementType == 'pace_burst') {
          if (pace > 0 && pace <= 5.5) {
            baseFlops = (effectiveDuration.inSeconds / 60.0);
          } else {
            baseFlops = distanceKm;
          }
        } else {
          baseFlops = distanceKm;
        }

        flopsGeneratedThisWorkout = baseFlops * overclockMult;
        final newFlops = activeDisk.currentFlops + flopsGeneratedThisWorkout;
        final bool isNowDecrypted = newFlops >= activeDisk.targetFlops;

        if (isNowDecrypted) {
          disks[activeIndex] = activeDisk.copyWith(
            currentFlops: activeDisk.targetFlops,
            isDecrypted: true,
            isSlotActive: false,
            decryptedAt: now,
          );
          diskDecryptedThisWorkout = true;
          decryptedDiskTitle = '${activeDisk.iconEmoji} ${activeDisk.name}';
          decryptedDiskRewardCrystals = activeDisk.rewardCrystals;
          totalCrystalsEarned += activeDisk.rewardCrystals;
          await addNanoCrystals(activeDisk.rewardCrystals);
          await chargeWarChest(activeDisk.rewardWarChestCharge);
          activeDecryptionProgress = 1.0;

          final updatedTerminal = terminalState.copyWith(
            totalDisksDecrypted: terminalState.totalDisksDecrypted + 1,
            totalFlopsGenerated:
                terminalState.totalFlopsGenerated + flopsGeneratedThisWorkout,
          );
          await saveDecryptionTerminal(updatedTerminal);
        } else {
          disks[activeIndex] = activeDisk.copyWith(currentFlops: newFlops);
          activeDecryptionProgress = activeDisk.targetFlops > 0
              ? (newFlops / activeDisk.targetFlops).clamp(0.0, 1.0)
              : 0.0;

          final updatedTerminal = terminalState.copyWith(
            totalFlopsGenerated:
                terminalState.totalFlopsGenerated + flopsGeneratedThisWorkout,
          );
          await saveDecryptionTerminal(updatedTerminal);
        }

        await saveDecryptionDisks(disks);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // Passive Quantum Magnet buff (+10% crystals if decrypted)
    try {
      final allDisks = await getDecryptionDisks();
      final hasMagnetBuff = allDisks.any(
        (d) => d.id == 'disk_quantum_magnet' && d.isFullyDecrypted,
      );
      if (hasMagnetBuff && totalCrystalsEarned > 0) {
        final bonus = (totalCrystalsEarned * 0.10).round();
        if (bonus > 0) {
          totalCrystalsEarned += bonus;
          await addNanoCrystals(bonus);
        }
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 45. Offline Syndicate Black Market & Smuggler Outpost telemetry
    int contrabandHarvestedCount = 0;
    String? completedSmugglerContractTitleStr;
    int blackMarketRewardCrystalsGained = 0;

    try {
      final blackMarketState = await getBlackMarketState(now);

      // Contraband / Black Chips earned from athletic performance
      if (pace > 0 && pace <= 5.25) {
        contrabandHarvestedCount += 2; // Fast evasion sprint
      }
      if (distanceKm >= 5.0) {
        contrabandHarvestedCount += 1; // Long haul delivery
      }
      if (elev >= 60.0) {
        contrabandHarvestedCount += 1; // High ridge infiltration
      }

      final contracts = blackMarketState.contracts.toList();
      int newCompletedContractsCount = 0;

      for (int i = 0; i < contracts.length; i++) {
        final contract = contracts[i];
        if (contract.isCompleted) continue;

        double progressInc = 0.0;
        if (contract.targetType == 'distance_km') {
          progressInc = distanceKm;
        } else if (contract.targetType == 'elevation_m') {
          progressInc = elev;
        } else if (contract.targetType == 'pace_fast') {
          if (pace > 0 && pace <= 5.25) {
            progressInc = distanceKm;
          }
        } else if (contract.targetType == 'duration_mins') {
          progressInc = effectiveDuration.inMinutes.toDouble();
        } else {
          progressInc = distanceKm;
        }

        final newProgress = contract.currentProgress + progressInc;
        final isFinished = newProgress >= contract.targetRequirement;

        if (isFinished) {
          contracts[i] = contract.copyWith(
            currentProgress: contract.targetRequirement,
            isCompleted: true,
          );
          newCompletedContractsCount++;
          completedSmugglerContractTitleStr =
              '${contract.iconEmoji} ${contract.title}';
          blackMarketRewardCrystalsGained += contract.rewardCrystals;
          totalCrystalsEarned += contract.rewardCrystals;
          contrabandHarvestedCount += contract.rewardTokens;
          await addNanoCrystals(contract.rewardCrystals);
          await chargeWarChest(contract.rewardWarChestCharge);
        } else {
          contracts[i] = contract.copyWith(currentProgress: newProgress);
        }
      }

      final updatedBlackMarket = blackMarketState.copyWith(
        blackTokens: blackMarketState.blackTokens + contrabandHarvestedCount,
        totalContractsCompleted:
            blackMarketState.totalContractsCompleted +
            newCompletedContractsCount,
        contracts: contracts,
      );
      await saveBlackMarketState(updatedBlackMarket);
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 46. Offline Faction Sky Dreadnought & War Council Command telemetry
    double aeroFuelGainedAmount = 0.0;
    double flightDistanceKmAmount = 0.0;
    bool dreadnoughtAirSupportTriggeredFlag = false;
    String? completedDirectiveTitleStr;
    int warCouncilRewardCrystalsGained = 0;

    try {
      final warCouncilState = await getWarCouncilState(now);
      final ship = warCouncilState.dreadnought;

      if (distanceKm > 0) {
        aeroFuelGainedAmount = (distanceKm * 4.0 + elev * 0.1).clamp(
          0.0,
          100.0,
        );
        flightDistanceKmAmount = distanceKm;

        final newFuel = (ship.fuelPercent + aeroFuelGainedAmount.round()).clamp(
          0,
          100,
        );
        final newFlightKm = ship.totalFlightKm + distanceKm;

        int newHull = ship.hullPercent;
        if (pace > 0 && pace <= 5.5) {
          newHull = (ship.hullPercent + 10).clamp(0, 100);
        }

        final bool readyBombardment =
            ship.isBombardmentReady || elev >= 30.0 || distanceKm >= 4.0;

        if (ship.isAirCoverActive) {
          dreadnoughtAirSupportTriggeredFlag = true;
          totalCrystalsEarned += 100;
          await addNanoCrystals(100);
          effectiveTreasuryPts += 150;
        }

        final updatedShip = ship.copyWith(
          fuelPercent: newFuel,
          hullPercent: newHull,
          totalFlightKm: newFlightKm,
          isBombardmentReady: readyBombardment,
        );

        final directives = warCouncilState.directives.toList();
        int newCompletedDirectivesCount = 0;
        int medalsGained = 0;

        for (int i = 0; i < directives.length; i++) {
          final dir = directives[i];
          if (dir.isCompleted) continue;

          double inc = 0.0;
          if (dir.targetType == 'distance_km') {
            inc = distanceKm;
          } else if (dir.targetType == 'elevation_m') {
            inc = elev;
          } else if (dir.targetType == 'fast_pace') {
            if (pace > 0 && pace <= 5.25) {
              inc = distanceKm;
            }
          } else {
            inc = distanceKm;
          }

          final newProgress = dir.currentProgress + inc;
          final bool isFinished = newProgress >= dir.targetRequirement;

          if (isFinished) {
            directives[i] = dir.copyWith(
              currentProgress: dir.targetRequirement,
              isCompleted: true,
            );
            newCompletedDirectivesCount++;
            completedDirectiveTitleStr = '${dir.iconEmoji} ${dir.title}';
            warCouncilRewardCrystalsGained += dir.rewardCrystals;
            totalCrystalsEarned += dir.rewardCrystals;
            medalsGained += dir.rewardMedals;
            await addNanoCrystals(dir.rewardCrystals);
            await chargeWarChest(25);
          } else {
            directives[i] = dir.copyWith(currentProgress: newProgress);
          }
        }

        int newRank = warCouncilState.militaryRankLevel;
        final totalMedals = warCouncilState.commandMedals + medalsGained;
        if (!warCouncilState.isMaxMilitaryRank &&
            totalMedals >= warCouncilState.medalsToNextRank) {
          newRank++;
        }

        final updatedWarCouncil = warCouncilState.copyWith(
          dreadnought: updatedShip,
          directives: directives,
          commandMedals: totalMedals,
          militaryRankLevel: newRank,
          totalDirectivesCompleted:
              warCouncilState.totalDirectivesCompleted +
              newCompletedDirectivesCount,
        );
        await saveWarCouncilState(updatedWarCouncil);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    // 47. Offline Apex Expansion (Tech Tree, Grand Coliseum & Titan Mech) telemetry
    int researchPointsGainedAmount = 0;
    int gloryPointsGainedAmount = 0;
    int mechCoreChargeGainedAmount = 0;
    String? defeatedArenaChampionNameStr;
    String? completedTechTitleStr;

    try {
      final apexState = await getApexExpansionState(now);
      if (distanceKm > 0) {
        // A. Research Academy
        researchPointsGainedAmount = (distanceKm * 10.0 + elev * 0.2).round();
        final academy = apexState.academy;
        final nodes = academy.nodes.toList();
        int newTechsUnlockedCount = 0;
        final String? activeNodeId = academy.activeResearchNodeId;

        if (activeNodeId != null) {
          final idx = nodes.indexWhere((n) => n.id == activeNodeId);
          if (idx != -1 && !nodes[idx].isUnlocked) {
            final node = nodes[idx];
            final newCurRp = node.currentRp + researchPointsGainedAmount;
            if (newCurRp >= node.rpCost) {
              nodes[idx] = node.copyWith(
                currentRp: node.rpCost,
                isUnlocked: true,
                isResearching: false,
              );
              completedTechTitleStr = '${node.iconEmoji} ${node.title}';
              newTechsUnlockedCount++;
              totalCrystalsEarned += 150;
              await addNanoCrystals(150);
            } else {
              nodes[idx] = node.copyWith(currentRp: newCurRp);
            }
          }
        }

        final updatedAcademy = academy.copyWith(
          researchPoints: academy.researchPoints + researchPointsGainedAmount,
          nodes: nodes,
          totalTechsUnlocked:
              academy.totalTechsUnlocked + newTechsUnlockedCount,
        );

        // B. Grand Coliseum
        final coliseum = apexState.coliseum;
        final champions = coliseum.champions.toList();
        final activeChallengerId = coliseum.activeChallengerId;
        int newTrophies = 0;
        int newGlory = 0;

        if (activeChallengerId != null) {
          final cIdx = champions.indexWhere((c) => c.id == activeChallengerId);
          if (cIdx != -1 && !champions[cIdx].isDefeated) {
            final champ = champions[cIdx];
            final bool distanceMet = distanceKm >= champ.requiredDistanceKm;
            final bool paceMet = pace > 0 && pace <= champ.requiredMaxPaceMinKm;
            final bool elevMet = elev >= champ.requiredElevationM;

            if (distanceMet && paceMet && elevMet) {
              champions[cIdx] = champ.copyWith(
                isDefeated: true,
                isCurrentChallenger: false,
              );
              defeatedArenaChampionNameStr =
                  '${champ.avatarEmoji} ${champ.name}';
              newGlory = champ.rewardGlory;
              gloryPointsGainedAmount = newGlory;
              totalCrystalsEarned += champ.rewardCrystals;
              effectiveTreasuryPts += champ.rewardGlory * 2;
              await addNanoCrystals(champ.rewardCrystals);
              await chargeWarChest(40);

              // Check if all champions in current division are defeated
              final currentDivChamps = champions.where(
                (c) => c.divisionTier == coliseum.currentDivisionTier,
              );
              if (currentDivChamps.isNotEmpty &&
                  currentDivChamps.every((c) => c.isDefeated)) {
                newTrophies++;
              }
            }
          }
        }

        int newDivision = coliseum.currentDivisionTier;
        if (newTrophies > 0 && newDivision < 5) {
          newDivision++;
        }

        final updatedColiseum = coliseum.copyWith(
          gloryPoints: coliseum.gloryPoints + newGlory,
          currentDivisionTier: newDivision,
          champions: champions,
          trophiesCount: coliseum.trophiesCount + newTrophies,
        );

        // C. Titan Mech Arsenal
        final mech = apexState.mech;
        mechCoreChargeGainedAmount = (distanceKm * 12.0)
            .clamp(0.0, 100.0)
            .toInt();
        final newPowerCore = (mech.powerCoreCharge + mechCoreChargeGainedAmount)
            .clamp(0, 100);

        if (mech.isDeployed) {
          totalCrystalsEarned += 120;
          effectiveTreasuryPts += 100;
          await addNanoCrystals(120);
        }

        final updatedMech = mech.copyWith(powerCoreCharge: newPowerCore);

        final updatedApex = apexState.copyWith(
          academy: updatedAcademy,
          coliseum: updatedColiseum,
          mech: updatedMech,
        );
        await saveApexExpansionState(updatedApex);
      }
    } catch (e, st) {
      _recordSeasonError(e, st);
    }

    String celebratoryMsg = frontlineBreached
        ? '💥 PRŮLOM FRONTY DOKONČEN! Nepřátelská linie ustupuje, získáváš dvojnásobek bodů a plnou kontrolu.'
        : 'Bitevní zóna stabilizována! Fyzická aktivita posílila obranu celého okresu.';

    if (completedWonderTitleStr != null) {
      celebratoryMsg =
          '🏛️ REGIONÁLNÍ DIV DOKONČEN! Megaprojekt $completedWonderTitleStr byl úspěšně postaven v celém kraji!';
    } else if (citadelBreached) {
      celebratoryMsg =
          '🏰 CITADELA PROLOMENA! Nepřátelská bašta $damagedCitadelName padla tvým fyzickým náporem!';
    } else if (deliveredConvoyName != null) {
      celebratoryMsg =
          '🚚 KONVOJ DORUČEN! $deliveredConvoyName dorazil v pořádku (integrita $convoyIntegrityRemaining%) a cíl byl opevněn!';
    } else if (resolvedGhostDuel != null && resolvedGhostDuel.isWon) {
      celebratoryMsg =
          '⚡ DUEL VYHRÁN! Porazil jsi ducha ${resolvedGhostDuel.callsign} a získal extra ${resolvedGhostDuel.crystalReward} 💎 nanokrystalů!';
    } else if (completedHyperloopLineStr != null) {
      celebratoryMsg =
          '🚇 HYPERLOOP DOKONČEN! Vysokorychlostní maglev linka $completedHyperloopLineStr byla proražena a uvedena do provozu!';
    } else if (triggeredReactorOverdriveStr != null) {
      celebratoryMsg =
          '⚛️ FÚZNÍ OVERDRIVE! Reaktor $triggeredReactorOverdriveStr dosáhl kritické fúze (1000 MW) a vygeneroval energetické přepětí!';
    } else if (upgradedForwardBaseStr != null) {
      celebratoryMsg =
          '🏰 ZÁKLADNA POVÝŠENA! $upgradedForwardBaseStr dosáhla Tier $upgradedForwardBaseTier a posílila obranu sektoru!';
    } else if (completedOperationName != null) {
      celebratoryMsg =
          '🎖️ SPECIÁLNÍ OPERACE DOKONČENA! $completedOperationName byla úspěšně splněna a udělena medaile $operationMedalAwarded!';
    } else if (demolishedSabotageTitles.isNotEmpty) {
      celebratoryMsg =
          '💥 FRAKČNÍ SABOTÁŽ DOKONČENA! Zničil jsi nepřátelskou instalaci: ${demolishedSabotageTitles.first} (+$sabotageRewardCrystalsAmount 💎)!';
    } else if (diskDecryptedThisWorkout && decryptedDiskTitle != null) {
      celebratoryMsg =
          '🔓 ŠIFRA PROLOMENA! Kvantový disk $decryptedDiskTitle byl úspěšně dešifrován (+$decryptedDiskRewardCrystals 💎 a permanentní buff)!';
    } else if (completedSmugglerContractTitleStr != null) {
      celebratoryMsg =
          '🏴‍☠️ PAŠERÁCKÁ ZAKÁZKA DOKONČENA! Úspěšně jsi splnil kontrakt: $completedSmugglerContractTitleStr (+$blackMarketRewardCrystalsGained 💎 a černé čipy)!';
    } else if (completedDirectiveTitleStr != null) {
      celebratoryMsg =
          '🚀 SMĚRNICE VYSOKÉHO VELENÍ SPLNĚNA! Dokončil jsi: $completedDirectiveTitleStr (+$warCouncilRewardCrystalsGained 💎 a medaile)!';
    } else if (defeatedArenaChampionNameStr != null) {
      celebratoryMsg =
          '🏆 ŠAMPION ARÉNY PORAŽEN! Vyzvaný gladiátor $defeatedArenaChampionNameStr padl tvým fyzickým tempem (+$gloryPointsGainedAmount Bodů Slávy)!';
    } else if (completedTechTitleStr != null) {
      celebratoryMsg =
          '🔬 VĚDECKÝ PRŮLOM! Akademie úspěšně dokončila výzkum: $completedTechTitleStr (+150 💎)!';
    } else if (companionLeveledUpFlag) {
      celebratoryMsg =
          '🤖 KYBER-DOPROVOD LEVEL UP! Tvůj taktický dron $companionNameStr dosáhl úrovně $companionLevelNum (+120 💎)!';
    } else if (coupSuppressed) {
      celebratoryMsg =
          '🛡️ PUČ POTLAČEN! Vrchní guvernér obhájil nadvládu nad okresem a vzpoura byla zažehnána!';
    } else if (stabilizedChronoRiftTitleStr != null) {
      celebratoryMsg =
          '🌌 CHRONO-TRHLINA STABILIZOVÁNA! Časoprostorový anomální portál $stabilizedChronoRiftTitleStr byl úspěšně uzavřen a odměna $chronoRiftRewardCrystalsGained 💎 připsána!';
    } else if (snatchedBeltTitles.isNotEmpty) {
      celebratoryMsg =
          '👑 MISTROVSKÝ PÁS OKRESU VYBOJOVÁN! Porazil jsi soupeře a získal titul: ${snatchedBeltTitles.first} (+100 💎)!';
    } else if (claimedBountyTitles.isNotEmpty) {
      celebratoryMsg =
          '💀 ZÁŠKODNÍK ELIMINOVÁN! Vybral jsi odměnu za dopadení: ${claimedBountyTitles.first} (+$bountyBonusCrystals 💎)!';
    } else if (currentKineticStreakDays >= 3) {
      celebratoryMsg =
          '🔥 KINETICKÉ KOMBO ($currentKineticStreakDays DNÍ, $kineticMultiplier×)! Udržel jsi tréninkovou sérii a získal extra bonus $kineticStreakLevelName!';
    } else if (collectedWorldEventTitles.isNotEmpty) {
      celebratoryMsg =
          '☄️ SVĚTOVÁ ANOMÁLIE SEBRÁNA! Na trase jsi zajistil: ${collectedWorldEventTitles.first} (+$worldEventBonusCrystals 💎)!';
    } else if (isSundayGP) {
      celebratoryMsg =
          '🏆 NEDĚLNÍ GRAND PRIX V PLNÉM PROUDU! Získáváš +200 💎 extra bonus do týdenní ligy!';
    } else if (repelledIncursions.isNotEmpty) {
      celebratoryMsg =
          '🚨 NOUZOVÝ POPLACH ODVRÁCEN! Inkurze úspěšně odražena (${repelledIncursions.first})!';
    } else if (beatenSpeedTraps.isNotEmpty) {
      celebratoryMsg =
          '👑 NOVÝ KRÁL RADARU! Získal jsi korunu a překonal rekord na úseku: ${beatenSpeedTraps.first}!';
    } else if (completedExpeditions.isNotEmpty) {
      celebratoryMsg =
          '🗝️ EXPEDICE DOKONČENA! Prolomil jsi šifru relikviáře: ${completedExpeditions.first}!';
    } else if (forgedRunes.isNotEmpty) {
      celebratoryMsg =
          '💎 KINETICKÁ RUNA VYKOVÁNA! Fyzickým výkonem jsi aktivoval: ${forgedRunes.first}!';
    } else if (leveledUpDoctrines.isNotEmpty) {
      celebratoryMsg =
          '🎖️ POVÝŠENÍ V BOJOVÉ DOKTRÍNĚ! Dosáhl jsi hodnosti ${leveledUpDoctrines.first}!';
    } else if (upgradedDrillStr != null) {
      celebratoryMsg =
          '🌋 GEOTERMÁLNÍ PRŮLOM! Hlubinný vrt prorazil tektonickou vrstvu: $upgradedDrillStr!';
    } else if (harvestedPlasmaCores > 0) {
      celebratoryMsg =
          '🔥 PLAZMOVÉ JÁDRO ZÍSKÁNO! Fyzickým převýšením ${elev.toInt()}m bylo vytěženo vzácné prekurzorové jádro!';
    } else if (calibratedSatellites.isNotEmpty) {
      celebratoryMsg =
          '🛰️ ORBITÁLNÍ SYNCHRONIZACE! Satelit ${calibratedSatellites.first} byl fyzickým tréninkem zkalibrován na oběžné dráze!';
    } else if (upgradedExoModuleNameStr != null) {
      celebratoryMsg =
          '🦾 BIO-MECH MODUL VYLEPŠEN! Kinetický exosuit zkalibroval modul $upgradedExoModuleNameStr na vyšší úroveň!';
    } else if (isExoOverdriveTriggeredNow) {
      celebratoryMsg =
          '⚡ EXOSKELETON OVERDRIVE! Extrémní kinetické přetížení aktivovalo 24h nouzový režim suitu (+100% zisk surovin)!';
    } else if (dreadnoughtAirSupportTriggeredFlag && aeroFuelGainedAmount > 0) {
      celebratoryMsg =
          '🛸 LETECKÉ KRYTÍ AKTIVOVÁNO! Válečná vzducholoď hlídkuje nad sektorem a zajistila vzdušnou převahu (+100 💎)!';
    }

    return ConquestWorkoutDebriefResult(
      distanceKm: distanceKm,
      duration: effectiveDuration,
      avgPaceMinKm: pace,
      elevationGainM: elev,
      kineticFuelHarvested: totalFuelHarvested,
      newFuelPercentage: (100.0 + (cryoFuelBonus > 0 ? 25.0 : 0.0)).clamp(
        0.0,
        150.0,
      ),
      shieldHoursRestored: 48.0,
      repelledSiegeTitles: repelledSieges,
      damagedBossTitles: damagedBosses,
      bossDamageKm: distanceKm,
      completedPatrolTitles: completedPatrols,
      crystalsEarned: totalCrystalsEarned,
      treasuryPtsEarned: effectiveTreasuryPts,
      warChestChargeGained: warChestGain,
      titanBossDefeated: bossDefeated,
      rivalLeadOvertakes: rivalOvertakes,
      unlockedMilestoneTitles: unlockedMilestones,
      discoveredAnomalies: discoveredAnomalies,
      frontlineBreached: frontlineBreached,
      frontlineBreachSector: frontlineBreachSector,
      bonusHarvesterCrystals: harvesterBonusCrystals,
      cryoFuelBonus: cryoFuelBonus,
      resolvedGhostDuel: resolvedGhostDuel,
      speedTrapsBeaten: beatenSpeedTraps,
      incursionsRepelled: repelledIncursions,
      corridorBonusFuel: corridorBonusFuel,
      coupSuppressed: coupSuppressed,
      advancedBiomeTitles: advancedBiomeTitles,
      consumedBoosterTitles: consumedBoosterTitles,
      droneMaintenanceTitles: droneMaintenance,
      completedExpeditionTitles: completedExpeditions,
      fortifiedBannerTitles: fortifiedBanners,
      forgedRuneTitles: forgedRunes,
      damagedCitadelName: damagedCitadelName,
      citadelDamageKm: citadelDamageKm,
      citadelBreached: citadelBreached,
      activeAugmentBonusTitles: activeAugmentBonuses,
      completedOperationName: completedOperationName,
      operationMedalAwarded: operationMedalAwarded,
      doctrineXpGained: doctrineXpGained,
      leveledUpDoctrines: leveledUpDoctrines,
      deliveredConvoyName: deliveredConvoyName,
      convoyRewardCrystals: convoyRewardCrystals,
      convoyIntegrityRemaining: convoyIntegrityRemaining,
      convoyAmbushedLost: convoyAmbushedLost,
      calibratedSatelliteTitles: calibratedSatellites,
      orbitalBonusCrystals: orbitalBonusCrystals,
      geothermalDepthDrilledM: drilledElevM,
      plasmaCoresHarvested: harvestedPlasmaCores,
      upgradedDrillName: upgradedDrillStr,
      hyperloopKmExcavated: excavatedKmThisWorkout,
      completedHyperloopLineName: completedHyperloopLineStr,
      fusionMegawattsGenerated: fusionMegawattsGeneratedThisWorkout,
      triggeredReactorOverdriveName: triggeredReactorOverdriveStr,
      baseConstructionPoints: forwardBasePointsGenerated,
      upgradedBaseName: upgradedForwardBaseStr,
      upgradedBaseTier: upgradedForwardBaseTier,
      wonderProgressContributedKm: wonderProgressContributedKm,
      completedWonderTitle: completedWonderTitleStr,
      stabilizedChronoRiftTitle: stabilizedChronoRiftTitleStr,
      chronoRiftRewardCrystals: chronoRiftRewardCrystalsGained,
      exoChassisXpGained: exoChassisXpGainedAmount,
      upgradedExoModuleName: upgradedExoModuleNameStr,
      isExoOverdriveTriggered: isExoOverdriveTriggeredNow,
      availablePerkDraft: availablePerkDraft,
      collectedWorldEventTitles: collectedWorldEventTitles,
      worldEventBonusCrystals: worldEventBonusCrystals,
      activatedGadgetName: activatedGadgetName,
      hasSundayGrandPrixBonus: isSundayGP,
      kineticStreakDays: currentKineticStreakDays,
      kineticStreakMultiplier: kineticMultiplier,
      kineticStreakLevelName: kineticStreakLevelName,
      appliedBiomeAnomalies: appliedBiomeAnomalies,
      biomeBonusCrystals: biomeBonusCrystals,
      claimedBountyTitles: claimedBountyTitles,
      snatchedBeltTitles: snatchedBeltTitles,
      bountyBonusCrystals: bountyBonusCrystals,
      companionXpGained: companionXpGainedAmount,
      companionLeveledUp: companionLeveledUpFlag,
      companionName: companionNameStr,
      companionLevel: companionLevelNum,
      companionBonusCrystals: companionBonusCrystalsAmount,
      demolishedSabotageTitles: demolishedSabotageTitles,
      sabotageRewardCrystals: sabotageRewardCrystalsAmount,
      flopsGenerated: flopsGeneratedThisWorkout,
      activeDecryptionDiskName: activeDecryptionDiskName,
      activeDecryptionProgress: activeDecryptionProgress,
      diskDecryptedThisWorkout: diskDecryptedThisWorkout,
      decryptedDiskTitle: decryptedDiskTitle,
      decryptedDiskRewardCrystals: decryptedDiskRewardCrystals,
      contrabandHarvestedCount: contrabandHarvestedCount,
      completedSmugglerContractTitle: completedSmugglerContractTitleStr,
      blackMarketRewardCrystals: blackMarketRewardCrystalsGained,
      aeroFuelGained: aeroFuelGainedAmount,
      flightDistanceKm: flightDistanceKmAmount,
      dreadnoughtAirSupportTriggered: dreadnoughtAirSupportTriggeredFlag,
      completedDirectiveTitle: completedDirectiveTitleStr,
      warCouncilRewardCrystals: warCouncilRewardCrystalsGained,
      researchPointsGained: researchPointsGainedAmount,
      gloryPointsGained: gloryPointsGainedAmount,
      mechCoreChargeGained: mechCoreChargeGainedAmount,
      defeatedArenaChampionName: defeatedArenaChampionNameStr,
      completedTechTitle: completedTechTitleStr,
      celebratoryMessage: celebratoryMsg,
    );
  }
}

class _SeasonBounds {
  final DateTime start;
  final DateTime end;
  final int index;

  const _SeasonBounds({
    required this.start,
    required this.end,
    required this.index,
  });
}

class _ConquestTier {
  final String label;
  final int minScore;
  final String? nextLabel;

  const _ConquestTier({
    required this.label,
    required this.minScore,
    required this.nextLabel,
  });

  String seasonLabel(int seasonIndex) => 'Conquest Season $seasonIndex';
}
