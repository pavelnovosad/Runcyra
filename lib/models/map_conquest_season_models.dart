import 'territory_conquest_milestones.dart';
export 'territory_conquest_milestones.dart';

class ConquestSector {
  final String id;
  final String name;
  final double controlPercentage; // 0 - 100%
  final int activeRuns;
  final DateTime? lastRunAt;
  final String colorHex;
  final String
  status; // e.g. 'Svrchovaná bašta', 'Plná kontrola', 'Oslabeno', 'Kritický rozpad', 'Neobsazeno'
  final int decayDaysRemaining; // Days remaining in the decay window
  final String biomeType;
  final bool isFortified;
  final DateTime? fortifiedUntil;
  final int strategicDividendYield;
  final bool isOverlordActive;
  final String? overlordTitle;
  final ConquestSectorGuardian? guardian;
  final bool isBesieged;
  final ConquestFactionSiege? activeSiege;

  const ConquestSector({
    required this.name,
    required this.controlPercentage,
    required this.activeRuns,
    required this.lastRunAt,
    required this.colorHex,
    required this.status,
    required this.decayDaysRemaining,
    this.id = '',
    this.biomeType = 'Metropolitní distrikt',
    this.isFortified = false,
    this.fortifiedUntil,
    this.strategicDividendYield = 120,
    this.isOverlordActive = false,
    this.overlordTitle,
    this.guardian,
    this.isBesieged = false,
    this.activeSiege,
  });

  ConquestSector copyWith({
    String? id,
    String? name,
    double? controlPercentage,
    int? activeRuns,
    DateTime? lastRunAt,
    String? colorHex,
    String? status,
    int? decayDaysRemaining,
    String? biomeType,
    bool? isFortified,
    DateTime? fortifiedUntil,
    int? strategicDividendYield,
    bool? isOverlordActive,
    String? overlordTitle,
    ConquestSectorGuardian? guardian,
    bool? isBesieged,
    ConquestFactionSiege? activeSiege,
  }) {
    return ConquestSector(
      id: id ?? this.id,
      name: name ?? this.name,
      controlPercentage: controlPercentage ?? this.controlPercentage,
      activeRuns: activeRuns ?? this.activeRuns,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      colorHex: colorHex ?? this.colorHex,
      status: status ?? this.status,
      decayDaysRemaining: decayDaysRemaining ?? this.decayDaysRemaining,
      biomeType: biomeType ?? this.biomeType,
      isFortified: isFortified ?? this.isFortified,
      fortifiedUntil: fortifiedUntil ?? this.fortifiedUntil,
      strategicDividendYield:
          strategicDividendYield ?? this.strategicDividendYield,
      isOverlordActive: isOverlordActive ?? this.isOverlordActive,
      overlordTitle: overlordTitle ?? this.overlordTitle,
      guardian: guardian ?? this.guardian,
      isBesieged: isBesieged ?? this.isBesieged,
      activeSiege: activeSiege ?? this.activeSiege,
    );
  }
}

class MapConquestSeasonSnapshot {
  final String seasonLabel;
  final DateTime seasonStart;
  final DateTime seasonEnd;
  final String resetLabel;
  final String scopeLabel;
  final int routeCount;
  final int activeDays;
  final int capturedHexes;
  final int filledAreas;
  final double distanceKm;
  final double controlledAreaKm2;
  final int conquestScore;
  final String tierLabel;
  final String summary;
  final String clubHook;
  final String nextMission;
  final String rewardHeadline;
  final String nextRewardLabel;
  final double nextRewardProgress;
  final List<String> rewardSignals;
  final List<ConquestSector> sectors;

  // Rich area conquest milestones, relics & tactical systems
  final List<TerritoryMilestone> milestones;
  final List<ConquestRelic> relics;
  final List<ConquestTacticalMission> tacticalMissions;
  final ConquestDominanceRank dominanceRank;
  final int completedMilestonesCount;
  final int totalMilestonesCount;
  final double milestonesProgress;
  final bool hasQuadraticDominance;
  final int fortifiedSectorsCount;
  final int unclaimedMilestonesCount;
  final List<ConquestSectorGuardian> sectorGuardians;
  final List<ConquestSupplyDrop> supplyDrops;
  final ConquestWarChest warChest;
  final int nanoCrystalsBalance;
  final int defeatedGuardiansCount;
  final int availableSupplyDropsCount;
  final List<ConquestFactionSiege> sieges;
  final List<ConquestHardcoreContract> contracts;
  final List<ConquestTitanBoss> titanBosses;
  final int activeSiegesCount;
  final int acceptedContractsCount;
  final ConquestKineticBattery battery;
  final List<ConquestDailyPatrol> dailyPatrols;
  final List<ConquestLocalRival> localRivals;
  final Map<String, ConquestHexBuilding> hexBuildings;
  final List<ConquestDistrictAnomaly> districtAnomalies;
  final List<ConquestFrontlineSector> frontlineSectors;
  final ConquestGhostDuel? activeGhostDuel;
  final List<ConquestSpeedTrap> speedTraps;
  final List<ConquestPowerGridLink> powerGridLinks;
  final List<ConquestEmergencyIncursion> emergencyIncursions;
  final ConquestDistrictGovernor districtGovernor;
  final List<ConquestNaniteBooster> naniteBoosters;
  final List<ConquestBiomeMastery> biomeMasteries;
  final List<ConquestPatrolDrone> patrolDrones;
  final List<ConquestExpedition> expeditions;
  final List<ConquestWarBanner> warBanners;
  final List<ConquestKineticRune> kineticRunes;
  final List<ConquestCitadelRaid> citadelRaids;
  final List<ConquestCyberAugment> cyberAugments;
  final List<ConquestSpecialOperation> specialOperations;
  final List<ConquestCombatDoctrine> combatDoctrines;
  final List<ConquestSupplyConvoy> supplyConvoys;
  final List<ConquestOrbitalSatellite> orbitalSatellites;
  final List<ConquestGeothermalDrill> geothermalDrills;
  final List<ConquestHyperloopLine> hyperloopLines;
  final List<ConquestFusionReactor> fusionReactors;
  final List<ConquestForwardBase> forwardBases;
  final List<ConquestRegionalWonder> regionalWonders;
  final List<ConquestChronoRift> chronoRifts;
  final ConquestExoChassis? exoChassis;
  final List<ConquestTacticalGadget> tacticalGadgets;
  final List<ConquestRoguelitePerkCard> activePerkCards;
  final List<ConquestWorldEvent> worldEvents;
  final ConquestSundayGrandPrixState grandPrixState;
  final ConquestKineticComboState kineticComboState;
  final List<ConquestSectorBiomeAnomaly> sectorAnomalies;
  final List<ConquestBountyContract> activeBounties;
  final List<ConquestDistrictBelt> districtBelts;
  final List<ConquestCompanion> companions;
  final List<ConquestSabotageTarget> sabotageTargets;
  final List<ConquestDecryptionDisk> decryptionDisks;
  final ConquestDecryptionTerminalState decryptionTerminal;
  final ConquestBlackMarketState blackMarket;
  final ConquestWarCouncilState warCouncil;
  final ConquestApexExpansionState apexState;

  const MapConquestSeasonSnapshot({
    required this.seasonLabel,
    required this.seasonStart,
    required this.seasonEnd,
    required this.resetLabel,
    required this.scopeLabel,
    required this.routeCount,
    required this.activeDays,
    required this.capturedHexes,
    required this.filledAreas,
    required this.distanceKm,
    required this.controlledAreaKm2,
    required this.conquestScore,
    required this.tierLabel,
    required this.summary,
    required this.clubHook,
    required this.nextMission,
    required this.rewardHeadline,
    required this.nextRewardLabel,
    required this.nextRewardProgress,
    required this.rewardSignals,
    required this.sectors,
    this.milestones = const [],
    this.relics = const [],
    this.tacticalMissions = const [],
    this.dominanceRank = const ConquestDominanceRank.defaultRank(),
    this.completedMilestonesCount = 0,
    this.totalMilestonesCount = 0,
    this.milestonesProgress = 0.0,
    this.hasQuadraticDominance = false,
    this.fortifiedSectorsCount = 0,
    this.unclaimedMilestonesCount = 0,
    this.sectorGuardians = const [],
    this.supplyDrops = const [],
    this.warChest = const ConquestWarChest(),
    this.nanoCrystalsBalance = 320,
    this.defeatedGuardiansCount = 0,
    this.availableSupplyDropsCount = 0,
    this.sieges = const [],
    this.contracts = const [],
    this.titanBosses = const [],
    this.activeSiegesCount = 0,
    this.acceptedContractsCount = 0,
    this.battery = const ConquestKineticBattery(),
    this.dailyPatrols = const [],
    this.localRivals = const [],
    this.hexBuildings = const {},
    this.districtAnomalies = const [],
    this.frontlineSectors = const [],
    this.activeGhostDuel,
    this.speedTraps = const [],
    this.powerGridLinks = const [],
    this.emergencyIncursions = const [],
    this.districtGovernor = const ConquestDistrictGovernor(),
    this.naniteBoosters = const [],
    this.biomeMasteries = const [],
    this.patrolDrones = const [],
    this.expeditions = const [],
    this.warBanners = const [],
    this.kineticRunes = const [],
    this.citadelRaids = const [],
    this.cyberAugments = const [],
    this.specialOperations = const [],
    this.combatDoctrines = const [],
    this.supplyConvoys = const [],
    this.orbitalSatellites = const [],
    this.geothermalDrills = const [],
    this.hyperloopLines = const [],
    this.fusionReactors = const [],
    this.forwardBases = const [],
    this.regionalWonders = const [],
    this.chronoRifts = const [],
    this.exoChassis,
    this.tacticalGadgets = const [],
    this.activePerkCards = const [],
    this.worldEvents = const [],
    this.grandPrixState = const ConquestSundayGrandPrixState(),
    this.kineticComboState = const ConquestKineticComboState(),
    this.sectorAnomalies = const [],
    this.activeBounties = const [],
    this.districtBelts = const [],
    this.companions = const [],
    this.sabotageTargets = const [],
    this.decryptionDisks = const [],
    this.decryptionTerminal = const ConquestDecryptionTerminalState(),
    this.blackMarket = const ConquestBlackMarketState(),
    this.warCouncil = const ConquestWarCouncilState(),
    this.apexState = const ConquestApexExpansionState(),
  });

  int get hexBuildingsCount => hexBuildings.length;
  int get plantedBannersCount => warBanners.length;
  double get averageBannerDefenseBoost => warBanners.isEmpty
      ? 1.0
      : warBanners.fold<double>(
              0.0,
              (acc, b) => acc + (b.defenseMultiplier - 1.0),
            ) /
            warBanners.length;
  int get discoveredAnomaliesCount =>
      districtAnomalies.where((a) => a.isDiscovered).length;
  int get totalAnomaliesCount => districtAnomalies.length;
  double get anomalyDiscoveryProgress => totalAnomaliesCount > 0
      ? (discoveredAnomaliesCount / totalAnomaliesCount)
      : 0.0;
  bool get hasCriticalFrontline => frontlineSectors.any((s) => s.isCritical);
  bool get hasActiveGhostDuel => activeGhostDuel != null;
  int get speedTrapsCrownedCount =>
      speedTraps.where((s) => s.isPlayerCrownChampion).length;
  int get activeIncursionsCount =>
      emergencyIncursions.where((i) => !i.isRepelled && !i.isFailed).length;
  int get activePowerGridLinksCount =>
      powerGridLinks.where((p) => p.isActive).length;
  bool get isGovernorUnderThreat => districtGovernor.isUnderThreat;
  int get activeBoostersCount => naniteBoosters.where((b) => b.isActive).length;
  int get totalBiomeMasteryLevel =>
      biomeMasteries.fold<int>(0, (sum, b) => sum + b.level);
  int get nanoCrystals => nanoCrystalsBalance;
  int get forgedRunesCount => kineticRunes.where((r) => r.isForged).length;
  int get socketedRunesCount => kineticRunes.where((r) => r.isSocketed).length;
  ConquestCitadelRaid? get activeCitadelRaid {
    for (final c in citadelRaids) {
      if (c.isActiveRaidTarget) return c;
    }
    for (final c in citadelRaids) {
      if (!c.isBreached) return c;
    }
    return citadelRaids.isNotEmpty ? citadelRaids.first : null;
  }

  int get breachedCitadelsCount =>
      citadelRaids.where((c) => c.isBreached).length;
  int get activeCitadelsCount =>
      citadelRaids.where((c) => !c.isBreached).length;
  int get installedAugmentsCount =>
      cyberAugments.where((a) => a.isInstalled).length;
  int get availableAugmentsCount =>
      cyberAugments.where((a) => !a.isInstalled).length;
  ConquestSpecialOperation? get activeSpecialOperation {
    for (final op in specialOperations) {
      if (op.isActive && !op.isCompleted) return op;
    }
    return null;
  }

  int get completedSpecialOperationsCount =>
      specialOperations.where((o) => o.isCompleted).length;
  int get totalDoctrineLevel =>
      combatDoctrines.fold<int>(0, (acc, d) => acc + d.level);
  int get maxedDoctrinesCount =>
      combatDoctrines.where((d) => d.isMaxLevel).length;

  MapConquestSeasonSnapshot copyWith({
    String? seasonLabel,
    DateTime? seasonStart,
    DateTime? seasonEnd,
    String? resetLabel,
    String? scopeLabel,
    int? routeCount,
    int? activeDays,
    int? capturedHexes,
    int? filledAreas,
    double? distanceKm,
    double? controlledAreaKm2,
    int? conquestScore,
    String? tierLabel,
    String? summary,
    String? clubHook,
    String? nextMission,
    String? rewardHeadline,
    String? nextRewardLabel,
    double? nextRewardProgress,
    List<String>? rewardSignals,
    List<ConquestSector>? sectors,
    List<TerritoryMilestone>? milestones,
    List<ConquestRelic>? relics,
    List<ConquestTacticalMission>? tacticalMissions,
    ConquestDominanceRank? dominanceRank,
    int? completedMilestonesCount,
    int? totalMilestonesCount,
    double? milestonesProgress,
    bool? hasQuadraticDominance,
    int? fortifiedSectorsCount,
    int? unclaimedMilestonesCount,
    List<ConquestSectorGuardian>? sectorGuardians,
    List<ConquestSupplyDrop>? supplyDrops,
    ConquestWarChest? warChest,
    int? nanoCrystalsBalance,
    int? defeatedGuardiansCount,
    int? availableSupplyDropsCount,
    List<ConquestFactionSiege>? sieges,
    List<ConquestHardcoreContract>? contracts,
    List<ConquestTitanBoss>? titanBosses,
    int? activeSiegesCount,
    int? acceptedContractsCount,
    ConquestKineticBattery? battery,
    List<ConquestDailyPatrol>? dailyPatrols,
    List<ConquestLocalRival>? localRivals,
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
    return MapConquestSeasonSnapshot(
      seasonLabel: seasonLabel ?? this.seasonLabel,
      seasonStart: seasonStart ?? this.seasonStart,
      seasonEnd: seasonEnd ?? this.seasonEnd,
      resetLabel: resetLabel ?? this.resetLabel,
      scopeLabel: scopeLabel ?? this.scopeLabel,
      routeCount: routeCount ?? this.routeCount,
      activeDays: activeDays ?? this.activeDays,
      capturedHexes: capturedHexes ?? this.capturedHexes,
      filledAreas: filledAreas ?? this.filledAreas,
      distanceKm: distanceKm ?? this.distanceKm,
      controlledAreaKm2: controlledAreaKm2 ?? this.controlledAreaKm2,
      conquestScore: conquestScore ?? this.conquestScore,
      tierLabel: tierLabel ?? this.tierLabel,
      summary: summary ?? this.summary,
      clubHook: clubHook ?? this.clubHook,
      nextMission: nextMission ?? this.nextMission,
      rewardHeadline: rewardHeadline ?? this.rewardHeadline,
      nextRewardLabel: nextRewardLabel ?? this.nextRewardLabel,
      nextRewardProgress: nextRewardProgress ?? this.nextRewardProgress,
      rewardSignals: rewardSignals ?? this.rewardSignals,
      sectors: sectors ?? this.sectors,
      milestones: milestones ?? this.milestones,
      relics: relics ?? this.relics,
      tacticalMissions: tacticalMissions ?? this.tacticalMissions,
      dominanceRank: dominanceRank ?? this.dominanceRank,
      completedMilestonesCount:
          completedMilestonesCount ?? this.completedMilestonesCount,
      totalMilestonesCount: totalMilestonesCount ?? this.totalMilestonesCount,
      milestonesProgress: milestonesProgress ?? this.milestonesProgress,
      hasQuadraticDominance:
          hasQuadraticDominance ?? this.hasQuadraticDominance,
      fortifiedSectorsCount:
          fortifiedSectorsCount ?? this.fortifiedSectorsCount,
      unclaimedMilestonesCount:
          unclaimedMilestonesCount ?? this.unclaimedMilestonesCount,
      sectorGuardians: sectorGuardians ?? this.sectorGuardians,
      supplyDrops: supplyDrops ?? this.supplyDrops,
      warChest: warChest ?? this.warChest,
      nanoCrystalsBalance: nanoCrystalsBalance ?? this.nanoCrystalsBalance,
      defeatedGuardiansCount:
          defeatedGuardiansCount ?? this.defeatedGuardiansCount,
      availableSupplyDropsCount:
          availableSupplyDropsCount ?? this.availableSupplyDropsCount,
      sieges: sieges ?? this.sieges,
      contracts: contracts ?? this.contracts,
      titanBosses: titanBosses ?? this.titanBosses,
      activeSiegesCount: activeSiegesCount ?? this.activeSiegesCount,
      acceptedContractsCount:
          acceptedContractsCount ?? this.acceptedContractsCount,
      battery: battery ?? this.battery,
      dailyPatrols: dailyPatrols ?? this.dailyPatrols,
      localRivals: localRivals ?? this.localRivals,
      hexBuildings: hexBuildings ?? this.hexBuildings,
      districtAnomalies: districtAnomalies ?? this.districtAnomalies,
      frontlineSectors: frontlineSectors ?? this.frontlineSectors,
      activeGhostDuel: activeGhostDuel ?? this.activeGhostDuel,
      speedTraps: speedTraps ?? this.speedTraps,
      powerGridLinks: powerGridLinks ?? this.powerGridLinks,
      emergencyIncursions: emergencyIncursions ?? this.emergencyIncursions,
      districtGovernor: districtGovernor ?? this.districtGovernor,
      naniteBoosters: naniteBoosters ?? this.naniteBoosters,
      biomeMasteries: biomeMasteries ?? this.biomeMasteries,
      patrolDrones: patrolDrones ?? this.patrolDrones,
      expeditions: expeditions ?? this.expeditions,
      warBanners: warBanners ?? this.warBanners,
      kineticRunes: kineticRunes ?? this.kineticRunes,
      citadelRaids: citadelRaids ?? this.citadelRaids,
      cyberAugments: cyberAugments ?? this.cyberAugments,
      specialOperations: specialOperations ?? this.specialOperations,
      combatDoctrines: combatDoctrines ?? this.combatDoctrines,
      supplyConvoys: supplyConvoys ?? this.supplyConvoys,
      orbitalSatellites: orbitalSatellites ?? this.orbitalSatellites,
      geothermalDrills: geothermalDrills ?? this.geothermalDrills,
      hyperloopLines: hyperloopLines ?? this.hyperloopLines,
      fusionReactors: fusionReactors ?? this.fusionReactors,
      forwardBases: forwardBases ?? this.forwardBases,
      regionalWonders: regionalWonders ?? this.regionalWonders,
      chronoRifts: chronoRifts ?? this.chronoRifts,
      exoChassis: exoChassis ?? this.exoChassis,
      tacticalGadgets: tacticalGadgets ?? this.tacticalGadgets,
      activePerkCards: activePerkCards ?? this.activePerkCards,
      worldEvents: worldEvents ?? this.worldEvents,
      grandPrixState: grandPrixState ?? this.grandPrixState,
      kineticComboState: kineticComboState ?? this.kineticComboState,
      sectorAnomalies: sectorAnomalies ?? this.sectorAnomalies,
      activeBounties: activeBounties ?? this.activeBounties,
      districtBelts: districtBelts ?? this.districtBelts,
      companions: companions ?? this.companions,
      sabotageTargets: sabotageTargets ?? this.sabotageTargets,
      decryptionDisks: decryptionDisks ?? this.decryptionDisks,
      decryptionTerminal: decryptionTerminal ?? this.decryptionTerminal,
      blackMarket: blackMarket ?? this.blackMarket,
      warCouncil: warCouncil ?? this.warCouncil,
      apexState: apexState ?? this.apexState,
    );
  }

  int get activeAirborneDronesCount =>
      patrolDrones.where((d) => d.isAirborne && !d.isEmergencyLanded).length;
  int get emergencyLandedDronesCount =>
      patrolDrones.where((d) => d.isEmergencyLanded).length;
  int get completedExpeditionsCount =>
      expeditions.where((e) => e.isCompleted).length;
  int get unclaimedExpeditionsCount =>
      expeditions.where((e) => e.isCompleted && !e.isClaimed).length;
  ConquestSupplyConvoy? get activeSupplyConvoy {
    for (final c in supplyConvoys) {
      if (c.isActive) return c;
    }
    return null;
  }

  int get deliveredConvoysCount =>
      supplyConvoys.where((c) => c.isDelivered).length;
  int get readyConvoysCount => supplyConvoys.where((c) => c.canDispatch).length;
  int get operationalSatellitesCount =>
      orbitalSatellites.where((s) => s.isActiveOperational).length;
  bool get hasOrbitalStrikeAvailable =>
      orbitalSatellites.any((s) => s.isActiveOperational && s.hasStrikeReady);
  ConquestOrbitalSatellite? get activeStrikeSatellite {
    for (final s in orbitalSatellites) {
      if (s.isActiveOperational && s.hasStrikeReady) return s;
    }
    return null;
  }

  double get totalDrilledDepthMeters => geothermalDrills.fold<double>(
    0.0,
    (acc, d) => acc + d.currentDepthMeters,
  );
  int get deepCoreExtractorsCount =>
      geothermalDrills.where((d) => d.tier >= 3).length;
  int get totalPlasmaCoresAvailable =>
      geothermalDrills.fold<int>(0, (acc, d) => acc + d.plasmaCoresExtracted);
  bool get hasPlasmaToVent =>
      geothermalDrills.any((d) => d.plasmaCoresExtracted > 0 || d.isOverheated);
  int get operationalHyperloopLinesCount =>
      hyperloopLines.where((l) => l.isOperational).length;
  double get totalHyperloopExcavatedKm =>
      hyperloopLines.fold<double>(0.0, (acc, l) => acc + l.excavatedLengthKm);
  bool get hasHyperloopReadyToDispatch =>
      hyperloopLines.any((l) => l.isOperational);
  ConquestHyperloopLine? get activeExcavationHyperloopLine {
    for (final l in hyperloopLines) {
      if (!l.isOperational) return l;
    }
    return hyperloopLines.isNotEmpty ? hyperloopLines.first : null;
  }

  int get activeOverdriveReactorsCount =>
      fusionReactors.where((r) => r.isOverdriveActive).length;
  double get totalFusionMegawatts =>
      fusionReactors.fold<double>(0.0, (acc, r) => acc + r.outputMegawatts);
  bool get hasReactorReadyForSurge =>
      fusionReactors.any((r) => r.isReadyForSurge);
  ConquestFusionReactor? get primaryFusionReactor {
    for (final r in fusionReactors) {
      if (r.isReadyForSurge) return r;
    }
    for (final r in fusionReactors) {
      if (!r.isOverdriveActive) return r;
    }
    return fusionReactors.isNotEmpty ? fusionReactors.first : null;
  }

  int get upgradedBasesCount => forwardBases.where((b) => b.tier > 1).length;
  int get readyToUpgradeBasesCount =>
      forwardBases.where((b) => b.isReadyToUpgrade).length;
  bool get hasBaseReadyToUpgrade => forwardBases.any((b) => b.isReadyToUpgrade);
  int get totalBaseGarrisonDefenders =>
      forwardBases.fold<int>(0, (acc, b) => acc + b.garrisonStrength);
  int get totalBaseDailyDividends =>
      forwardBases.fold<int>(0, (acc, b) => acc + b.dailyYieldNanoCrystals);
  ConquestForwardBase? get primaryForwardBase {
    for (final b in forwardBases) {
      if (b.isReadyToUpgrade) return b;
    }
    for (final b in forwardBases) {
      if (!b.isMaxTier) return b;
    }
    return forwardBases.isNotEmpty ? forwardBases.first : null;
  }

  int get completedWondersCount =>
      regionalWonders.where((w) => w.isCompleted).length;
  int get underConstructionWondersCount =>
      regionalWonders.where((w) => !w.isCompleted).length;
  bool get hasAnyWonderCompleted => regionalWonders.any((w) => w.isCompleted);
  bool get hasWonderReadyToComplete =>
      regionalWonders.any((w) => w.isReadyToComplete);
  ConquestRegionalWonder? get primaryRegionalWonder {
    for (final w in regionalWonders) {
      if (w.isReadyToComplete) return w;
    }
    for (final w in regionalWonders) {
      if (!w.isCompleted) return w;
    }
    return regionalWonders.isNotEmpty ? regionalWonders.first : null;
  }

  int get activeChronoRiftsCount => chronoRifts.where((r) => r.isActive).length;
  int get stabilizedChronoRiftsCount =>
      chronoRifts.where((r) => r.isStabilized).length;
  bool get hasActiveChronoRift => chronoRifts.any((r) => r.isActive);
  ConquestChronoRift? get primaryChronoRift {
    for (final r in chronoRifts) {
      if (r.isActive) return r;
    }
    for (final r in chronoRifts) {
      if (r.isStabilized) return r;
    }
    return chronoRifts.isNotEmpty ? chronoRifts.first : null;
  }

  int get exoChassisTier => exoChassis?.tier ?? 1;
  String get exoChassisTierTitle => exoChassis?.tierTitle ?? 'Apex-Scout Mk.I';
  bool get hasExoOverdriveActive =>
      exoChassis?.isOverdriveCurrentlyActive ?? false;
  int get installedPlasmaCoresCount => exoChassis?.plasmaCoresInstalled ?? 0;
  int get totalExoModuleLevels => exoChassis?.totalModuleLevels ?? 4;

  int get activeGadgetsCount =>
      tacticalGadgets.where((g) => g.isCurrentlyActive).length;
  ConquestTacticalGadget? get primaryActiveGadget {
    for (final g in tacticalGadgets) {
      if (g.isCurrentlyActive) return g;
    }
    return null;
  }

  int get activePerksCount =>
      activePerkCards.where((p) => p.isCurrentlyActive).length;
  List<ConquestRoguelitePerkCard> get activeDraftedPerks =>
      activePerkCards.where((p) => p.isCurrentlyActive).toList();

  int get activeWorldEventsCount => worldEvents.where((e) => e.isActive).length;
  List<ConquestWorldEvent> get liveWorldEvents =>
      worldEvents.where((e) => e.isActive).toList();

  bool get isSundayGrandPrixActive => grandPrixState.isActive;

  bool get hasActiveKineticCombo => kineticComboState.isComboActive;
  int get currentKineticStreakDays => kineticComboState.currentStreakDays;
  double get kineticComboMultiplier => kineticComboState.multiplier;
  int get activeSectorAnomaliesCount =>
      sectorAnomalies.where((a) => a.isActive).length;
  List<ConquestSectorBiomeAnomaly> get liveSectorAnomalies =>
      sectorAnomalies.where((a) => a.isActive).toList();

  int get availableBountiesCount =>
      activeBounties.where((b) => b.isActive).length;
  List<ConquestBountyContract> get liveBounties =>
      activeBounties.where((b) => b.isActive).toList();
  int get playerHeldBeltsCount =>
      districtBelts.where((b) => b.isPlayerHolder).length;
  int get totalDistrictBeltsCount => districtBelts.length;
  List<ConquestDistrictBelt> get playerBelts =>
      districtBelts.where((b) => b.isPlayerHolder).toList();
  bool get hasClaimableBeltDividends =>
      districtBelts.any((b) => b.canClaimDividend());

  ConquestCompanion? get activeCompanion {
    for (final c in companions) {
      if (c.isActive) return c;
    }
    return companions.isNotEmpty ? companions.first : null;
  }

  int get activeCompanionsCount => companions.length;
  int get activeSabotageCount =>
      sabotageTargets.where((s) => !s.isDemolished).length;
  List<ConquestSabotageTarget> get liveSabotageTargets =>
      sabotageTargets.where((s) => !s.isDemolished).toList();
  int get demolishedSabotageCount =>
      sabotageTargets.where((s) => s.isDemolished).length;

  ConquestDecryptionDisk? get activeDecryptionDisk {
    for (final d in decryptionDisks) {
      if (d.isSlotActive && !d.isFullyDecrypted) return d;
    }
    return null;
  }

  int get decryptedDisksCount =>
      decryptionDisks.where((d) => d.isFullyDecrypted).length;
  int get pendingDisksCount =>
      decryptionDisks.where((d) => !d.isFullyDecrypted).length;
  List<String> get unlockedPassiveBuffs => decryptionDisks
      .where((d) => d.isFullyDecrypted)
      .map((d) => d.passiveBuffDescription)
      .toList();
  bool isTerminalOverclocked([DateTime? now]) =>
      decryptionTerminal.isOverclockActive(now);

  int get blackMarketTokens => blackMarket.blackTokens;
  int get blackMarketOutpostLevel => blackMarket.outpostLevel;
  String get blackMarketOutpostName => blackMarket.outpostLevelName;
  int get availableBlackMarketItemsCount => blackMarket.availableItemsCount;
  int get activeSmugglerContractsCount => blackMarket.activeContractsCount;
  List<ConquestBlackMarketItem> get liveBlackMarketItems => blackMarket.items;
  List<ConquestSmugglerContract> get liveSmugglerContracts =>
      blackMarket.contracts;

  ConquestSkyDreadnought get skyDreadnought => warCouncil.dreadnought;
  String get dreadnoughtName => warCouncil.dreadnought.name;
  int get dreadnoughtHullPercent => warCouncil.dreadnought.hullPercent;
  int get dreadnoughtFuelPercent => warCouncil.dreadnought.fuelPercent;
  String get dreadnoughtStationedSector =>
      warCouncil.dreadnought.stationedSectorId;
  String get dreadnoughtStationedSectorName =>
      warCouncil.dreadnought.stationedSectorName;
  bool get isDreadnoughtAirCoverActive =>
      warCouncil.dreadnought.isAirCoverActive;
  bool get isDreadnoughtBombardmentReady =>
      warCouncil.dreadnought.isBombardmentReady;
  int get dreadnoughtBombardmentDamage =>
      warCouncil.dreadnought.bombardmentDamage;
  int get commandMedals => warCouncil.commandMedals;
  int get militaryRankLevel => warCouncil.militaryRankLevel;
  String get militaryRankTitle => warCouncil.militaryRankTitle;
  int get activeWarDirectivesCount => warCouncil.activeDirectivesCount;
  int get completedWarDirectivesCount => warCouncil.completedDirectivesCount;
  List<ConquestWarDirective> get liveWarDirectives => warCouncil.directives;

  ConquestApexExpansionState get apexExpansion => apexState;
  ConquestResearchAcademyState get researchAcademy => apexState.academy;
  int get researchPoints => apexState.academy.researchPoints;
  int get unlockedTechsCount => apexState.academy.unlockedCount;
  ConquestTechNode? get activeResearchNode => apexState.academy.activeNode;
  ConquestColiseumState get coliseum => apexState.coliseum;
  int get coliseumGlory => apexState.coliseum.gloryPoints;
  int get coliseumDivisionTier => apexState.coliseum.currentDivisionTier;
  String get coliseumDivisionTitle => apexState.coliseum.divisionTitle;
  int get defeatedColiseumChampionsCount => apexState.coliseum.defeatedCount;
  ConquestArenaChampion? get activeColiseumChallenger =>
      apexState.coliseum.activeChallenger;
  ConquestTitanMechState get titanMech => apexState.mech;
  int get titanMechPowerCoreCharge => apexState.mech.powerCoreCharge;
  bool get isTitanMechDeployed => apexState.mech.isDeployed;
  String? get titanMechDeployedSectorName => apexState.mech.deployedSectorName;
  bool get isTitanMechOverdriveReady => apexState.mech.isOverdriveReady;
}
