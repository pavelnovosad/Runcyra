import 'dart:math' as math;

enum TerritoryMilestoneCategory {
  area,
  sectors,
  tactical,
  endurance;

  String get label {
    switch (this) {
      case TerritoryMilestoneCategory.area:
        return 'Plocha & Hexy';
      case TerritoryMilestoneCategory.sectors:
        return 'Sektory & Bašty';
      case TerritoryMilestoneCategory.tactical:
        return 'Taktika & Frakce';
      case TerritoryMilestoneCategory.endurance:
        return 'Série & Vytrvalost';
    }
  }

  String get shortLabel {
    switch (this) {
      case TerritoryMilestoneCategory.area:
        return 'Plocha';
      case TerritoryMilestoneCategory.sectors:
        return 'Sektory';
      case TerritoryMilestoneCategory.tactical:
        return 'Taktika';
      case TerritoryMilestoneCategory.endurance:
        return 'Série';
    }
  }
}

enum MilestoneBadgeTier {
  bronze,
  silver,
  gold,
  diamond,
  apex;

  String get label {
    switch (this) {
      case MilestoneBadgeTier.bronze:
        return 'Bronz';
      case MilestoneBadgeTier.silver:
        return 'Stříbro';
      case MilestoneBadgeTier.gold:
        return 'Zlato';
      case MilestoneBadgeTier.diamond:
        return 'Diamant';
      case MilestoneBadgeTier.apex:
        return 'Apex';
    }
  }

  String get colorHex {
    switch (this) {
      case MilestoneBadgeTier.bronze:
        return '#CD7F32';
      case MilestoneBadgeTier.silver:
        return '#E2E8F0';
      case MilestoneBadgeTier.gold:
        return '#FFD700';
      case MilestoneBadgeTier.diamond:
        return '#38BDF8';
      case MilestoneBadgeTier.apex:
        return '#EC4899';
    }
  }
}

class TerritoryMilestone {
  final String id;
  final String title;
  final String description;
  final TerritoryMilestoneCategory category;
  final MilestoneBadgeTier tier;
  final double currentValue;
  final double targetValue;
  final String unit;
  final bool isClaimed;
  final int rewardDividendPts;
  final String rewardPerk;
  final DateTime? unlockedAt;

  const TerritoryMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.tier,
    required this.currentValue,
    required this.targetValue,
    required this.unit,
    this.isClaimed = false,
    required this.rewardDividendPts,
    required this.rewardPerk,
    this.unlockedAt,
  });

  bool get isCompleted => currentValue >= targetValue;

  double get progressRatio =>
      targetValue <= 0 ? 1.0 : (currentValue / targetValue).clamp(0.0, 1.0);

  TerritoryMilestone copyWith({
    String? id,
    String? title,
    String? description,
    TerritoryMilestoneCategory? category,
    MilestoneBadgeTier? tier,
    double? currentValue,
    double? targetValue,
    String? unit,
    bool? isClaimed,
    int? rewardDividendPts,
    String? rewardPerk,
    DateTime? unlockedAt,
  }) {
    return TerritoryMilestone(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      tier: tier ?? this.tier,
      currentValue: currentValue ?? this.currentValue,
      targetValue: targetValue ?? this.targetValue,
      unit: unit ?? this.unit,
      isClaimed: isClaimed ?? this.isClaimed,
      rewardDividendPts: rewardDividendPts ?? this.rewardDividendPts,
      rewardPerk: rewardPerk ?? this.rewardPerk,
      unlockedAt: unlockedAt ?? this.unlockedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category.name,
      'tier': tier.name,
      'currentValue': currentValue,
      'targetValue': targetValue,
      'unit': unit,
      'isClaimed': isClaimed,
      'rewardDividendPts': rewardDividendPts,
      'rewardPerk': rewardPerk,
      'unlockedAt': unlockedAt?.toIso8601String(),
    };
  }

  factory TerritoryMilestone.fromJson(Map<String, dynamic> json) {
    return TerritoryMilestone(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      category: TerritoryMilestoneCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => TerritoryMilestoneCategory.area,
      ),
      tier: MilestoneBadgeTier.values.firstWhere(
        (t) => t.name == json['tier'],
        orElse: () => MilestoneBadgeTier.bronze,
      ),
      currentValue: (json['currentValue'] as num?)?.toDouble() ?? 0.0,
      targetValue: (json['targetValue'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit'] as String? ?? '',
      isClaimed: json['isClaimed'] as bool? ?? false,
      rewardDividendPts: (json['rewardDividendPts'] as num?)?.toInt() ?? 100,
      rewardPerk: json['rewardPerk'] as String? ?? '',
      unlockedAt: json['unlockedAt'] != null
          ? DateTime.tryParse(json['unlockedAt'] as String)
          : null,
    );
  }
}

class ConquestRelic {
  final String id;
  final String name;
  final String description;
  final String iconCode;
  final String rarity; // 'Vzácný', 'Epický', 'Legendární', 'Mytický'
  final String effectDescription;
  final bool isUnlocked;
  final bool isEquipped;
  final String requiredMilestoneId;
  final int level; // 1 (Mk I), 2 (Mk II), 3 (Mk III Overcharged)

  const ConquestRelic({
    required this.id,
    required this.name,
    required this.description,
    required this.iconCode,
    required this.rarity,
    required this.effectDescription,
    this.isUnlocked = false,
    this.isEquipped = false,
    required this.requiredMilestoneId,
    this.level = 1,
  });

  bool get isOvercharged => level >= 3;
  String get levelLabel =>
      level == 1 ? 'Mk I' : (level == 2 ? 'Mk II' : 'Mk III Overcharged');
  int get upgradeCost => level == 1 ? 120 : (level == 2 ? 280 : 0);

  ConquestRelic copyWith({
    String? id,
    String? name,
    String? description,
    String? iconCode,
    String? rarity,
    String? effectDescription,
    bool? isUnlocked,
    bool? isEquipped,
    String? requiredMilestoneId,
    int? level,
  }) {
    return ConquestRelic(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      iconCode: iconCode ?? this.iconCode,
      rarity: rarity ?? this.rarity,
      effectDescription: effectDescription ?? this.effectDescription,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      isEquipped: isEquipped ?? this.isEquipped,
      requiredMilestoneId: requiredMilestoneId ?? this.requiredMilestoneId,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'iconCode': iconCode,
      'rarity': rarity,
      'effectDescription': effectDescription,
      'isUnlocked': isUnlocked,
      'isEquipped': isEquipped,
      'requiredMilestoneId': requiredMilestoneId,
      'level': level,
    };
  }

  factory ConquestRelic.fromJson(Map<String, dynamic> json) {
    return ConquestRelic(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      iconCode: json['iconCode'] as String? ?? 'bolt',
      rarity: json['rarity'] as String? ?? 'Vzácný',
      effectDescription: json['effectDescription'] as String? ?? '',
      isUnlocked: json['isUnlocked'] as bool? ?? false,
      isEquipped: json['isEquipped'] as bool? ?? false,
      requiredMilestoneId: json['requiredMilestoneId'] as String? ?? '',
      level: (json['level'] as num?)?.toInt() ?? 1,
    );
  }
}

class ConquestSectorGuardian {
  final String sectorId;
  final String sectorName;
  final String guardianName;
  final String title;
  final String avatarEmoji;
  final String trialDescription;
  final double trialTarget;
  final double currentProgress;
  final String trialUnit;
  final bool isDefeated;
  final bool isPlayerOverlord;
  final DateTime? overlordUntil;
  final int bonusYieldMultiplier;
  final String overlordRewardPerk;

  const ConquestSectorGuardian({
    required this.sectorId,
    required this.sectorName,
    required this.guardianName,
    required this.title,
    required this.avatarEmoji,
    required this.trialDescription,
    required this.trialTarget,
    required this.currentProgress,
    required this.trialUnit,
    this.isDefeated = false,
    this.isPlayerOverlord = false,
    this.overlordUntil,
    this.bonusYieldMultiplier = 2,
    required this.overlordRewardPerk,
  });

  String get name => guardianName;
  double get progressRatio => trialProgressRatio;

  double get trialProgressRatio =>
      trialTarget <= 0 ? 1.0 : (currentProgress / trialTarget).clamp(0.0, 1.0);

  bool get canClaimOverlord =>
      currentProgress >= trialTarget && !isPlayerOverlord;

  ConquestSectorGuardian copyWith({
    String? sectorId,
    String? sectorName,
    String? guardianName,
    String? title,
    String? avatarEmoji,
    String? trialDescription,
    double? trialTarget,
    double? currentProgress,
    String? trialUnit,
    bool? isDefeated,
    bool? isPlayerOverlord,
    DateTime? overlordUntil,
    int? bonusYieldMultiplier,
    String? overlordRewardPerk,
  }) {
    return ConquestSectorGuardian(
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      guardianName: guardianName ?? this.guardianName,
      title: title ?? this.title,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      trialDescription: trialDescription ?? this.trialDescription,
      trialTarget: trialTarget ?? this.trialTarget,
      currentProgress: currentProgress ?? this.currentProgress,
      trialUnit: trialUnit ?? this.trialUnit,
      isDefeated: isDefeated ?? this.isDefeated,
      isPlayerOverlord: isPlayerOverlord ?? this.isPlayerOverlord,
      overlordUntil: overlordUntil ?? this.overlordUntil,
      bonusYieldMultiplier: bonusYieldMultiplier ?? this.bonusYieldMultiplier,
      overlordRewardPerk: overlordRewardPerk ?? this.overlordRewardPerk,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sectorId': sectorId,
      'sectorName': sectorName,
      'guardianName': guardianName,
      'title': title,
      'avatarEmoji': avatarEmoji,
      'trialDescription': trialDescription,
      'trialTarget': trialTarget,
      'currentProgress': currentProgress,
      'trialUnit': trialUnit,
      'isDefeated': isDefeated,
      'isPlayerOverlord': isPlayerOverlord,
      'overlordUntil': overlordUntil?.toIso8601String(),
      'bonusYieldMultiplier': bonusYieldMultiplier,
      'overlordRewardPerk': overlordRewardPerk,
    };
  }

  factory ConquestSectorGuardian.fromJson(Map<String, dynamic> json) {
    return ConquestSectorGuardian(
      sectorId: json['sectorId'] as String,
      sectorName: json['sectorName'] as String,
      guardianName: json['guardianName'] as String,
      title: json['title'] as String,
      avatarEmoji: json['avatarEmoji'] as String? ?? '⚡',
      trialDescription: json['trialDescription'] as String? ?? '',
      trialTarget: (json['trialTarget'] as num?)?.toDouble() ?? 1.0,
      currentProgress: (json['currentProgress'] as num?)?.toDouble() ?? 0.0,
      trialUnit: json['trialUnit'] as String? ?? '',
      isDefeated: json['isDefeated'] as bool? ?? false,
      isPlayerOverlord: json['isPlayerOverlord'] as bool? ?? false,
      overlordUntil: json['overlordUntil'] != null
          ? DateTime.tryParse(json['overlordUntil'] as String)
          : null,
      bonusYieldMultiplier:
          (json['bonusYieldMultiplier'] as num?)?.toInt() ?? 2,
      overlordRewardPerk: json['overlordRewardPerk'] as String? ?? '',
    );
  }
}

class ConquestSupplyDrop {
  final String id;
  final String title;
  final String description;
  final String sectorId;
  final String sectorName;
  final double latitude;
  final double longitude;
  final String rarity; // 'Běžná', 'Vzácná', 'Epická', 'Legendární'
  final String iconEmoji;
  final int nanoCrystalsReward;
  final String specialReward;
  final bool isClaimed;
  final DateTime expiresAt;

  const ConquestSupplyDrop({
    required this.id,
    required this.title,
    required this.description,
    required this.sectorId,
    required this.sectorName,
    required this.latitude,
    required this.longitude,
    required this.rarity,
    required this.iconEmoji,
    required this.nanoCrystalsReward,
    required this.specialReward,
    this.isClaimed = false,
    required this.expiresAt,
  });

  ConquestSupplyDrop copyWith({
    String? id,
    String? title,
    String? description,
    String? sectorId,
    String? sectorName,
    double? latitude,
    double? longitude,
    String? rarity,
    String? iconEmoji,
    int? nanoCrystalsReward,
    String? specialReward,
    bool? isClaimed,
    DateTime? expiresAt,
  }) {
    return ConquestSupplyDrop(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      rarity: rarity ?? this.rarity,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      nanoCrystalsReward: nanoCrystalsReward ?? this.nanoCrystalsReward,
      specialReward: specialReward ?? this.specialReward,
      isClaimed: isClaimed ?? this.isClaimed,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'sectorId': sectorId,
      'sectorName': sectorName,
      'latitude': latitude,
      'longitude': longitude,
      'rarity': rarity,
      'iconEmoji': iconEmoji,
      'nanoCrystalsReward': nanoCrystalsReward,
      'specialReward': specialReward,
      'isClaimed': isClaimed,
      'expiresAt': expiresAt.toIso8601String(),
    };
  }

  factory ConquestSupplyDrop.fromJson(Map<String, dynamic> json) {
    return ConquestSupplyDrop(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      sectorId: json['sectorId'] as String,
      sectorName: json['sectorName'] as String,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 50.0755,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 14.4378,
      rarity: json['rarity'] as String? ?? 'Vzácná',
      iconEmoji: json['iconEmoji'] as String? ?? '📦',
      nanoCrystalsReward: (json['nanoCrystalsReward'] as num?)?.toInt() ?? 80,
      specialReward: json['specialReward'] as String? ?? '',
      isClaimed: json['isClaimed'] as bool? ?? false,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class ConquestWarChest {
  final int currentCharge; // 0 - 100
  final int nanoCrystalsBalance;
  final int blitzComboMultiplier; // 1, 2, 3
  final String blitzComboTitle;

  const ConquestWarChest({
    this.currentCharge = 45,
    this.nanoCrystalsBalance = 320,
    this.blitzComboMultiplier = 2,
    this.blitzComboTitle = '2× Teritoriální spěch',
  });

  bool get isReadyToOpen => currentCharge >= 100;
  double get chargeRatio => (currentCharge / 100.0).clamp(0.0, 1.0);

  ConquestWarChest copyWith({
    int? currentCharge,
    int? nanoCrystalsBalance,
    int? blitzComboMultiplier,
    String? blitzComboTitle,
  }) {
    return ConquestWarChest(
      currentCharge: currentCharge ?? this.currentCharge,
      nanoCrystalsBalance: nanoCrystalsBalance ?? this.nanoCrystalsBalance,
      blitzComboMultiplier: blitzComboMultiplier ?? this.blitzComboMultiplier,
      blitzComboTitle: blitzComboTitle ?? this.blitzComboTitle,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'currentCharge': currentCharge,
      'nanoCrystalsBalance': nanoCrystalsBalance,
      'blitzComboMultiplier': blitzComboMultiplier,
      'blitzComboTitle': blitzComboTitle,
    };
  }

  factory ConquestWarChest.fromJson(Map<String, dynamic> json) {
    return ConquestWarChest(
      currentCharge: (json['currentCharge'] as num?)?.toInt() ?? 45,
      nanoCrystalsBalance:
          (json['nanoCrystalsBalance'] as num?)?.toInt() ?? 320,
      blitzComboMultiplier:
          (json['blitzComboMultiplier'] as num?)?.toInt() ?? 1,
      blitzComboTitle: json['blitzComboTitle'] as String? ?? 'Základní tempo',
    );
  }
}

class ConquestTacticalMission {
  final String id;
  final String title;
  final String description;
  final String? targetSectorName;
  final double currentProgress;
  final double targetProgress;
  final String unit;
  final int rewardPts;
  final bool isCompleted;
  final bool isClaimed;

  const ConquestTacticalMission({
    required this.id,
    required this.title,
    required this.description,
    this.targetSectorName,
    required this.currentProgress,
    required this.targetProgress,
    required this.unit,
    required this.rewardPts,
    required this.isCompleted,
    this.isClaimed = false,
  });

  double get progressRatio => targetProgress <= 0
      ? 1.0
      : (currentProgress / targetProgress).clamp(0.0, 1.0);

  ConquestTacticalMission copyWith({
    String? id,
    String? title,
    String? description,
    String? targetSectorName,
    double? currentProgress,
    double? targetProgress,
    String? unit,
    int? rewardPts,
    bool? isCompleted,
    bool? isClaimed,
  }) {
    return ConquestTacticalMission(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      targetSectorName: targetSectorName ?? this.targetSectorName,
      currentProgress: currentProgress ?? this.currentProgress,
      targetProgress: targetProgress ?? this.targetProgress,
      unit: unit ?? this.unit,
      rewardPts: rewardPts ?? this.rewardPts,
      isCompleted: isCompleted ?? this.isCompleted,
      isClaimed: isClaimed ?? this.isClaimed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'targetSectorName': targetSectorName,
      'currentProgress': currentProgress,
      'targetProgress': targetProgress,
      'unit': unit,
      'rewardPts': rewardPts,
      'isCompleted': isCompleted,
      'isClaimed': isClaimed,
    };
  }

  factory ConquestTacticalMission.fromJson(Map<String, dynamic> json) {
    return ConquestTacticalMission(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      targetSectorName: json['targetSectorName'] as String?,
      currentProgress: (json['currentProgress'] as num?)?.toDouble() ?? 0.0,
      targetProgress: (json['targetProgress'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit'] as String? ?? '',
      rewardPts: (json['rewardPts'] as num?)?.toInt() ?? 100,
      isCompleted: json['isCompleted'] as bool? ?? false,
      isClaimed: json['isClaimed'] as bool? ?? false,
    );
  }
}

class ConquestDominanceRank {
  final int rankLevel;
  final String title;
  final String badgeColorHex;
  final String perkSummary;
  final int currentScore;
  final int nextRankScore;

  const ConquestDominanceRank({
    required this.rankLevel,
    required this.title,
    required this.badgeColorHex,
    required this.perkSummary,
    required this.currentScore,
    required this.nextRankScore,
  });

  const ConquestDominanceRank.defaultRank()
    : rankLevel = 1,
      title = 'Průzkumník nováček',
      badgeColorHex = '#38BDF8',
      perkSummary = 'Základní mapovací telemetry aktivní',
      currentScore = 0,
      nextRankScore = 120;

  double get progressToNext =>
      (currentScore / math.max(1, nextRankScore)).clamp(0.0, 1.0);

  static ConquestDominanceRank calculate({
    required int conquestScore,
    required int completedMilestones,
  }) {
    final effectiveScore = conquestScore + (completedMilestones * 40);

    if (effectiveScore >= 1200) {
      return ConquestDominanceRank(
        rankLevel: 5,
        title: 'Apex Teritoriální Suverén',
        badgeColorHex: '#EC4899',
        perkSummary:
            'Aura nadvlády aktivní: +50% dividendy, štíty sektoru vydrží 72 hodin',
        currentScore: effectiveScore,
        nextRankScore: 1200,
      );
    }
    if (effectiveScore >= 650) {
      return ConquestDominanceRank(
        rankLevel: 4,
        title: 'Generál metropole',
        badgeColorHex: '#FFD700',
        perkSummary:
            'Metropolitní vliv: +35% dividendy, odemčeny všechny sloty relikvií',
        currentScore: effectiveScore,
        nextRankScore: 1200,
      );
    }
    if (effectiveScore >= 300) {
      return ConquestDominanceRank(
        rankLevel: 3,
        title: 'Velitel čtvrti',
        badgeColorHex: '#10B981',
        perkSummary:
            'Sektorová autorita: +20% dividendy, 2 sloty pro teritoriální relikvie',
        currentScore: effectiveScore,
        nextRankScore: 650,
      );
    }
    if (effectiveScore >= 120) {
      return ConquestDominanceRank(
        rankLevel: 2,
        title: 'Hraniční strážce',
        badgeColorHex: '#A855F7',
        perkSummary:
            'Hlídková efektivita: +10% dividendy, možnost fortifikace sektorů',
        currentScore: effectiveScore,
        nextRankScore: 300,
      );
    }
    return ConquestDominanceRank(
      rankLevel: 1,
      title: 'Průzkumník nováček',
      badgeColorHex: '#38BDF8',
      perkSummary: 'Základní mapovací telemetry aktivní',
      currentScore: effectiveScore,
      nextRankScore: 120,
    );
  }
}

/// A high-stakes siege where rival AI runner factions invade player sectors.
class ConquestFactionSiege {
  final String id;
  final String factionName;
  final String factionBadge;
  final String factionColorHex;
  final String sectorId;
  final String sectorName;
  final String threatLevel;
  final DateTime deadline;
  final double defenseRequirementKm;
  final double? defensePaceTargetMinPerKm;
  final double? defenseElevationMeters;
  final double defenseCurrentProgress;
  final bool isDefended;
  final int rewardNanoCrystals;
  final int rewardDividendPts;
  final String penaltyDescription;
  final String rewardDescription;
  final String defenseDescription;

  const ConquestFactionSiege({
    required this.id,
    required this.factionName,
    required this.factionBadge,
    required this.factionColorHex,
    required this.sectorId,
    required this.sectorName,
    required this.threatLevel,
    required this.deadline,
    required this.defenseRequirementKm,
    this.defensePaceTargetMinPerKm,
    this.defenseElevationMeters,
    required this.defenseCurrentProgress,
    this.isDefended = false,
    required this.rewardNanoCrystals,
    required this.rewardDividendPts,
    required this.penaltyDescription,
    required this.rewardDescription,
    required this.defenseDescription,
  });

  bool isExpiredAt([DateTime? referenceTime]) {
    final t = referenceTime ?? DateTime.now();
    return !isDefended && t.isAfter(deadline);
  }

  bool get isExpired => isExpiredAt();

  double get defenseProgressRatio => defenseRequirementKm <= 0
      ? 1.0
      : (defenseCurrentProgress / defenseRequirementKm).clamp(0.0, 1.0);

  bool get canClaimVictory =>
      !isDefended && (defenseCurrentProgress >= defenseRequirementKm);

  Duration timeRemainingAt([DateTime? referenceTime]) {
    final t = referenceTime ?? DateTime.now();
    final diff = deadline.difference(t);
    return diff.isNegative ? Duration.zero : diff;
  }

  Duration get timeRemaining => timeRemainingAt();

  String timeRemainingFormattedAt([DateTime? referenceTime]) {
    if (isDefended) return 'Odraženo!';
    if (isExpiredAt(referenceTime)) return 'Vypršelo (Sektor poškozen)';
    final rem = timeRemainingAt(referenceTime);
    if (rem.inHours > 0) {
      return '${rem.inHours}h ${rem.inMinutes.remainder(60)}m';
    }
    return '${rem.inMinutes}m';
  }

  String get timeRemainingFormatted => timeRemainingFormattedAt();

  bool get isUnderAttack => !isDefended && !isExpired;
  bool isUnderAttackAt([DateTime? referenceTime]) =>
      !isDefended && !isExpiredAt(referenceTime);
  String get targetSectorName => sectorName;
  String get defenseTask => defenseDescription;
  String get factionEmblem => factionBadge;
  String get targetSectorId => sectorId;
  int get counterAttackReward => rewardNanoCrystals;
  double get threatMultiplier => threatLevel.contains('Extrémní')
      ? 3.0
      : (threatLevel.contains('Vysoká') ? 2.5 : 1.8);

  ConquestFactionSiege copyWith({
    String? id,
    String? factionName,
    String? factionBadge,
    String? factionColorHex,
    String? sectorId,
    String? sectorName,
    String? threatLevel,
    DateTime? deadline,
    double? defenseRequirementKm,
    double? defensePaceTargetMinPerKm,
    double? defenseElevationMeters,
    double? defenseCurrentProgress,
    bool? isDefended,
    int? rewardNanoCrystals,
    int? rewardDividendPts,
    String? penaltyDescription,
    String? rewardDescription,
    String? defenseDescription,
  }) {
    return ConquestFactionSiege(
      id: id ?? this.id,
      factionName: factionName ?? this.factionName,
      factionBadge: factionBadge ?? this.factionBadge,
      factionColorHex: factionColorHex ?? this.factionColorHex,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      threatLevel: threatLevel ?? this.threatLevel,
      deadline: deadline ?? this.deadline,
      defenseRequirementKm: defenseRequirementKm ?? this.defenseRequirementKm,
      defensePaceTargetMinPerKm:
          defensePaceTargetMinPerKm ?? this.defensePaceTargetMinPerKm,
      defenseElevationMeters:
          defenseElevationMeters ?? this.defenseElevationMeters,
      defenseCurrentProgress:
          defenseCurrentProgress ?? this.defenseCurrentProgress,
      isDefended: isDefended ?? this.isDefended,
      rewardNanoCrystals: rewardNanoCrystals ?? this.rewardNanoCrystals,
      rewardDividendPts: rewardDividendPts ?? this.rewardDividendPts,
      penaltyDescription: penaltyDescription ?? this.penaltyDescription,
      rewardDescription: rewardDescription ?? this.rewardDescription,
      defenseDescription: defenseDescription ?? this.defenseDescription,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'factionName': factionName,
      'factionBadge': factionBadge,
      'factionColorHex': factionColorHex,
      'sectorId': sectorId,
      'sectorName': sectorName,
      'threatLevel': threatLevel,
      'deadline': deadline.toIso8601String(),
      'defenseRequirementKm': defenseRequirementKm,
      'defensePaceTargetMinPerKm': defensePaceTargetMinPerKm,
      'defenseElevationMeters': defenseElevationMeters,
      'defenseCurrentProgress': defenseCurrentProgress,
      'isDefended': isDefended,
      'rewardNanoCrystals': rewardNanoCrystals,
      'rewardDividendPts': rewardDividendPts,
      'penaltyDescription': penaltyDescription,
      'rewardDescription': rewardDescription,
      'defenseDescription': defenseDescription,
    };
  }

  factory ConquestFactionSiege.fromJson(Map<String, dynamic> json) {
    return ConquestFactionSiege(
      id: json['id'] as String,
      factionName: json['factionName'] as String,
      factionBadge: json['factionBadge'] as String? ?? '🐆',
      factionColorHex: json['factionColorHex'] as String? ?? '#EF4444',
      sectorId: json['sectorId'] as String,
      sectorName: json['sectorName'] as String,
      threatLevel: json['threatLevel'] as String? ?? 'Vysoká hrozba',
      deadline: json['deadline'] != null
          ? DateTime.tryParse(json['deadline'] as String) ?? DateTime.now()
          : DateTime.now(),
      defenseRequirementKm:
          (json['defenseRequirementKm'] as num?)?.toDouble() ?? 3.5,
      defensePaceTargetMinPerKm: (json['defensePaceTargetMinPerKm'] as num?)
          ?.toDouble(),
      defenseElevationMeters: (json['defenseElevationMeters'] as num?)
          ?.toDouble(),
      defenseCurrentProgress:
          (json['defenseCurrentProgress'] as num?)?.toDouble() ?? 0.0,
      isDefended: json['isDefended'] as bool? ?? false,
      rewardNanoCrystals: (json['rewardNanoCrystals'] as num?)?.toInt() ?? 180,
      rewardDividendPts: (json['rewardDividendPts'] as num?)?.toInt() ?? 300,
      penaltyDescription: json['penaltyDescription'] as String? ?? '',
      rewardDescription: json['rewardDescription'] as String? ?? '',
      defenseDescription: json['defenseDescription'] as String? ?? '',
    );
  }
}

/// Hardcore Iron-Runner Contracts with extreme challenge conditions,
/// high dividend multipliers, and risk/reward dynamics.
class ConquestHardcoreContract {
  final String id;
  final String title;
  final String difficulty; // 'Těžká', 'Pekelná', 'Apex'
  final String difficultyColorHex;
  final String iconEmoji;
  final String rulesSummary;
  final double multiplier;
  final String multiplierLabel;
  final int rewardCrystals;
  final String rewardTitle;
  final String penaltyDesc;
  final double targetMetric;
  final double currentMetric;
  final String metricUnit;
  final bool isAccepted;
  final bool isCompleted;
  final bool isFailed;

  const ConquestHardcoreContract({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.difficultyColorHex,
    required this.iconEmoji,
    required this.rulesSummary,
    required this.multiplier,
    required this.multiplierLabel,
    required this.rewardCrystals,
    required this.rewardTitle,
    required this.penaltyDesc,
    required this.targetMetric,
    required this.currentMetric,
    required this.metricUnit,
    this.isAccepted = false,
    this.isCompleted = false,
    this.isFailed = false,
  });

  double get progressRatio =>
      targetMetric <= 0 ? 1.0 : (currentMetric / targetMetric).clamp(0.0, 1.0);

  bool get canClaim =>
      isAccepted && !isCompleted && currentMetric >= targetMetric;

  bool get isClaimed => isCompleted;
  double get dividendMultiplier => multiplier;
  int get nanoCrystalsReward => rewardCrystals;
  int get treasuryPointsReward => (rewardCrystals * 1.5).round();

  ConquestHardcoreContract copyWith({
    String? id,
    String? title,
    String? difficulty,
    String? difficultyColorHex,
    String? iconEmoji,
    String? rulesSummary,
    double? multiplier,
    String? multiplierLabel,
    int? rewardCrystals,
    String? rewardTitle,
    String? penaltyDesc,
    double? targetMetric,
    double? currentMetric,
    String? metricUnit,
    bool? isAccepted,
    bool? isCompleted,
    bool? isFailed,
  }) {
    return ConquestHardcoreContract(
      id: id ?? this.id,
      title: title ?? this.title,
      difficulty: difficulty ?? this.difficulty,
      difficultyColorHex: difficultyColorHex ?? this.difficultyColorHex,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      rulesSummary: rulesSummary ?? this.rulesSummary,
      multiplier: multiplier ?? this.multiplier,
      multiplierLabel: multiplierLabel ?? this.multiplierLabel,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardTitle: rewardTitle ?? this.rewardTitle,
      penaltyDesc: penaltyDesc ?? this.penaltyDesc,
      targetMetric: targetMetric ?? this.targetMetric,
      currentMetric: currentMetric ?? this.currentMetric,
      metricUnit: metricUnit ?? this.metricUnit,
      isAccepted: isAccepted ?? this.isAccepted,
      isCompleted: isCompleted ?? this.isCompleted,
      isFailed: isFailed ?? this.isFailed,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'difficulty': difficulty,
      'difficultyColorHex': difficultyColorHex,
      'iconEmoji': iconEmoji,
      'rulesSummary': rulesSummary,
      'multiplier': multiplier,
      'multiplierLabel': multiplierLabel,
      'rewardCrystals': rewardCrystals,
      'rewardTitle': rewardTitle,
      'penaltyDesc': penaltyDesc,
      'targetMetric': targetMetric,
      'currentMetric': currentMetric,
      'metricUnit': metricUnit,
      'isAccepted': isAccepted,
      'isCompleted': isCompleted,
      'isFailed': isFailed,
    };
  }

  factory ConquestHardcoreContract.fromJson(Map<String, dynamic> json) {
    return ConquestHardcoreContract(
      id: json['id'] as String,
      title: json['title'] as String,
      difficulty: json['difficulty'] as String? ?? 'Těžká',
      difficultyColorHex: json['difficultyColorHex'] as String? ?? '#F59E0B',
      iconEmoji: json['iconEmoji'] as String? ?? '⚡',
      rulesSummary: json['rulesSummary'] as String? ?? '',
      multiplier: (json['multiplier'] as num?)?.toDouble() ?? 2.5,
      multiplierLabel:
          json['multiplierLabel'] as String? ?? '2.5× Multiplikátor',
      rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 200,
      rewardTitle: json['rewardTitle'] as String? ?? '',
      penaltyDesc: json['penaltyDesc'] as String? ?? '',
      targetMetric: (json['targetMetric'] as num?)?.toDouble() ?? 5.0,
      currentMetric: (json['currentMetric'] as num?)?.toDouble() ?? 0.0,
      metricUnit: json['metricUnit'] as String? ?? 'km',
      isAccepted: json['isAccepted'] as bool? ?? false,
      isCompleted: json['isCompleted'] as bool? ?? false,
      isFailed: json['isFailed'] as bool? ?? false,
    );
  }
}

/// A single phase within a multi-stage Titan Boss battle.
class ConquestBossPhase {
  final int phaseIndex; // 1, 2, 3
  final String title;
  final String targetDescription;
  final double targetValue;
  final double currentValue;
  final String unit;
  final bool isCompleted;

  const ConquestBossPhase({
    required this.phaseIndex,
    required this.title,
    required this.targetDescription,
    required this.targetValue,
    required this.currentValue,
    required this.unit,
    this.isCompleted = false,
  });

  double get progressRatio =>
      targetValue <= 0 ? 1.0 : (currentValue / targetValue).clamp(0.0, 1.0);
  String get name => title;
  String get objective => targetDescription;

  ConquestBossPhase copyWith({
    int? phaseIndex,
    String? title,
    String? targetDescription,
    double? targetValue,
    double? currentValue,
    String? unit,
    bool? isCompleted,
  }) {
    return ConquestBossPhase(
      phaseIndex: phaseIndex ?? this.phaseIndex,
      title: title ?? this.title,
      targetDescription: targetDescription ?? this.targetDescription,
      targetValue: targetValue ?? this.targetValue,
      currentValue: currentValue ?? this.currentValue,
      unit: unit ?? this.unit,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'phaseIndex': phaseIndex,
      'title': title,
      'targetDescription': targetDescription,
      'targetValue': targetValue,
      'currentValue': currentValue,
      'unit': unit,
      'isCompleted': isCompleted,
    };
  }

  factory ConquestBossPhase.fromJson(Map<String, dynamic> json) {
    return ConquestBossPhase(
      phaseIndex: (json['phaseIndex'] as num?)?.toInt() ?? 1,
      title: json['title'] as String,
      targetDescription: json['targetDescription'] as String? ?? '',
      targetValue: (json['targetValue'] as num?)?.toDouble() ?? 1.0,
      currentValue: (json['currentValue'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

/// A legendary Titan Boss with a 3-phase fight and animated health bar.
class ConquestTitanBoss {
  final String id;
  final String name;
  final String title;
  final String sectorId;
  final String sectorName;
  final String avatarEmoji;
  final List<ConquestBossPhase> phases;
  final bool isDefeated;
  final int rewardCrystals;
  final String legendaryLoot;

  const ConquestTitanBoss({
    required this.id,
    required this.name,
    required this.title,
    required this.sectorId,
    required this.sectorName,
    required this.avatarEmoji,
    required this.phases,
    this.isDefeated = false,
    this.rewardCrystals = 350,
    required this.legendaryLoot,
  });

  int get currentPhaseIndex {
    for (var i = 0; i < phases.length; i++) {
      if (!phases[i].isCompleted) return i + 1;
    }
    return phases.length;
  }

  double get bossHealthPercent {
    if (isDefeated) return 0.0;
    if (phases.isEmpty) return 100.0;
    double completedPhases = 0.0;
    for (final p in phases) {
      if (p.isCompleted) {
        completedPhases += 1.0;
      } else {
        completedPhases += p.progressRatio;
      }
    }
    final remainingPercent =
        ((phases.length - completedPhases) / phases.length) * 100.0;
    return remainingPercent.clamp(0.0, 100.0);
  }

  bool get canClaimDefeat => !isDefeated && phases.every((p) => p.isCompleted);

  String get avatarUrl => avatarEmoji;
  String get description =>
      'Vládce sektoru $sectorName střežící $legendaryLoot';
  String get conquestPerk => legendaryLoot;
  int get nanoCrystalsReward => rewardCrystals;
  int get treasuryPointsReward => 450;

  ConquestTitanBoss copyWith({
    String? id,
    String? name,
    String? title,
    String? sectorId,
    String? sectorName,
    String? avatarEmoji,
    List<ConquestBossPhase>? phases,
    bool? isDefeated,
    int? rewardCrystals,
    String? legendaryLoot,
  }) {
    return ConquestTitanBoss(
      id: id ?? this.id,
      name: name ?? this.name,
      title: title ?? this.title,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      phases: phases ?? this.phases,
      isDefeated: isDefeated ?? this.isDefeated,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      legendaryLoot: legendaryLoot ?? this.legendaryLoot,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'title': title,
      'sectorId': sectorId,
      'sectorName': sectorName,
      'avatarEmoji': avatarEmoji,
      'phases': phases.map((p) => p.toJson()).toList(),
      'isDefeated': isDefeated,
      'rewardCrystals': rewardCrystals,
      'legendaryLoot': legendaryLoot,
    };
  }

  factory ConquestTitanBoss.fromJson(Map<String, dynamic> json) {
    return ConquestTitanBoss(
      id: json['id'] as String,
      name: json['name'] as String,
      title: json['title'] as String,
      sectorId: json['sectorId'] as String,
      sectorName: json['sectorName'] as String,
      avatarEmoji: json['avatarEmoji'] as String? ?? '👹',
      phases:
          (json['phases'] as List<dynamic>?)
              ?.map(
                (p) => ConquestBossPhase.fromJson(p as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      isDefeated: json['isDefeated'] as bool? ?? false,
      rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 350,
      legendaryLoot: json['legendaryLoot'] as String? ?? '',
    );
  }
}

/// Offline kinetic fuel and territorial shield battery.
/// Drains without workouts, charges up rapidly when running or cycling.
class ConquestKineticBattery {
  final double currentFuel; // 0 - 100% (or up to 150% with overcharge)
  final double maxFuel; // 100% default
  final DateTime? lastWorkoutAt;
  final double decayHoursRemaining; // up to 48.0 hours
  final double overchargeMultiplier; // 1.0 up to 2.0
  final int totalWorkoutsLogged;
  final double totalKmLogged;

  const ConquestKineticBattery({
    this.currentFuel = 85.0,
    this.maxFuel = 100.0,
    this.lastWorkoutAt,
    this.decayHoursRemaining = 36.5,
    this.overchargeMultiplier = 1.0,
    this.totalWorkoutsLogged = 0,
    this.totalKmLogged = 0.0,
  });

  bool get isEndangered => decayHoursRemaining <= 14.0 || currentFuel < 25.0;
  bool get isDecaying => decayHoursRemaining <= 0.0 || currentFuel <= 0.0;
  bool get isOvercharged => currentFuel > 100.0;

  double get fuelRatio => (currentFuel / maxFuel).clamp(0.0, 1.5);
  int get fuelPercentage => currentFuel.round();
  bool get isDecayed => isDecaying;
  bool get isDecayingSoon => isEndangered;
  int get hoursUntilDecay => decayHoursRemaining.round();

  String get statusTitle {
    if (isDecaying) return '☠️ KRITICKÝ ROZPAD ÚZEMÍ';
    if (isEndangered) return '⚠️ ŠTÍT OHROŽEN - VYRAZ BĚHAT!';
    if (isOvercharged) return '⚡ PŘETÍŽENÍ: MAXIMÁLNÍ VÝKON (+50% BONUS)';
    return '🛡️ ŠTÍT STABILNÍ (PLNÁ OCHRANA)';
  }

  String get statusSubtitle {
    if (isDecaying) {
      return 'Bez pohybu v posledních 48h! Soupeři přebírají tvé hexy.';
    }
    if (isEndangered) {
      return 'Zbývá ${decayHoursRemaining.toStringAsFixed(1)}h do začátku rozpadu sektorů. Zaznamenej aktivitu pro záchranu!';
    }
    return 'Štíty aktivní ještě ${decayHoursRemaining.toStringAsFixed(1)}h. Každý kilometr tě chrání a dobíjí baterii.';
  }

  Map<String, dynamic> toJson() {
    return {
      'currentFuel': currentFuel,
      'maxFuel': maxFuel,
      'lastWorkoutAt': lastWorkoutAt?.toIso8601String(),
      'decayHoursRemaining': decayHoursRemaining,
      'overchargeMultiplier': overchargeMultiplier,
      'totalWorkoutsLogged': totalWorkoutsLogged,
      'totalKmLogged': totalKmLogged,
    };
  }

  factory ConquestKineticBattery.fromJson(Map<String, dynamic> json) {
    return ConquestKineticBattery(
      currentFuel: (json['currentFuel'] as num?)?.toDouble() ?? 85.0,
      maxFuel: (json['maxFuel'] as num?)?.toDouble() ?? 100.0,
      lastWorkoutAt: json['lastWorkoutAt'] != null
          ? DateTime.tryParse(json['lastWorkoutAt'] as String)
          : null,
      decayHoursRemaining:
          (json['decayHoursRemaining'] as num?)?.toDouble() ?? 36.5,
      overchargeMultiplier:
          (json['overchargeMultiplier'] as num?)?.toDouble() ?? 1.0,
      totalWorkoutsLogged: (json['totalWorkoutsLogged'] as num?)?.toInt() ?? 0,
      totalKmLogged: (json['totalKmLogged'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Offline daily recon expedition mission designed to trigger daily exercise habits.
class ConquestDailyPatrol {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final String
  category; // 'morning', 'elevation', 'tempo', 'volume', 'explorer'
  final double targetMetric;
  final double currentMetric;
  final String unit;
  final int rewardFuel;
  final int rewardNanoCrystals;
  final bool isCompleted;

  const ConquestDailyPatrol({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.category,
    required this.targetMetric,
    required this.currentMetric,
    required this.unit,
    required this.rewardFuel,
    required this.rewardNanoCrystals,
    this.isCompleted = false,
  });

  double get progressRatio =>
      targetMetric <= 0 ? 1.0 : (currentMetric / targetMetric).clamp(0.0, 1.0);

  bool get canClaim => currentMetric >= targetMetric && !isCompleted;
  double get targetValue => targetMetric;
  double get currentValue => currentMetric;
  int get nanoCrystalsReward => rewardNanoCrystals;
  int get kineticFuelReward => rewardFuel;

  ConquestDailyPatrol copyWith({
    String? id,
    String? title,
    String? description,
    String? iconEmoji,
    String? category,
    double? targetMetric,
    double? currentMetric,
    String? unit,
    int? rewardFuel,
    int? rewardNanoCrystals,
    bool? isCompleted,
  }) {
    return ConquestDailyPatrol(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      category: category ?? this.category,
      targetMetric: targetMetric ?? this.targetMetric,
      currentMetric: currentMetric ?? this.currentMetric,
      unit: unit ?? this.unit,
      rewardFuel: rewardFuel ?? this.rewardFuel,
      rewardNanoCrystals: rewardNanoCrystals ?? this.rewardNanoCrystals,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

/// Simulated offline local rival runner competing in your sectors.
class ConquestLocalRival {
  final String id;
  final String name;
  final String callsign;
  final String avatarEmoji;
  final String sectorName;
  final double weeklyKm;
  final double
  playerLeadKm; // positive if player leads, negative if rival leads
  final String targetPace;

  const ConquestLocalRival({
    required this.id,
    required this.name,
    required this.callsign,
    required this.avatarEmoji,
    required this.sectorName,
    required this.weeklyKm,
    required this.playerLeadKm,
    required this.targetPace,
  });

  bool get isPlayerLeading => playerLeadKm >= 0;
  String get title => callsign;
  String get trashTalkPrompt => isPlayerLeading
      ? 'Viktor maká, aby tě dohnal! Nenech se předběhnout.'
      : 'Viktor má náskok. Čas nazout běžecké boty a vzít si sektor zpět!';
}

/// Represents an active or completed offline Ghost Duel against an AI rival.
class ConquestGhostDuel {
  final String duelId;
  final String rivalId;
  final String rivalName;
  final String callsign;
  final String avatarEmoji;
  final double targetDistanceKm;
  final double rivalTargetPaceMinKm; // e.g. 4.75 for 4:45/km
  final DateTime challengeStartedAt;
  final bool isCompleted;
  final bool isWon;
  final double? playerAvgPaceMinKm;
  final int?
  timeDeltaSeconds; // negative if player was faster, positive if rival was faster
  final int crystalReward;

  const ConquestGhostDuel({
    required this.duelId,
    required this.rivalId,
    required this.rivalName,
    required this.callsign,
    required this.avatarEmoji,
    required this.targetDistanceKm,
    required this.rivalTargetPaceMinKm,
    required this.challengeStartedAt,
    this.isCompleted = false,
    this.isWon = false,
    this.playerAvgPaceMinKm,
    this.timeDeltaSeconds,
    this.crystalReward = 280,
  });

  String get formattedPaceTarget {
    final mins = rivalTargetPaceMinKm.floor();
    final secs = ((rivalTargetPaceMinKm - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  String get formattedPlayerPace {
    if (playerAvgPaceMinKm == null) return '--:--';
    final mins = playerAvgPaceMinKm!.floor();
    final secs = ((playerAvgPaceMinKm! - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  String get formattedTimeDelta {
    if (timeDeltaSeconds == null) return '0 s';
    final absSec = timeDeltaSeconds!.abs();
    final mins = absSec ~/ 60;
    final secs = absSec % 60;
    final formatted = mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
    if (timeDeltaSeconds! <= 0) {
      return '-$formatted (Rychlejší)';
    } else {
      return '+$formatted (Pomalejší)';
    }
  }

  String get resultCommentary {
    if (!isCompleted) return 'Probíhající výzva! Obuj boty a vyraz na trať.';
    if (isWon) {
      return '$callsign uznává porážku: "Sakra, byl jsi neuvěřitelně rychlý. Vracím se k tvrdšímu tréninku!"';
    } else {
      return '$callsign se usmívá: "Dobrá snaha, ale dneska jsi na mě neměl. Trénuj dál a vyzvi mě znovu!"';
    }
  }

  ConquestGhostDuel copyWith({
    String? duelId,
    String? rivalId,
    String? rivalName,
    String? callsign,
    String? avatarEmoji,
    double? targetDistanceKm,
    double? rivalTargetPaceMinKm,
    DateTime? challengeStartedAt,
    bool? isCompleted,
    bool? isWon,
    double? playerAvgPaceMinKm,
    int? timeDeltaSeconds,
    int? crystalReward,
  }) {
    return ConquestGhostDuel(
      duelId: duelId ?? this.duelId,
      rivalId: rivalId ?? this.rivalId,
      rivalName: rivalName ?? this.rivalName,
      callsign: callsign ?? this.callsign,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      targetDistanceKm: targetDistanceKm ?? this.targetDistanceKm,
      rivalTargetPaceMinKm: rivalTargetPaceMinKm ?? this.rivalTargetPaceMinKm,
      challengeStartedAt: challengeStartedAt ?? this.challengeStartedAt,
      isCompleted: isCompleted ?? this.isCompleted,
      isWon: isWon ?? this.isWon,
      playerAvgPaceMinKm: playerAvgPaceMinKm ?? this.playerAvgPaceMinKm,
      timeDeltaSeconds: timeDeltaSeconds ?? this.timeDeltaSeconds,
      crystalReward: crystalReward ?? this.crystalReward,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'duelId': duelId,
      'rivalId': rivalId,
      'rivalName': rivalName,
      'callsign': callsign,
      'avatarEmoji': avatarEmoji,
      'targetDistanceKm': targetDistanceKm,
      'rivalTargetPaceMinKm': rivalTargetPaceMinKm,
      'challengeStartedAt': challengeStartedAt.toIso8601String(),
      'isCompleted': isCompleted,
      'isWon': isWon,
      'playerAvgPaceMinKm': playerAvgPaceMinKm,
      'timeDeltaSeconds': timeDeltaSeconds,
      'crystalReward': crystalReward,
    };
  }

  factory ConquestGhostDuel.fromJson(Map<String, dynamic> json) {
    return ConquestGhostDuel(
      duelId: json['duelId'] as String,
      rivalId: json['rivalId'] as String,
      rivalName: json['rivalName'] as String,
      callsign: json['callsign'] as String,
      avatarEmoji: json['avatarEmoji'] as String? ?? '👻',
      targetDistanceKm: (json['targetDistanceKm'] as num).toDouble(),
      rivalTargetPaceMinKm: (json['rivalTargetPaceMinKm'] as num).toDouble(),
      challengeStartedAt: DateTime.parse(json['challengeStartedAt'] as String),
      isCompleted: json['isCompleted'] as bool? ?? false,
      isWon: json['isWon'] as bool? ?? false,
      playerAvgPaceMinKm: (json['playerAvgPaceMinKm'] as num?)?.toDouble(),
      timeDeltaSeconds: (json['timeDeltaSeconds'] as num?)?.toInt(),
      crystalReward: (json['crystalReward'] as num?)?.toInt() ?? 280,
    );
  }
}

/// Instant post-workout debrief summarizing conquest achievements from an offline session.
class ConquestWorkoutDebriefResult {
  final double distanceKm;
  final Duration duration;
  final double avgPaceMinKm;
  final double elevationGainM;
  final int kineticFuelHarvested;
  final double newFuelPercentage;
  final double shieldHoursRestored;
  final List<String> repelledSiegeTitles;
  final List<String> damagedBossTitles;
  final double bossDamageKm;
  final List<String> advancedContractTitles;
  final List<String> completedPatrolTitles;
  final int crystalsEarned;
  final int treasuryPtsEarned;
  final int warChestChargeGained;
  final bool titanBossDefeated;
  final List<String> rivalLeadOvertakes;
  final List<String> unlockedMilestoneTitles;
  final String celebratoryMessage;
  final List<String> discoveredAnomalies;
  final bool frontlineBreached;
  final String? frontlineBreachSector;
  final int bonusHarvesterCrystals;
  final int cryoFuelBonus;
  final ConquestGhostDuel? resolvedGhostDuel;
  final List<String> speedTrapsBeaten;
  final List<String> incursionsRepelled;
  final int corridorBonusFuel;
  final bool coupSuppressed;
  final List<String> advancedBiomeTitles;
  final List<String> consumedBoosterTitles;
  final List<String> droneMaintenanceTitles;
  final List<String> completedExpeditionTitles;
  final List<String> fortifiedBannerTitles;
  final List<String> forgedRuneTitles;
  final String? damagedCitadelName;
  final double citadelDamageKm;
  final bool citadelBreached;
  final List<String> activeAugmentBonusTitles;
  final String? completedOperationName;
  final String? operationMedalAwarded;
  final Map<String, int> doctrineXpGained;
  final List<String> leveledUpDoctrines;
  final String? deliveredConvoyName;
  final int convoyRewardCrystals;
  final int convoyIntegrityRemaining;
  final bool convoyAmbushedLost;
  final List<String> calibratedSatelliteTitles;
  final int orbitalBonusCrystals;
  final double geothermalDepthDrilledM;
  final int plasmaCoresHarvested;
  final String? upgradedDrillName;
  final double hyperloopKmExcavated;
  final String? completedHyperloopLineName;
  final double fusionMegawattsGenerated;
  final String? triggeredReactorOverdriveName;
  final double baseConstructionPoints;
  final String? upgradedBaseName;
  final int? upgradedBaseTier;
  final double wonderProgressContributedKm;
  final String? completedWonderTitle;
  final String? stabilizedChronoRiftTitle;
  final int chronoRiftRewardCrystals;
  final int exoChassisXpGained;
  final String? upgradedExoModuleName;
  final bool isExoOverdriveTriggered;
  final List<ConquestRoguelitePerkCard> availablePerkDraft;
  final List<String> collectedWorldEventTitles;
  final int worldEventBonusCrystals;
  final String? activatedGadgetName;
  final bool hasSundayGrandPrixBonus;
  final int kineticStreakDays;
  final double kineticStreakMultiplier;
  final String? kineticStreakLevelName;
  final List<String> appliedBiomeAnomalies;
  final int biomeBonusCrystals;
  final List<String> claimedBountyTitles;
  final List<String> snatchedBeltTitles;
  final int bountyBonusCrystals;
  final int companionXpGained;
  final bool companionLeveledUp;
  final String? companionName;
  final int? companionLevel;
  final int companionBonusCrystals;
  final List<String> demolishedSabotageTitles;
  final int sabotageRewardCrystals;
  final double flopsGenerated;
  final String? activeDecryptionDiskName;
  final double activeDecryptionProgress;
  final bool diskDecryptedThisWorkout;
  final String? decryptedDiskTitle;
  final int decryptedDiskRewardCrystals;
  final int contrabandHarvestedCount;
  final String? completedSmugglerContractTitle;
  final int blackMarketRewardCrystals;
  final double aeroFuelGained;
  final double flightDistanceKm;
  final bool dreadnoughtAirSupportTriggered;
  final String? completedDirectiveTitle;
  final int warCouncilRewardCrystals;
  final int researchPointsGained;
  final int gloryPointsGained;
  final int mechCoreChargeGained;
  final String? defeatedArenaChampionName;
  final String? completedTechTitle;

  const ConquestWorkoutDebriefResult({
    required this.distanceKm,
    required this.duration,
    required this.avgPaceMinKm,
    required this.elevationGainM,
    required this.kineticFuelHarvested,
    required this.newFuelPercentage,
    required this.shieldHoursRestored,
    this.repelledSiegeTitles = const [],
    this.damagedBossTitles = const [],
    this.bossDamageKm = 0.0,
    this.advancedContractTitles = const [],
    this.completedPatrolTitles = const [],
    required this.crystalsEarned,
    required this.treasuryPtsEarned,
    this.warChestChargeGained = 15,
    this.titanBossDefeated = false,
    this.rivalLeadOvertakes = const [],
    this.unlockedMilestoneTitles = const [],
    this.celebratoryMessage =
        'Skvělá práce! Každý kilometr posiluje tvou dominanci v regionu.',
    this.discoveredAnomalies = const [],
    this.frontlineBreached = false,
    this.frontlineBreachSector,
    this.bonusHarvesterCrystals = 0,
    this.cryoFuelBonus = 0,
    this.resolvedGhostDuel,
    this.speedTrapsBeaten = const [],
    this.incursionsRepelled = const [],
    this.corridorBonusFuel = 0,
    this.coupSuppressed = false,
    this.advancedBiomeTitles = const [],
    this.consumedBoosterTitles = const [],
    this.droneMaintenanceTitles = const [],
    this.completedExpeditionTitles = const [],
    this.fortifiedBannerTitles = const [],
    this.forgedRuneTitles = const [],
    this.damagedCitadelName,
    this.citadelDamageKm = 0.0,
    this.citadelBreached = false,
    this.activeAugmentBonusTitles = const [],
    this.completedOperationName,
    this.operationMedalAwarded,
    this.doctrineXpGained = const {},
    this.leveledUpDoctrines = const [],
    this.deliveredConvoyName,
    this.convoyRewardCrystals = 0,
    this.convoyIntegrityRemaining = 100,
    this.convoyAmbushedLost = false,
    this.calibratedSatelliteTitles = const [],
    this.orbitalBonusCrystals = 0,
    this.geothermalDepthDrilledM = 0.0,
    this.plasmaCoresHarvested = 0,
    this.upgradedDrillName,
    this.hyperloopKmExcavated = 0.0,
    this.completedHyperloopLineName,
    this.fusionMegawattsGenerated = 0.0,
    this.triggeredReactorOverdriveName,
    this.baseConstructionPoints = 0.0,
    this.upgradedBaseName,
    this.upgradedBaseTier,
    this.wonderProgressContributedKm = 0.0,
    this.completedWonderTitle,
    this.stabilizedChronoRiftTitle,
    this.chronoRiftRewardCrystals = 0,
    this.exoChassisXpGained = 0,
    this.upgradedExoModuleName,
    this.isExoOverdriveTriggered = false,
    this.availablePerkDraft = const [],
    this.collectedWorldEventTitles = const [],
    this.worldEventBonusCrystals = 0,
    this.activatedGadgetName,
    this.hasSundayGrandPrixBonus = false,
    this.kineticStreakDays = 1,
    this.kineticStreakMultiplier = 1.0,
    this.kineticStreakLevelName,
    this.appliedBiomeAnomalies = const [],
    this.biomeBonusCrystals = 0,
    this.claimedBountyTitles = const [],
    this.snatchedBeltTitles = const [],
    this.bountyBonusCrystals = 0,
    this.companionXpGained = 0,
    this.companionLeveledUp = false,
    this.companionName,
    this.companionLevel,
    this.companionBonusCrystals = 0,
    this.demolishedSabotageTitles = const [],
    this.sabotageRewardCrystals = 0,
    this.flopsGenerated = 0.0,
    this.activeDecryptionDiskName,
    this.activeDecryptionProgress = 0.0,
    this.diskDecryptedThisWorkout = false,
    this.decryptedDiskTitle,
    this.decryptedDiskRewardCrystals = 0,
    this.contrabandHarvestedCount = 0,
    this.completedSmugglerContractTitle,
    this.blackMarketRewardCrystals = 0,
    this.aeroFuelGained = 0.0,
    this.flightDistanceKm = 0.0,
    this.dreadnoughtAirSupportTriggered = false,
    this.completedDirectiveTitle,
    this.warCouncilRewardCrystals = 0,
    this.researchPointsGained = 0,
    this.gloryPointsGained = 0,
    this.mechCoreChargeGained = 0,
    this.defeatedArenaChampionName,
    this.completedTechTitle,
  });

  bool get hasPerkDraftAvailable => availablePerkDraft.isNotEmpty;
  bool get hasWorldEventsCollected => collectedWorldEventTitles.isNotEmpty;
  bool get hasKineticStreakBonus =>
      kineticStreakDays >= 2 || kineticStreakMultiplier > 1.0;
  bool get hasBiomeAnomaliesApplied => appliedBiomeAnomalies.isNotEmpty;
  bool get hasClaimedBounties => claimedBountyTitles.isNotEmpty;
  bool get hasSnatchedBelts => snatchedBeltTitles.isNotEmpty;
  bool get hasCompanionProgress => companionXpGained > 0 || companionLeveledUp;
  bool get hasDemolishedSabotage => demolishedSabotageTitles.isNotEmpty;
  bool get hasDecryptionProgress =>
      flopsGenerated > 0.0 || diskDecryptedThisWorkout;
  bool get hasDecryptedDisk =>
      diskDecryptedThisWorkout && decryptedDiskTitle != null;
  bool get hasContrabandHarvested => contrabandHarvestedCount > 0;
  bool get hasCompletedSmugglerContract =>
      completedSmugglerContractTitle != null;
  bool get hasDreadnoughtFlightUpdate =>
      aeroFuelGained > 0 ||
      flightDistanceKm > 0 ||
      dreadnoughtAirSupportTriggered;
  bool get hasCompletedDirective => completedDirectiveTitle != null;
  bool get hasApexResearchUpdate =>
      researchPointsGained > 0 || completedTechTitle != null;
  bool get hasApexColiseumUpdate =>
      gloryPointsGained > 0 || defeatedArenaChampionName != null;
  bool get hasApexMechUpdate => mechCoreChargeGained > 0;
  bool get hasApexUpdate =>
      hasApexResearchUpdate || hasApexColiseumUpdate || hasApexMechUpdate;

  double get paceMinutesPerKm => avgPaceMinKm;
  int get nanoCrystalsEarned => crystalsEarned;
  int get hoursShieldRestored => shieldHoursRestored.round();
  int get titanBossDamageDealt => (bossDamageKm * 100).round();
  String? get titanBossDamagedName =>
      damagedBossTitles.isNotEmpty ? damagedBossTitles.first : null;
  int get siegesRepelled => repelledSiegeTitles.length;
  int get totalConquestPointsEarned => treasuryPtsEarned;
  int get anomaliesFoundCount => discoveredAnomalies.length;
  int get orbitalBonusNanoCrystals => orbitalBonusCrystals;
  int get drilledDepthMetersRounded => geothermalDepthDrilledM.round();
  String get hyperloopKmExcavatedFormatted =>
      '${hyperloopKmExcavated.toStringAsFixed(1)} km';
  int get fusionMegawattsRounded => fusionMegawattsGenerated.round();
  int get baseConstructionPointsRounded => baseConstructionPoints.round();
  String get wonderProgressContributedKmFormatted =>
      '${wonderProgressContributedKm.toStringAsFixed(1)} km';
  bool get hasChronoRiftStabilized => stabilizedChronoRiftTitle != null;
  bool get hasExoChassisProgress =>
      exoChassisXpGained > 0 ||
      upgradedExoModuleName != null ||
      isExoOverdriveTriggered;
}

/// Tactical building types that can be constructed inside player-conquered hexes.
enum ConquestBuildingType {
  radarBeacon,
  kineticPylon,
  defenseSentry,
  naniteHarvester,
  cryoStation;

  String get title {
    switch (this) {
      case ConquestBuildingType.radarBeacon:
        return 'Tachyonový Radar';
      case ConquestBuildingType.kineticPylon:
        return 'Kinetický Pylon';
      case ConquestBuildingType.defenseSentry:
        return 'Obranná Hláska';
      case ConquestBuildingType.naniteHarvester:
        return 'Nanotěžební Vrt';
      case ConquestBuildingType.cryoStation:
        return 'Kryostanice Regenerace';
    }
  }

  String get iconEmoji {
    switch (this) {
      case ConquestBuildingType.radarBeacon:
        return '📡';
      case ConquestBuildingType.kineticPylon:
        return '⚡';
      case ConquestBuildingType.defenseSentry:
        return '🏰';
      case ConquestBuildingType.naniteHarvester:
        return '💎';
      case ConquestBuildingType.cryoStation:
        return '🧪';
    }
  }

  String get description {
    switch (this) {
      case ConquestBuildingType.radarBeacon:
        return 'Rozšiřuje dosah záznamu a koridor záboru hexů při běhu či jízdě v tomto okrsku.';
      case ConquestBuildingType.kineticPylon:
        return 'Zpomaluje vybíjení kinetické baterie a prodlužuje ochranný štít území.';
      case ConquestBuildingType.defenseSentry:
        return 'Automatizovaná obrana sektoru odrážející přepady rivalů v deštivých či odpočinkových dnech.';
      case ConquestBuildingType.naniteHarvester:
        return 'Těží vzácné nanokrystaly z každého uběhnutého kilometru v tomto koridoru.';
      case ConquestBuildingType.cryoStation:
        return 'Při průběhu tímto hexem okamžitě regeneruje kinetické palivo a vyvolává overcharge stav.';
    }
  }

  int get baseCost {
    switch (this) {
      case ConquestBuildingType.radarBeacon:
        return 140;
      case ConquestBuildingType.kineticPylon:
        return 160;
      case ConquestBuildingType.defenseSentry:
        return 180;
      case ConquestBuildingType.naniteHarvester:
        return 200;
      case ConquestBuildingType.cryoStation:
        return 170;
    }
  }

  String get formulaNote {
    switch (this) {
      case ConquestBuildingType.radarBeacon:
        return '+35% šířka záboru / úroveň';
      case ConquestBuildingType.kineticPylon:
        return '+24h k trvání štítu / úroveň';
      case ConquestBuildingType.defenseSentry:
        return '+33% odražení nájezdu / úroveň';
      case ConquestBuildingType.naniteHarvester:
        return '+50% krystalů / km / úroveň';
      case ConquestBuildingType.cryoStation:
        return '+25 KJ okamžité palivo / úroveň';
    }
  }
}

/// Tactical fortification constructed inside a specific conquered HexCell.
class ConquestHexBuilding {
  final String hexId;
  final ConquestBuildingType type;
  final int level; // 1 to 3
  final DateTime constructedAt;
  final DateTime? lastHarvestAt;

  const ConquestHexBuilding({
    required this.hexId,
    required this.type,
    this.level = 1,
    required this.constructedAt,
    this.lastHarvestAt,
  });

  bool get isMaxLevel => level >= 3;

  int get upgradeCost {
    if (isMaxLevel) return 0;
    if (level == 1) return (type.baseCost * 1.5).round();
    return (type.baseCost * 2.2).round();
  }

  String get bonusDescription {
    switch (type) {
      case ConquestBuildingType.radarBeacon:
        return '+${level * 35}% šířka koridoru záboru';
      case ConquestBuildingType.kineticPylon:
        return '+${level * 24}h k době rozpadu štítu';
      case ConquestBuildingType.defenseSentry:
        return '${(level * 33.3).clamp(0, 100).round()}% šance na odražení nájezdu';
      case ConquestBuildingType.naniteHarvester:
        return '+${level * 50}% nanokrystalů z každého kilometru';
      case ConquestBuildingType.cryoStation:
        return '+${level * 25} KJ kinetického paliva při průběhu';
    }
  }

  String get nextUpgradePreview {
    if (isMaxLevel) return 'Maximální úroveň (Apex Modul)';
    final nextLvl = level + 1;
    switch (type) {
      case ConquestBuildingType.radarBeacon:
        return 'Úroveň $nextLvl: +${nextLvl * 35}% šířka koridoru';
      case ConquestBuildingType.kineticPylon:
        return 'Úroveň $nextLvl: +${nextLvl * 24}h k trvání štítu';
      case ConquestBuildingType.defenseSentry:
        return 'Úroveň $nextLvl: ${(nextLvl * 33.3).clamp(0, 100).round()}% šance na odražení';
      case ConquestBuildingType.naniteHarvester:
        return 'Úroveň $nextLvl: +${nextLvl * 50}% nanokrystalů z běhu';
      case ConquestBuildingType.cryoStation:
        return 'Úroveň $nextLvl: +${nextLvl * 25} KJ kinetického paliva';
    }
  }

  ConquestHexBuilding copyWith({
    String? hexId,
    ConquestBuildingType? type,
    int? level,
    DateTime? constructedAt,
    DateTime? lastHarvestAt,
  }) {
    return ConquestHexBuilding(
      hexId: hexId ?? this.hexId,
      type: type ?? this.type,
      level: level ?? this.level,
      constructedAt: constructedAt ?? this.constructedAt,
      lastHarvestAt: lastHarvestAt ?? this.lastHarvestAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'hexId': hexId,
      'type': type.name,
      'level': level,
      'constructedAt': constructedAt.toIso8601String(),
      'lastHarvestAt': lastHarvestAt?.toIso8601String(),
    };
  }

  factory ConquestHexBuilding.fromJson(Map<String, dynamic> json) {
    return ConquestHexBuilding(
      hexId: json['hexId'] as String,
      type: ConquestBuildingType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => ConquestBuildingType.radarBeacon,
      ),
      level: (json['level'] as num?)?.toInt() ?? 1,
      constructedAt: json['constructedAt'] != null
          ? DateTime.parse(json['constructedAt'] as String)
          : DateTime.now(),
      lastHarvestAt: json['lastHarvestAt'] != null
          ? DateTime.tryParse(json['lastHarvestAt'] as String)
          : null,
    );
  }
}

/// Offline procedural anomaly spawned in wild/unexplored regions for runners to discover.
class ConquestDistrictAnomaly {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final double latitude;
  final double longitude;
  final String
  category; // 'energy_pod', 'geodetic_beacon', 'speed_rift', 'biometric_cache'
  final int rewardCrystals;
  final int rewardFuel;
  final int rewardConquestPts;
  final double minSpeedKmh;
  final bool isDiscovered;
  final DateTime? discoveredAt;

  const ConquestDistrictAnomaly({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.latitude,
    required this.longitude,
    required this.category,
    required this.rewardCrystals,
    required this.rewardFuel,
    required this.rewardConquestPts,
    this.minSpeedKmh = 0.0,
    this.isDiscovered = false,
    this.discoveredAt,
  });

  bool get requiresSprint => minSpeedKmh > 0;

  String get speedRequirementNotice => requiresSprint
      ? 'Vyžaduje rychlost běhu > ${minSpeedKmh.toStringAsFixed(1)} km/h (sub-5:00 tempo)!'
      : 'Běž nebo projeď kolem tohoto bodu do 75 metrů.';

  ConquestDistrictAnomaly copyWith({
    String? id,
    String? title,
    String? description,
    String? iconEmoji,
    double? latitude,
    double? longitude,
    String? category,
    int? rewardCrystals,
    int? rewardFuel,
    int? rewardConquestPts,
    double? minSpeedKmh,
    bool? isDiscovered,
    DateTime? discoveredAt,
  }) {
    return ConquestDistrictAnomaly(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      category: category ?? this.category,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardFuel: rewardFuel ?? this.rewardFuel,
      rewardConquestPts: rewardConquestPts ?? this.rewardConquestPts,
      minSpeedKmh: minSpeedKmh ?? this.minSpeedKmh,
      isDiscovered: isDiscovered ?? this.isDiscovered,
      discoveredAt: discoveredAt ?? this.discoveredAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'iconEmoji': iconEmoji,
      'latitude': latitude,
      'longitude': longitude,
      'category': category,
      'rewardCrystals': rewardCrystals,
      'rewardFuel': rewardFuel,
      'rewardConquestPts': rewardConquestPts,
      'minSpeedKmh': minSpeedKmh,
      'isDiscovered': isDiscovered,
      'discoveredAt': discoveredAt?.toIso8601String(),
    };
  }

  factory ConquestDistrictAnomaly.fromJson(Map<String, dynamic> json) {
    return ConquestDistrictAnomaly(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      iconEmoji: json['iconEmoji'] as String? ?? '✨',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      category: json['category'] as String? ?? 'energy_pod',
      rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 150,
      rewardFuel: (json['rewardFuel'] as num?)?.toInt() ?? 200,
      rewardConquestPts: (json['rewardConquestPts'] as num?)?.toInt() ?? 250,
      minSpeedKmh: (json['minSpeedKmh'] as num?)?.toDouble() ?? 0.0,
      isDiscovered: json['isDiscovered'] as bool? ?? false,
      discoveredAt: json['discoveredAt'] != null
          ? DateTime.tryParse(json['discoveredAt'] as String)
          : null,
    );
  }
}

/// Dynamic contested border sector between the player and rival factions.
class ConquestFrontlineSector {
  final String sectorId;
  final String sectorName;
  final String rivalFactionName;
  final String rivalLeaderName;
  final double rivalPressure; // 0 - 100%
  final bool isContested;
  final bool isBreached;
  final DateTime? lastBreachedAt;
  final double breachPointsMultiplier;

  const ConquestFrontlineSector({
    required this.sectorId,
    required this.sectorName,
    required this.rivalFactionName,
    required this.rivalLeaderName,
    required this.rivalPressure,
    this.isContested = true,
    this.isBreached = false,
    this.lastBreachedAt,
    this.breachPointsMultiplier = 2.0,
  });

  bool get isCritical => rivalPressure >= 75.0 && !isBreached;

  String get tacticalStatus {
    if (isBreached) return '💥 PRŮLOM DOKONČEN (Soupeř ustupuje)';
    if (isCritical) return '🚨 VYSOKÝ TLAK SOUPEŘE (Nutný průlom!)';
    return '⚔️ AKTIVNÍ FRONTOVÁ LINIE';
  }

  ConquestFrontlineSector copyWith({
    String? sectorId,
    String? sectorName,
    String? rivalFactionName,
    String? rivalLeaderName,
    double? rivalPressure,
    bool? isContested,
    bool? isBreached,
    DateTime? lastBreachedAt,
    double? breachPointsMultiplier,
  }) {
    return ConquestFrontlineSector(
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      rivalFactionName: rivalFactionName ?? this.rivalFactionName,
      rivalLeaderName: rivalLeaderName ?? this.rivalLeaderName,
      rivalPressure: rivalPressure ?? this.rivalPressure,
      isContested: isContested ?? this.isContested,
      isBreached: isBreached ?? this.isBreached,
      lastBreachedAt: lastBreachedAt ?? this.lastBreachedAt,
      breachPointsMultiplier:
          breachPointsMultiplier ?? this.breachPointsMultiplier,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sectorId': sectorId,
      'sectorName': sectorName,
      'rivalFactionName': rivalFactionName,
      'rivalLeaderName': rivalLeaderName,
      'rivalPressure': rivalPressure,
      'isContested': isContested,
      'isBreached': isBreached,
      'lastBreachedAt': lastBreachedAt?.toIso8601String(),
      'breachPointsMultiplier': breachPointsMultiplier,
    };
  }

  factory ConquestFrontlineSector.fromJson(Map<String, dynamic> json) {
    return ConquestFrontlineSector(
      sectorId: json['sectorId'] as String,
      sectorName: json['sectorName'] as String,
      rivalFactionName: json['rivalFactionName'] as String,
      rivalLeaderName: json['rivalLeaderName'] as String,
      rivalPressure: (json['rivalPressure'] as num?)?.toDouble() ?? 50.0,
      isContested: json['isContested'] as bool? ?? true,
      isBreached: json['isBreached'] as bool? ?? false,
      lastBreachedAt: json['lastBreachedAt'] != null
          ? DateTime.tryParse(json['lastBreachedAt'] as String)
          : null,
      breachPointsMultiplier:
          (json['breachPointsMultiplier'] as num?)?.toDouble() ?? 2.0,
    );
  }
}

/// Offline radar speed trap / sprint gate measuring athlete performance across a specific segment.
class ConquestSpeedTrap {
  final String id;
  final String name;
  final String discipline; // 'running', 'cycling'
  final double segmentLengthMeters;
  final double targetPaceMinKm;
  final double elevationGainMeters;
  final double latitude;
  final double longitude;
  final double endLatitude;
  final double endLongitude;
  final String aiRecordHolderName;
  final int aiRecordTimeSeconds;
  final int? playerBestTimeSeconds;
  final bool isPlayerCrownChampion;
  final int dailyDividendsCrystals;
  final DateTime? lastAttemptDate;

  const ConquestSpeedTrap({
    required this.id,
    required this.name,
    this.discipline = 'running',
    required this.segmentLengthMeters,
    required this.targetPaceMinKm,
    this.elevationGainMeters = 0.0,
    required this.latitude,
    required this.longitude,
    required this.endLatitude,
    required this.endLongitude,
    required this.aiRecordHolderName,
    required this.aiRecordTimeSeconds,
    this.playerBestTimeSeconds,
    this.isPlayerCrownChampion = false,
    this.dailyDividendsCrystals = 50,
    this.lastAttemptDate,
  });

  String get formattedAiRecord {
    final mins = aiRecordTimeSeconds ~/ 60;
    final secs = aiRecordTimeSeconds % 60;
    return mins > 0
        ? '${mins}m ${secs.toString().padLeft(2, '0')}s'
        : '${secs}s';
  }

  String get formattedPlayerRecord {
    if (playerBestTimeSeconds == null) return '--:--';
    final mins = playerBestTimeSeconds! ~/ 60;
    final secs = playerBestTimeSeconds! % 60;
    return mins > 0
        ? '${mins}m ${secs.toString().padLeft(2, '0')}s'
        : '${secs}s';
  }

  String get formattedTargetPace {
    final mins = targetPaceMinKm.floor();
    final secs = ((targetPaceMinKm - mins) * 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  ConquestSpeedTrap copyWith({
    int? playerBestTimeSeconds,
    bool? isPlayerCrownChampion,
    DateTime? lastAttemptDate,
  }) {
    return ConquestSpeedTrap(
      id: id,
      name: name,
      discipline: discipline,
      segmentLengthMeters: segmentLengthMeters,
      targetPaceMinKm: targetPaceMinKm,
      elevationGainMeters: elevationGainMeters,
      latitude: latitude,
      longitude: longitude,
      endLatitude: endLatitude,
      endLongitude: endLongitude,
      aiRecordHolderName: aiRecordHolderName,
      aiRecordTimeSeconds: aiRecordTimeSeconds,
      playerBestTimeSeconds:
          playerBestTimeSeconds ?? this.playerBestTimeSeconds,
      isPlayerCrownChampion:
          isPlayerCrownChampion ?? this.isPlayerCrownChampion,
      dailyDividendsCrystals: dailyDividendsCrystals,
      lastAttemptDate: lastAttemptDate ?? this.lastAttemptDate,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'discipline': discipline,
    'segmentLengthMeters': segmentLengthMeters,
    'targetPaceMinKm': targetPaceMinKm,
    'elevationGainMeters': elevationGainMeters,
    'latitude': latitude,
    'longitude': longitude,
    'endLatitude': endLatitude,
    'endLongitude': endLongitude,
    'aiRecordHolderName': aiRecordHolderName,
    'aiRecordTimeSeconds': aiRecordTimeSeconds,
    'playerBestTimeSeconds': playerBestTimeSeconds,
    'isPlayerCrownChampion': isPlayerCrownChampion,
    'dailyDividendsCrystals': dailyDividendsCrystals,
    'lastAttemptDate': lastAttemptDate?.toIso8601String(),
  };

  factory ConquestSpeedTrap.fromJson(Map<String, dynamic> json) =>
      ConquestSpeedTrap(
        id: json['id'] as String,
        name: json['name'] as String,
        discipline: json['discipline'] as String? ?? 'running',
        segmentLengthMeters: (json['segmentLengthMeters'] as num).toDouble(),
        targetPaceMinKm: (json['targetPaceMinKm'] as num).toDouble(),
        elevationGainMeters:
            (json['elevationGainMeters'] as num?)?.toDouble() ?? 0.0,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        endLatitude: (json['endLatitude'] as num).toDouble(),
        endLongitude: (json['endLongitude'] as num).toDouble(),
        aiRecordHolderName: json['aiRecordHolderName'] as String,
        aiRecordTimeSeconds: (json['aiRecordTimeSeconds'] as num).toInt(),
        playerBestTimeSeconds: (json['playerBestTimeSeconds'] as num?)?.toInt(),
        isPlayerCrownChampion: json['isPlayerCrownChampion'] as bool? ?? false,
        dailyDividendsCrystals:
            (json['dailyDividendsCrystals'] as num?)?.toInt() ?? 50,
        lastAttemptDate: json['lastAttemptDate'] != null
            ? DateTime.tryParse(json['lastAttemptDate'] as String)
            : null,
      );
}

/// Tactical energy link between adjacent captured hexes or modules.
class ConquestPowerGridLink {
  final String sourceHexId;
  final String targetHexId;
  final double sourceLat;
  final double sourceLng;
  final double targetLat;
  final double targetLng;
  final int energyFlowLevel;
  final bool isActive;
  final double synergyMultiplier;

  const ConquestPowerGridLink({
    required this.sourceHexId,
    required this.targetHexId,
    required this.sourceLat,
    required this.sourceLng,
    required this.targetLat,
    required this.targetLng,
    this.energyFlowLevel = 1,
    this.isActive = true,
    this.synergyMultiplier = 1.25,
  });

  Map<String, dynamic> toJson() => {
    'sourceHexId': sourceHexId,
    'targetHexId': targetHexId,
    'sourceLat': sourceLat,
    'sourceLng': sourceLng,
    'targetLat': targetLat,
    'targetLng': targetLng,
    'energyFlowLevel': energyFlowLevel,
    'isActive': isActive,
    'synergyMultiplier': synergyMultiplier,
  };

  factory ConquestPowerGridLink.fromJson(Map<String, dynamic> json) =>
      ConquestPowerGridLink(
        sourceHexId: json['sourceHexId'] as String,
        targetHexId: json['targetHexId'] as String,
        sourceLat: (json['sourceLat'] as num).toDouble(),
        sourceLng: (json['sourceLng'] as num).toDouble(),
        targetLat: (json['targetLat'] as num).toDouble(),
        targetLng: (json['targetLng'] as num).toDouble(),
        energyFlowLevel: (json['energyFlowLevel'] as num?)?.toInt() ?? 1,
        isActive: json['isActive'] as bool? ?? true,
        synergyMultiplier:
            (json['synergyMultiplier'] as num?)?.toDouble() ?? 1.25,
      );
}

/// Emergency offline swarm incursion requiring an urgent workout to defend territory.
class ConquestEmergencyIncursion {
  final String incursionId;
  final String targetSectorName;
  final String invadingFaction;
  final int threatLevel;
  final DateTime expiresAt;
  final double requiredDistanceKm;
  final double? requiredMaxPaceMinKm;
  final int crystalBounty;
  final bool isRepelled;
  final bool isFailed;

  const ConquestEmergencyIncursion({
    required this.incursionId,
    required this.targetSectorName,
    required this.invadingFaction,
    this.threatLevel = 2,
    required this.expiresAt,
    this.requiredDistanceKm = 3.0,
    this.requiredMaxPaceMinKm,
    this.crystalBounty = 350,
    this.isRepelled = false,
    this.isFailed = false,
  });

  String get id => incursionId;
  String get title => '🚨 NOUZOVÝ POPLACH: $invadingFaction';
  bool isExpiredAt(DateTime now) => now.isAfter(expiresAt);

  Duration get timeRemaining {
    final diff = expiresAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get formattedTimeRemaining {
    final rem = timeRemaining;
    if (rem == Duration.zero) return 'Vypršelo!';
    final h = rem.inHours;
    final m = rem.inMinutes % 60;
    return '${h}h ${m}m zbývá';
  }

  ConquestEmergencyIncursion copyWith({bool? isRepelled, bool? isFailed}) {
    return ConquestEmergencyIncursion(
      incursionId: incursionId,
      targetSectorName: targetSectorName,
      invadingFaction: invadingFaction,
      threatLevel: threatLevel,
      expiresAt: expiresAt,
      requiredDistanceKm: requiredDistanceKm,
      requiredMaxPaceMinKm: requiredMaxPaceMinKm,
      crystalBounty: crystalBounty,
      isRepelled: isRepelled ?? this.isRepelled,
      isFailed: isFailed ?? this.isFailed,
    );
  }

  Map<String, dynamic> toJson() => {
    'incursionId': incursionId,
    'targetSectorName': targetSectorName,
    'invadingFaction': invadingFaction,
    'threatLevel': threatLevel,
    'expiresAt': expiresAt.toIso8601String(),
    'requiredDistanceKm': requiredDistanceKm,
    'requiredMaxPaceMinKm': requiredMaxPaceMinKm,
    'crystalBounty': crystalBounty,
    'isRepelled': isRepelled,
    'isFailed': isFailed,
  };

  factory ConquestEmergencyIncursion.fromJson(
    Map<String, dynamic> json,
  ) => ConquestEmergencyIncursion(
    incursionId: json['incursionId'] as String,
    targetSectorName: json['targetSectorName'] as String,
    invadingFaction: json['invadingFaction'] as String,
    threatLevel: (json['threatLevel'] as num?)?.toInt() ?? 2,
    expiresAt:
        DateTime.tryParse(json['expiresAt'] as String) ??
        DateTime.now().add(const Duration(hours: 18)),
    requiredDistanceKm: (json['requiredDistanceKm'] as num?)?.toDouble() ?? 3.0,
    requiredMaxPaceMinKm: (json['requiredMaxPaceMinKm'] as num?)?.toDouble(),
    crystalBounty: (json['crystalBounty'] as num?)?.toInt() ?? 350,
    isRepelled: json['isRepelled'] as bool? ?? false,
    isFailed: json['isFailed'] as bool? ?? false,
  );
}

/// District Governorship & anti-inactivity mechanic.
/// Athlete holds the title of District Governor as long as they maintain physical activity.
/// If inactive for too long (> 24-48 hours), rival factions prepare a Coup d'État to seize control.
/// An offline workout (min 2.5 km) quells the rebellion, suppresses the coup, and secures the sovereignty.
class ConquestDistrictGovernor {
  final String districtName;
  final bool isGovernor;
  final String governorRankTitle;
  final double hoursUntilCoup;
  final String coupThreatenedRivalName;
  final double requiredWorkoutKmToQuell;
  final int dailyYieldNanocrystals;
  final DateTime? lastSuppressedDate;

  const ConquestDistrictGovernor({
    this.districtName = 'Centrální Metropole',
    this.isGovernor = true,
    this.governorRankTitle = 'Vrchní Guvernér Sektoru',
    this.hoursUntilCoup = 48.0,
    this.coupThreatenedRivalName = 'Syndikát Černého Křemene',
    this.requiredWorkoutKmToQuell = 2.5,
    this.dailyYieldNanocrystals = 120,
    this.lastSuppressedDate,
  });

  bool get isUnderThreat =>
      isGovernor && hoursUntilCoup < 24.0 && hoursUntilCoup > 0.0;
  bool get hasCoupOccurred => isGovernor && hoursUntilCoup <= 0.0;

  String get formattedCoupCountdown {
    if (hoursUntilCoup <= 0.0) return 'PUČ PROBÍHÁ! Vláda svržena!';
    final h = hoursUntilCoup.floor();
    final m = ((hoursUntilCoup - h) * 60).round();
    return '${h}h ${m}m do převratu';
  }

  ConquestDistrictGovernor copyWith({
    String? districtName,
    bool? isGovernor,
    String? governorRankTitle,
    double? hoursUntilCoup,
    String? coupThreatenedRivalName,
    double? requiredWorkoutKmToQuell,
    int? dailyYieldNanocrystals,
    DateTime? lastSuppressedDate,
  }) {
    return ConquestDistrictGovernor(
      districtName: districtName ?? this.districtName,
      isGovernor: isGovernor ?? this.isGovernor,
      governorRankTitle: governorRankTitle ?? this.governorRankTitle,
      hoursUntilCoup: hoursUntilCoup ?? this.hoursUntilCoup,
      coupThreatenedRivalName:
          coupThreatenedRivalName ?? this.coupThreatenedRivalName,
      requiredWorkoutKmToQuell:
          requiredWorkoutKmToQuell ?? this.requiredWorkoutKmToQuell,
      dailyYieldNanocrystals:
          dailyYieldNanocrystals ?? this.dailyYieldNanocrystals,
      lastSuppressedDate: lastSuppressedDate ?? this.lastSuppressedDate,
    );
  }

  Map<String, dynamic> toJson() => {
    'districtName': districtName,
    'isGovernor': isGovernor,
    'governorRankTitle': governorRankTitle,
    'hoursUntilCoup': hoursUntilCoup,
    'coupThreatenedRivalName': coupThreatenedRivalName,
    'requiredWorkoutKmToQuell': requiredWorkoutKmToQuell,
    'dailyYieldNanocrystals': dailyYieldNanocrystals,
    'lastSuppressedDate': lastSuppressedDate?.toIso8601String(),
  };

  factory ConquestDistrictGovernor.fromJson(Map<String, dynamic> json) =>
      ConquestDistrictGovernor(
        districtName: json['districtName'] as String? ?? 'Centrální Metropole',
        isGovernor: json['isGovernor'] as bool? ?? true,
        governorRankTitle:
            json['governorRankTitle'] as String? ?? 'Vrchní Guvernér Sektoru',
        hoursUntilCoup: (json['hoursUntilCoup'] as num?)?.toDouble() ?? 48.0,
        coupThreatenedRivalName:
            json['coupThreatenedRivalName'] as String? ??
            'Syndikát Černého Křemene',
        requiredWorkoutKmToQuell:
            (json['requiredWorkoutKmToQuell'] as num?)?.toDouble() ?? 2.5,
        dailyYieldNanocrystals:
            (json['dailyYieldNanocrystals'] as num?)?.toInt() ?? 120,
        lastSuppressedDate: json['lastSuppressedDate'] != null
            ? DateTime.tryParse(json['lastSuppressedDate'] as String)
            : null,
      );
}

/// Tactical consumable forged with Nanite Crystals in the offline Cyber-Forge.
class ConquestNaniteBooster {
  final String id;
  final String
  type; // 'kinetic_overdrive', 'shield_regenerator', 'governor_diplomacy', 'radar_amplifier'
  final String title;
  final String description;
  final String iconEmoji;
  final int crystalCost;
  final bool isActive;
  final int durationWorkouts;
  final DateTime? activatedAt;

  const ConquestNaniteBooster({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.crystalCost,
    this.isActive = false,
    this.durationWorkouts = 1,
    this.activatedAt,
  });

  ConquestNaniteBooster copyWith({
    bool? isActive,
    int? durationWorkouts,
    DateTime? activatedAt,
  }) {
    return ConquestNaniteBooster(
      id: id,
      type: type,
      title: title,
      description: description,
      iconEmoji: iconEmoji,
      crystalCost: crystalCost,
      isActive: isActive ?? this.isActive,
      durationWorkouts: durationWorkouts ?? this.durationWorkouts,
      activatedAt: activatedAt ?? this.activatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'description': description,
    'iconEmoji': iconEmoji,
    'crystalCost': crystalCost,
    'isActive': isActive,
    'durationWorkouts': durationWorkouts,
    'activatedAt': activatedAt?.toIso8601String(),
  };

  factory ConquestNaniteBooster.fromJson(Map<String, dynamic> json) =>
      ConquestNaniteBooster(
        id: json['id'] as String,
        type: json['type'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        iconEmoji: json['iconEmoji'] as String? ?? '🧪',
        crystalCost: (json['crystalCost'] as num?)?.toInt() ?? 150,
        isActive: json['isActive'] as bool? ?? false,
        durationWorkouts: (json['durationWorkouts'] as num?)?.toInt() ?? 1,
        activatedAt: json['activatedAt'] != null
            ? DateTime.tryParse(json['activatedAt'] as String)
            : null,
      );
}

/// Athlete's mastery of specific running biomes (Urban, Trail, Elevation, Riverfront).
class ConquestBiomeMastery {
  final String biomeName;
  final String iconEmoji;
  final double loggedKm;
  final int level; // 1 (Průzkumník), 2 (Strážce biomu), 3 (Pán biomu)
  final String activePerk;
  final double nextLevelKm;

  const ConquestBiomeMastery({
    required this.biomeName,
    required this.iconEmoji,
    this.loggedKm = 0.0,
    this.level = 1,
    required this.activePerk,
    this.nextLevelKm = 15.0,
  });

  double get progress => (loggedKm / nextLevelKm).clamp(0.0, 1.0);
  bool get isMaxLevel => level >= 3;

  String get levelTitle {
    if (level == 1) return 'Průzkumník biomu (I)';
    if (level == 2) return 'Strážce biomu (II)';
    return 'Apex Vládce biomu (III)';
  }

  ConquestBiomeMastery copyWith({
    double? loggedKm,
    int? level,
    String? activePerk,
    double? nextLevelKm,
  }) {
    return ConquestBiomeMastery(
      biomeName: biomeName,
      iconEmoji: iconEmoji,
      loggedKm: loggedKm ?? this.loggedKm,
      level: level ?? this.level,
      activePerk: activePerk ?? this.activePerk,
      nextLevelKm: nextLevelKm ?? this.nextLevelKm,
    );
  }

  Map<String, dynamic> toJson() => {
    'biomeName': biomeName,
    'iconEmoji': iconEmoji,
    'loggedKm': loggedKm,
    'level': level,
    'activePerk': activePerk,
    'nextLevelKm': nextLevelKm,
  };

  factory ConquestBiomeMastery.fromJson(Map<String, dynamic> json) =>
      ConquestBiomeMastery(
        biomeName: json['biomeName'] as String,
        iconEmoji: json['iconEmoji'] as String? ?? '🌲',
        loggedKm: (json['loggedKm'] as num?)?.toDouble() ?? 0.0,
        level: (json['level'] as num?)?.toInt() ?? 1,
        activePerk: json['activePerk'] as String? ?? '',
        nextLevelKm: (json['nextLevelKm'] as num?)?.toDouble() ?? 15.0,
      );
}

/// Autonomous Patrol Drone deployed to monitor and protect district sectors.
class ConquestPatrolDrone {
  final String id;
  final String name; // e.g. "Dron Sokol-1", "Interceptor Šerif-9"
  final String callsign; // e.g. "SKL-01"
  final String assignedSectorId; // 'alfa', 'beta', 'gamma', 'delta'
  final String assignedSectorName;
  final String role; // 'recon', 'interceptor', 'harvester'
  final String iconEmoji; // '🛸', '🛰️', '🦅'
  final double flightBatteryHours; // 0.0 to 48.0 hours
  final double maxBatteryHours; // 48.0 hours
  final bool isAirborne; // true if battery > 0
  final bool isEmergencyLanded; // true if battery == 0
  final int dailyYieldCrystals; // e.g. 45
  final String dronePerkDescription;
  final DateTime? lastRechargedAt;

  const ConquestPatrolDrone({
    required this.id,
    required this.name,
    required this.callsign,
    required this.assignedSectorId,
    required this.assignedSectorName,
    this.role = 'recon',
    this.iconEmoji = '🛸',
    this.flightBatteryHours = 36.0,
    this.maxBatteryHours = 48.0,
    this.isAirborne = true,
    this.isEmergencyLanded = false,
    this.dailyYieldCrystals = 45,
    required this.dronePerkDescription,
    this.lastRechargedAt,
  });

  double get batteryRatio =>
      (flightBatteryHours / maxBatteryHours).clamp(0.0, 1.0);

  bool get isLowBattery => flightBatteryHours < 12.0 && !isEmergencyLanded;

  String get formattedStatus {
    if (isEmergencyLanded) return 'Nouzové přistání (vybitá baterie)';
    if (isLowBattery) {
      return 'Kritický stav baterie (${flightBatteryHours.toStringAsFixed(1)}h)';
    }
    return 'Na hlídce (${flightBatteryHours.toStringAsFixed(1)}h)';
  }

  ConquestPatrolDrone copyWith({
    String? assignedSectorId,
    String? assignedSectorName,
    double? flightBatteryHours,
    bool? isAirborne,
    bool? isEmergencyLanded,
    DateTime? lastRechargedAt,
  }) {
    return ConquestPatrolDrone(
      id: id,
      name: name,
      callsign: callsign,
      assignedSectorId: assignedSectorId ?? this.assignedSectorId,
      assignedSectorName: assignedSectorName ?? this.assignedSectorName,
      role: role,
      iconEmoji: iconEmoji,
      flightBatteryHours: flightBatteryHours ?? this.flightBatteryHours,
      maxBatteryHours: maxBatteryHours,
      isAirborne: isAirborne ?? this.isAirborne,
      isEmergencyLanded: isEmergencyLanded ?? this.isEmergencyLanded,
      dailyYieldCrystals: dailyYieldCrystals,
      dronePerkDescription: dronePerkDescription,
      lastRechargedAt: lastRechargedAt ?? this.lastRechargedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'callsign': callsign,
    'assignedSectorId': assignedSectorId,
    'assignedSectorName': assignedSectorName,
    'role': role,
    'iconEmoji': iconEmoji,
    'flightBatteryHours': flightBatteryHours,
    'maxBatteryHours': maxBatteryHours,
    'isAirborne': isAirborne,
    'isEmergencyLanded': isEmergencyLanded,
    'dailyYieldCrystals': dailyYieldCrystals,
    'dronePerkDescription': dronePerkDescription,
    'lastRechargedAt': lastRechargedAt?.toIso8601String(),
  };

  factory ConquestPatrolDrone.fromJson(Map<String, dynamic> json) =>
      ConquestPatrolDrone(
        id: json['id'] as String,
        name: json['name'] as String,
        callsign: json['callsign'] as String,
        assignedSectorId: json['assignedSectorId'] as String,
        assignedSectorName: json['assignedSectorName'] as String,
        role: json['role'] as String? ?? 'recon',
        iconEmoji: json['iconEmoji'] as String? ?? '🛸',
        flightBatteryHours:
            (json['flightBatteryHours'] as num?)?.toDouble() ?? 36.0,
        maxBatteryHours: (json['maxBatteryHours'] as num?)?.toDouble() ?? 48.0,
        isAirborne: json['isAirborne'] as bool? ?? true,
        isEmergencyLanded: json['isEmergencyLanded'] as bool? ?? false,
        dailyYieldCrystals: (json['dailyYieldCrystals'] as num?)?.toInt() ?? 45,
        dronePerkDescription: json['dronePerkDescription'] as String? ?? '',
        lastRechargedAt: json['lastRechargedAt'] != null
            ? DateTime.tryParse(json['lastRechargedAt'] as String)
            : null,
      );
}

/// Tactical athletic expedition pushing runners beyond ordinary boundaries.
class ConquestExpedition {
  final String id;
  final String title;
  final String description;
  final String category; // 'elevation', 'endurance', 'speed', 'dawn'
  final String iconEmoji;
  final double requiredDistanceKm;
  final double requiredElevationMeters;
  final double? maxPaceMinKm;
  final String timeWindow; // 'dawn', 'night', 'any'
  final double currentDistanceKm;
  final double currentElevationMeters;
  final bool isCompleted;
  final bool isClaimed;
  final int rewardCrystals;
  final String rewardVaultTitle;
  final String unlockedPerkDescription;

  const ConquestExpedition({
    required this.id,
    required this.title,
    required this.description,
    this.category = 'endurance',
    this.iconEmoji = '🏃',
    this.requiredDistanceKm = 10.0,
    this.requiredElevationMeters = 0.0,
    this.maxPaceMinKm,
    this.timeWindow = 'any',
    this.currentDistanceKm = 0.0,
    this.currentElevationMeters = 0.0,
    this.isCompleted = false,
    this.isClaimed = false,
    this.rewardCrystals = 500,
    required this.rewardVaultTitle,
    required this.unlockedPerkDescription,
  });

  double get progressRatio {
    if (isCompleted) return 1.0;
    if (requiredElevationMeters > 0) {
      return (currentElevationMeters / requiredElevationMeters).clamp(0.0, 1.0);
    }
    return (currentDistanceKm / requiredDistanceKm).clamp(0.0, 1.0);
  }

  String get formattedRequirement {
    if (requiredElevationMeters > 0) {
      return '${requiredElevationMeters.toStringAsFixed(0)}m převýšení v jednom tréninku';
    }
    if (maxPaceMinKm != null) {
      final pM = maxPaceMinKm!.floor();
      final pS = ((maxPaceMinKm! - pM) * 60).round();
      return '${requiredDistanceKm.toStringAsFixed(1)} km s tempem pod $pM:${pS.toString().padLeft(2, '0')} /km';
    }
    if (timeWindow == 'dawn') {
      return '${requiredDistanceKm.toStringAsFixed(1)} km ranní běh před 8:00';
    }
    return '${requiredDistanceKm.toStringAsFixed(1)} km souvislý vytrvalostní běh';
  }

  ConquestExpedition copyWith({
    double? currentDistanceKm,
    double? currentElevationMeters,
    bool? isCompleted,
    bool? isClaimed,
  }) {
    return ConquestExpedition(
      id: id,
      title: title,
      description: description,
      category: category,
      iconEmoji: iconEmoji,
      requiredDistanceKm: requiredDistanceKm,
      requiredElevationMeters: requiredElevationMeters,
      maxPaceMinKm: maxPaceMinKm,
      timeWindow: timeWindow,
      currentDistanceKm: currentDistanceKm ?? this.currentDistanceKm,
      currentElevationMeters:
          currentElevationMeters ?? this.currentElevationMeters,
      isCompleted: isCompleted ?? this.isCompleted,
      isClaimed: isClaimed ?? this.isClaimed,
      rewardCrystals: rewardCrystals,
      rewardVaultTitle: rewardVaultTitle,
      unlockedPerkDescription: unlockedPerkDescription,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'iconEmoji': iconEmoji,
    'requiredDistanceKm': requiredDistanceKm,
    'requiredElevationMeters': requiredElevationMeters,
    'maxPaceMinKm': maxPaceMinKm,
    'timeWindow': timeWindow,
    'currentDistanceKm': currentDistanceKm,
    'currentElevationMeters': currentElevationMeters,
    'isCompleted': isCompleted,
    'isClaimed': isClaimed,
    'rewardCrystals': rewardCrystals,
    'rewardVaultTitle': rewardVaultTitle,
    'unlockedPerkDescription': unlockedPerkDescription,
  };

  factory ConquestExpedition.fromJson(
    Map<String, dynamic> json,
  ) => ConquestExpedition(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    category: json['category'] as String? ?? 'endurance',
    iconEmoji: json['iconEmoji'] as String? ?? '🏃',
    requiredDistanceKm:
        (json['requiredDistanceKm'] as num?)?.toDouble() ?? 10.0,
    requiredElevationMeters:
        (json['requiredElevationMeters'] as num?)?.toDouble() ?? 0.0,
    maxPaceMinKm: (json['maxPaceMinKm'] as num?)?.toDouble(),
    timeWindow: json['timeWindow'] as String? ?? 'any',
    currentDistanceKm: (json['currentDistanceKm'] as num?)?.toDouble() ?? 0.0,
    currentElevationMeters:
        (json['currentElevationMeters'] as num?)?.toDouble() ?? 0.0,
    isCompleted: json['isCompleted'] as bool? ?? false,
    isClaimed: json['isClaimed'] as bool? ?? false,
    rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 500,
    rewardVaultTitle: json['rewardVaultTitle'] as String? ?? '',
    unlockedPerkDescription: json['unlockedPerkDescription'] as String? ?? '',
  );
}

/// Territorial war banner planted in conquered sectors, fortified by physical runs.
class ConquestWarBanner {
  final String id;
  final String sectorId;
  final String sectorName;
  final String bannerType; // 'resilience', 'lightning', 'alpine', 'sentinel'
  final String title;
  final String sigilEmoji;
  final int level; // 1 to 5
  final double defenseMultiplier; // e.g. 1.25 -> 25% defense boost
  final double yieldBonusMultiplier; // e.g. 1.30 -> 30% bonus points/crystals
  final String motto;
  final DateTime plantedAt;
  final DateTime? lastFortifiedAt;
  final double requiredKmToUpgrade;
  final double currentFortifyKm;

  const ConquestWarBanner({
    required this.id,
    required this.sectorId,
    required this.sectorName,
    this.bannerType = 'resilience',
    required this.title,
    this.sigilEmoji = '🚩',
    this.level = 1,
    this.defenseMultiplier = 1.25,
    this.yieldBonusMultiplier = 1.20,
    required this.motto,
    required this.plantedAt,
    this.lastFortifiedAt,
    this.requiredKmToUpgrade = 10.0,
    this.currentFortifyKm = 0.0,
  });

  double get progressRatio =>
      (currentFortifyKm / requiredKmToUpgrade).clamp(0.0, 1.0);

  bool get isMaxLevel => level >= 5;

  String get typeLabel {
    switch (bannerType) {
      case 'resilience':
        return 'Prapor Vytrvalosti';
      case 'lightning':
        return 'Prapor Blesku';
      case 'alpine':
        return 'Prapor Horských Výšek';
      case 'sentinel':
        return 'Prapor Nočního Strážce';
      default:
        return 'Válečný Prapor';
    }
  }

  String get bonusSummary {
    final defPct = ((defenseMultiplier - 1.0) * 100).round();
    final yldPct = ((yieldBonusMultiplier - 1.0) * 100).round();
    return '+$defPct% obrana sektoru • +$yldPct% bodový zisk';
  }

  ConquestWarBanner copyWith({
    int? level,
    double? defenseMultiplier,
    double? yieldBonusMultiplier,
    DateTime? lastFortifiedAt,
    double? requiredKmToUpgrade,
    double? currentFortifyKm,
  }) {
    return ConquestWarBanner(
      id: id,
      sectorId: sectorId,
      sectorName: sectorName,
      bannerType: bannerType,
      title: title,
      sigilEmoji: sigilEmoji,
      level: level ?? this.level,
      defenseMultiplier: defenseMultiplier ?? this.defenseMultiplier,
      yieldBonusMultiplier: yieldBonusMultiplier ?? this.yieldBonusMultiplier,
      motto: motto,
      plantedAt: plantedAt,
      lastFortifiedAt: lastFortifiedAt ?? this.lastFortifiedAt,
      requiredKmToUpgrade: requiredKmToUpgrade ?? this.requiredKmToUpgrade,
      currentFortifyKm: currentFortifyKm ?? this.currentFortifyKm,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'bannerType': bannerType,
    'title': title,
    'sigilEmoji': sigilEmoji,
    'level': level,
    'defenseMultiplier': defenseMultiplier,
    'yieldBonusMultiplier': yieldBonusMultiplier,
    'motto': motto,
    'plantedAt': plantedAt.toIso8601String(),
    'lastFortifiedAt': lastFortifiedAt?.toIso8601String(),
    'requiredKmToUpgrade': requiredKmToUpgrade,
    'currentFortifyKm': currentFortifyKm,
  };

  factory ConquestWarBanner.fromJson(Map<String, dynamic> json) =>
      ConquestWarBanner(
        id: json['id'] as String,
        sectorId: json['sectorId'] as String,
        sectorName: json['sectorName'] as String,
        bannerType: json['bannerType'] as String? ?? 'resilience',
        title: json['title'] as String,
        sigilEmoji: json['sigilEmoji'] as String? ?? '🚩',
        level: (json['level'] as num?)?.toInt() ?? 1,
        defenseMultiplier:
            (json['defenseMultiplier'] as num?)?.toDouble() ?? 1.25,
        yieldBonusMultiplier:
            (json['yieldBonusMultiplier'] as num?)?.toDouble() ?? 1.20,
        motto: json['motto'] as String? ?? 'Neprojdou!',
        plantedAt: json['plantedAt'] != null
            ? (DateTime.tryParse(json['plantedAt'] as String) ?? DateTime.now())
            : DateTime.now(),
        lastFortifiedAt: json['lastFortifiedAt'] != null
            ? DateTime.tryParse(json['lastFortifiedAt'] as String)
            : null,
        requiredKmToUpgrade:
            (json['requiredKmToUpgrade'] as num?)?.toDouble() ?? 10.0,
        currentFortifyKm: (json['currentFortifyKm'] as num?)?.toDouble() ?? 0.0,
      );
}

/// Physical athletic rune that can be forged through real GPS workouts
/// and socketed into territorial relics for specialized bonuses.
class ConquestKineticRune {
  final String id;
  final String name;
  final String
  runeType; // 'thunderstep', 'iron_breath', 'alpine_ascent', 'night_phantom', 'titan_strike'
  final String iconEmoji;
  final String description;
  final String physicalUnlockCondition;
  final String socketBonusDescription;
  final double bonusMultiplier;
  final bool isForged;
  final DateTime? forgedAt;
  final String? socketedRelicId;

  const ConquestKineticRune({
    required this.id,
    required this.name,
    required this.runeType,
    required this.iconEmoji,
    required this.description,
    required this.physicalUnlockCondition,
    required this.socketBonusDescription,
    this.bonusMultiplier = 1.20,
    this.isForged = false,
    this.forgedAt,
    this.socketedRelicId,
  });

  bool get isSocketed => socketedRelicId != null && socketedRelicId!.isNotEmpty;

  ConquestKineticRune copyWith({
    bool? isForged,
    DateTime? forgedAt,
    String? socketedRelicId,
    bool clearSocket = false,
  }) {
    return ConquestKineticRune(
      id: id,
      name: name,
      runeType: runeType,
      iconEmoji: iconEmoji,
      description: description,
      physicalUnlockCondition: physicalUnlockCondition,
      socketBonusDescription: socketBonusDescription,
      bonusMultiplier: bonusMultiplier,
      isForged: isForged ?? this.isForged,
      forgedAt: forgedAt ?? this.forgedAt,
      socketedRelicId: clearSocket
          ? null
          : (socketedRelicId ?? this.socketedRelicId),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'runeType': runeType,
    'iconEmoji': iconEmoji,
    'description': description,
    'physicalUnlockCondition': physicalUnlockCondition,
    'socketBonusDescription': socketBonusDescription,
    'bonusMultiplier': bonusMultiplier,
    'isForged': isForged,
    'forgedAt': forgedAt?.toIso8601String(),
    'socketedRelicId': socketedRelicId,
  };

  factory ConquestKineticRune.fromJson(Map<String, dynamic> json) =>
      ConquestKineticRune(
        id: json['id'] as String,
        name: json['name'] as String,
        runeType: json['runeType'] as String? ?? 'thunderstep',
        iconEmoji: json['iconEmoji'] as String? ?? '💎',
        description: json['description'] as String? ?? '',
        physicalUnlockCondition:
            json['physicalUnlockCondition'] as String? ?? '',
        socketBonusDescription: json['socketBonusDescription'] as String? ?? '',
        bonusMultiplier: (json['bonusMultiplier'] as num?)?.toDouble() ?? 1.20,
        isForged: json['isForged'] as bool? ?? false,
        forgedAt: json['forgedAt'] != null
            ? DateTime.tryParse(json['forgedAt'] as String)
            : null,
        socketedRelicId: json['socketedRelicId'] as String?,
      );
}

/// An enemy faction stronghold citadel that players can assault and raid via physical workouts.
class ConquestCitadelRaid {
  final String id;
  final String name;
  final String factionName;
  final String factionBadge;
  final String factionColorHex;
  final String loreDescription;
  final double totalCitadelHp;
  final double currentDamageDealt;
  final int currentPhase; // 1: Vnější bašty, 2: Silové pole, 3: Jádro citadely
  final bool isBreached;
  final DateTime? breachedAt;
  final int bountyNanoCrystals;
  final int bountyWarChestCharge;
  final String conquestTrophyTitle;
  final String activePerkUnlocked;
  final bool isActiveRaidTarget;

  const ConquestCitadelRaid({
    required this.id,
    required this.name,
    required this.factionName,
    required this.factionBadge,
    required this.factionColorHex,
    required this.loreDescription,
    required this.totalCitadelHp,
    this.currentDamageDealt = 0.0,
    this.currentPhase = 1,
    this.isBreached = false,
    this.breachedAt,
    required this.bountyNanoCrystals,
    this.bountyWarChestCharge = 50,
    required this.conquestTrophyTitle,
    required this.activePerkUnlocked,
    this.isActiveRaidTarget = false,
  });

  double get remainingHp => math.max(0.0, totalCitadelHp - currentDamageDealt);
  double get healthRatio => totalCitadelHp <= 0
      ? 0.0
      : (remainingHp / totalCitadelHp).clamp(0.0, 1.0);
  double get damageProgressRatio => totalCitadelHp <= 0
      ? 1.0
      : (currentDamageDealt / totalCitadelHp).clamp(0.0, 1.0);

  ConquestCitadelRaid copyWith({
    double? currentDamageDealt,
    int? currentPhase,
    bool? isBreached,
    DateTime? breachedAt,
    bool? isActiveRaidTarget,
  }) {
    return ConquestCitadelRaid(
      id: id,
      name: name,
      factionName: factionName,
      factionBadge: factionBadge,
      factionColorHex: factionColorHex,
      loreDescription: loreDescription,
      totalCitadelHp: totalCitadelHp,
      currentDamageDealt: currentDamageDealt ?? this.currentDamageDealt,
      currentPhase: currentPhase ?? this.currentPhase,
      isBreached: isBreached ?? this.isBreached,
      breachedAt: breachedAt ?? this.breachedAt,
      bountyNanoCrystals: bountyNanoCrystals,
      bountyWarChestCharge: bountyWarChestCharge,
      conquestTrophyTitle: conquestTrophyTitle,
      activePerkUnlocked: activePerkUnlocked,
      isActiveRaidTarget: isActiveRaidTarget ?? this.isActiveRaidTarget,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'factionName': factionName,
    'factionBadge': factionBadge,
    'factionColorHex': factionColorHex,
    'loreDescription': loreDescription,
    'totalCitadelHp': totalCitadelHp,
    'currentDamageDealt': currentDamageDealt,
    'currentPhase': currentPhase,
    'isBreached': isBreached,
    'breachedAt': breachedAt?.toIso8601String(),
    'bountyNanoCrystals': bountyNanoCrystals,
    'bountyWarChestCharge': bountyWarChestCharge,
    'conquestTrophyTitle': conquestTrophyTitle,
    'activePerkUnlocked': activePerkUnlocked,
    'isActiveRaidTarget': isActiveRaidTarget,
  };

  factory ConquestCitadelRaid.fromJson(
    Map<String, dynamic> json,
  ) => ConquestCitadelRaid(
    id: json['id'] as String,
    name: json['name'] as String,
    factionName: json['factionName'] as String,
    factionBadge: json['factionBadge'] as String? ?? '🏰',
    factionColorHex: json['factionColorHex'] as String? ?? '#EF4444',
    loreDescription: json['loreDescription'] as String? ?? '',
    totalCitadelHp: (json['totalCitadelHp'] as num?)?.toDouble() ?? 25.0,
    currentDamageDealt: (json['currentDamageDealt'] as num?)?.toDouble() ?? 0.0,
    currentPhase: (json['currentPhase'] as num?)?.toInt() ?? 1,
    isBreached: json['isBreached'] as bool? ?? false,
    breachedAt: json['breachedAt'] != null
        ? DateTime.tryParse(json['breachedAt'] as String)
        : null,
    bountyNanoCrystals: (json['bountyNanoCrystals'] as num?)?.toInt() ?? 1000,
    bountyWarChestCharge: (json['bountyWarChestCharge'] as num?)?.toInt() ?? 50,
    conquestTrophyTitle:
        json['conquestTrophyTitle'] as String? ?? 'Pokoritel Citadely',
    activePerkUnlocked: json['activePerkUnlocked'] as String? ?? '',
    isActiveRaidTarget: json['isActiveRaidTarget'] as bool? ?? false,
  );
}

/// Permanent athletic cybernetic augmentation installed in the cyber-forge
/// using Nano-Crystals to grant passive gameplay multipliers.
class ConquestCyberAugment {
  final String id;
  final String name;
  final String
  category; // 'endurance', 'speed', 'combat', 'elevation', 'recon', 'apex'
  final String iconEmoji;
  final String description;
  final int tier; // 1, 2, 3
  final int crystalCost;
  final bool isInstalled;
  final DateTime? installedAt;
  final String perkTitle;
  final String perkDescription;
  final String prerequisiteWorkoutDesc;

  const ConquestCyberAugment({
    required this.id,
    required this.name,
    required this.category,
    required this.iconEmoji,
    required this.description,
    this.tier = 1,
    required this.crystalCost,
    this.isInstalled = false,
    this.installedAt,
    required this.perkTitle,
    required this.perkDescription,
    required this.prerequisiteWorkoutDesc,
  });

  ConquestCyberAugment copyWith({bool? isInstalled, DateTime? installedAt}) {
    return ConquestCyberAugment(
      id: id,
      name: name,
      category: category,
      iconEmoji: iconEmoji,
      description: description,
      tier: tier,
      crystalCost: crystalCost,
      isInstalled: isInstalled ?? this.isInstalled,
      installedAt: installedAt ?? this.installedAt,
      perkTitle: perkTitle,
      perkDescription: perkDescription,
      prerequisiteWorkoutDesc: prerequisiteWorkoutDesc,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'iconEmoji': iconEmoji,
    'description': description,
    'tier': tier,
    'crystalCost': crystalCost,
    'isInstalled': isInstalled,
    'installedAt': installedAt?.toIso8601String(),
    'perkTitle': perkTitle,
    'perkDescription': perkDescription,
    'prerequisiteWorkoutDesc': prerequisiteWorkoutDesc,
  };

  factory ConquestCyberAugment.fromJson(Map<String, dynamic> json) =>
      ConquestCyberAugment(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String? ?? 'endurance',
        iconEmoji: json['iconEmoji'] as String? ?? '⚡',
        description: json['description'] as String? ?? '',
        tier: (json['tier'] as num?)?.toInt() ?? 1,
        crystalCost: (json['crystalCost'] as num?)?.toInt() ?? 250,
        isInstalled: json['isInstalled'] as bool? ?? false,
        installedAt: json['installedAt'] != null
            ? DateTime.tryParse(json['installedAt'] as String)
            : null,
        perkTitle: json['perkTitle'] as String? ?? '',
        perkDescription: json['perkDescription'] as String? ?? '',
        prerequisiteWorkoutDesc:
            json['prerequisiteWorkoutDesc'] as String? ?? '',
      );
}

/// A single objective within an elite multi-stage special warfare operation.
class ConquestOperationObjective {
  final String id;
  final String title;
  final String description;
  final String metricType; // 'distance', 'pace', 'elevation'
  final double targetValue;
  final double currentValue;
  final String unit; // 'km', 'min/km', 'm'
  final bool isCompleted;

  const ConquestOperationObjective({
    required this.id,
    required this.title,
    required this.description,
    required this.metricType,
    required this.targetValue,
    this.currentValue = 0.0,
    required this.unit,
    this.isCompleted = false,
  });

  double get progressRatio =>
      targetValue <= 0 ? 1.0 : (currentValue / targetValue).clamp(0.0, 1.0);

  double get progressFraction => progressRatio;

  String get progressText {
    if (metricType == 'pace') {
      return isCompleted
          ? 'Splněno (${currentValue.toStringAsFixed(2)} $unit)'
          : 'Tempo: ${currentValue > 0 ? currentValue.toStringAsFixed(2) : "--"} / max ${targetValue.toStringAsFixed(2)} $unit';
    }
    return '${currentValue.toStringAsFixed(1)} / ${targetValue.toStringAsFixed(1)} $unit';
  }

  ConquestOperationObjective copyWith({
    double? currentValue,
    bool? isCompleted,
  }) {
    return ConquestOperationObjective(
      id: id,
      title: title,
      description: description,
      metricType: metricType,
      targetValue: targetValue,
      currentValue: currentValue ?? this.currentValue,
      unit: unit,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'metricType': metricType,
    'targetValue': targetValue,
    'currentValue': currentValue,
    'unit': unit,
    'isCompleted': isCompleted,
  };

  factory ConquestOperationObjective.fromJson(Map<String, dynamic> json) =>
      ConquestOperationObjective(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        metricType: json['metricType'] as String? ?? 'distance',
        targetValue: (json['targetValue'] as num?)?.toDouble() ?? 0.0,
        currentValue: (json['currentValue'] as num?)?.toDouble() ?? 0.0,
        unit: json['unit'] as String? ?? 'km',
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

/// An elite multi-objective military-style campaign requiring real GPS athletic effort.
class ConquestSpecialOperation {
  final String id;
  final String codename;
  final String classification; // 'Top Secret', 'Classified', 'Black Ops'
  final String iconBadge;
  final String briefing;
  final List<ConquestOperationObjective> objectives;
  final bool isActive;
  final bool isCompleted;
  final DateTime? completedAt;
  final String rewardMedal;
  final int rewardNanoCrystals;
  final int rewardTreasuryPts;
  final int rewardWarChestCharge;
  final String perkUnlocked;

  const ConquestSpecialOperation({
    required this.id,
    required this.codename,
    required this.classification,
    required this.iconBadge,
    required this.briefing,
    required this.objectives,
    this.isActive = false,
    this.isCompleted = false,
    this.completedAt,
    required this.rewardMedal,
    required this.rewardNanoCrystals,
    required this.rewardTreasuryPts,
    required this.rewardWarChestCharge,
    required this.perkUnlocked,
  });

  String get name => codename;
  int get completedObjectivesCount =>
      objectives.where((o) => o.isCompleted).length;
  double get totalProgressRatio => objectives.isEmpty
      ? 0.0
      : objectives.fold<double>(0.0, (acc, o) => acc + o.progressRatio) /
            objectives.length;
  bool get allObjectivesFinished =>
      objectives.isNotEmpty && objectives.every((o) => o.isCompleted);

  ConquestSpecialOperation copyWith({
    List<ConquestOperationObjective>? objectives,
    bool? isActive,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    return ConquestSpecialOperation(
      id: id,
      codename: codename,
      classification: classification,
      iconBadge: iconBadge,
      briefing: briefing,
      objectives: objectives ?? this.objectives,
      isActive: isActive ?? this.isActive,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      rewardMedal: rewardMedal,
      rewardNanoCrystals: rewardNanoCrystals,
      rewardTreasuryPts: rewardTreasuryPts,
      rewardWarChestCharge: rewardWarChestCharge,
      perkUnlocked: perkUnlocked,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'codename': codename,
    'classification': classification,
    'iconBadge': iconBadge,
    'briefing': briefing,
    'objectives': objectives.map((o) => o.toJson()).toList(),
    'isActive': isActive,
    'isCompleted': isCompleted,
    'completedAt': completedAt?.toIso8601String(),
    'rewardMedal': rewardMedal,
    'rewardNanoCrystals': rewardNanoCrystals,
    'rewardTreasuryPts': rewardTreasuryPts,
    'rewardWarChestCharge': rewardWarChestCharge,
    'perkUnlocked': perkUnlocked,
  };

  factory ConquestSpecialOperation.fromJson(
    Map<String, dynamic> json,
  ) => ConquestSpecialOperation(
    id: json['id'] as String,
    codename: json['codename'] as String,
    classification: json['classification'] as String? ?? 'Classified',
    iconBadge: json['iconBadge'] as String? ?? '🎯',
    briefing: json['briefing'] as String? ?? '',
    objectives:
        (json['objectives'] as List<dynamic>?)
            ?.map(
              (item) => ConquestOperationObjective.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList() ??
        const [],
    isActive: json['isActive'] as bool? ?? false,
    isCompleted: json['isCompleted'] as bool? ?? false,
    completedAt: json['completedAt'] != null
        ? DateTime.tryParse(json['completedAt'] as String)
        : null,
    rewardMedal: json['rewardMedal'] as String? ?? '',
    rewardNanoCrystals: (json['rewardNanoCrystals'] as num?)?.toInt() ?? 500,
    rewardTreasuryPts: (json['rewardTreasuryPts'] as num?)?.toInt() ?? 800,
    rewardWarChestCharge: (json['rewardWarChestCharge'] as num?)?.toInt() ?? 35,
    perkUnlocked: json['perkUnlocked'] as String? ?? '',
  );
}

/// Specialization fields of athletic military combat doctrine.
enum ConquestDoctrineType {
  speedCavalry,
  ironInfantry,
  mountainRangers,
  nightPhantoms;

  String get title {
    switch (this) {
      case ConquestDoctrineType.speedCavalry:
        return 'Kavalerie Blesku';
      case ConquestDoctrineType.ironInfantry:
        return 'Železná Pěchota';
      case ConquestDoctrineType.mountainRangers:
        return 'Horští Lovci';
      case ConquestDoctrineType.nightPhantoms:
        return 'Půlnoční Přízrak';
    }
  }

  String get subtitle {
    switch (this) {
      case ConquestDoctrineType.speedCavalry:
        return 'Rychlost & Intervalový Boj';
      case ConquestDoctrineType.ironInfantry:
        return 'Vytrvalost & Dálkové Tažení';
      case ConquestDoctrineType.mountainRangers:
        return 'Převýšení & Horský Terén';
      case ConquestDoctrineType.nightPhantoms:
        return 'Úsvit & Noční Operace';
    }
  }

  String get iconEmoji {
    switch (this) {
      case ConquestDoctrineType.speedCavalry:
        return '⚡';
      case ConquestDoctrineType.ironInfantry:
        return '🛡️';
      case ConquestDoctrineType.mountainRangers:
        return '🏔️';
      case ConquestDoctrineType.nightPhantoms:
        return '🌙';
    }
  }

  String get badgeCode {
    switch (this) {
      case ConquestDoctrineType.speedCavalry:
        return 'SPD-CAV';
      case ConquestDoctrineType.ironInfantry:
        return 'IRN-INF';
      case ConquestDoctrineType.mountainRangers:
        return 'MTN-RNG';
      case ConquestDoctrineType.nightPhantoms:
        return 'NGH-PHT';
    }
  }

  String get criteriaDescription {
    switch (this) {
      case ConquestDoctrineType.speedCavalry:
        return 'Běh s tempem pod 5:00 min/km (nebo jízda > 25 km/h)';
      case ConquestDoctrineType.ironInfantry:
        return 'Dlouhé výběhy a vytrvalostní trasy nad 3.0 km';
      case ConquestDoctrineType.mountainRangers:
        return 'Nastoupané metry a výběhy kopců nad 15 m převýšení';
      case ConquestDoctrineType.nightPhantoms:
        return 'Tréninky za úsvitu (před 7:30) nebo za šera/noci (po 20:00)';
    }
  }
}

/// A persistent military combat doctrine representing specialized athletic mastery.
class ConquestCombatDoctrine {
  final String id;
  final ConquestDoctrineType type;
  final int level;
  final int currentXp;
  final int xpToNextLevel;
  final int totalXpAccumulated;
  final String rankTitle;
  final List<String> unlockedPerks;
  final int lastXpGain;

  const ConquestCombatDoctrine({
    required this.id,
    required this.type,
    this.level = 1,
    this.currentXp = 0,
    this.xpToNextLevel = 150,
    this.totalXpAccumulated = 0,
    required this.rankTitle,
    this.unlockedPerks = const [],
    this.lastXpGain = 0,
  });

  bool get isMaxLevel => level >= 10;
  double get progressRatio =>
      xpToNextLevel <= 0 ? 1.0 : (currentXp / xpToNextLevel).clamp(0.0, 1.0);
  String get name => type.title;
  String get iconEmoji => type.iconEmoji;

  static String rankForLevel(int lvl) {
    switch (lvl) {
      case 1:
        return 'Kadet';
      case 2:
        return 'Desátník';
      case 3:
        return 'Četař';
      case 4:
        return 'Rotmistr';
      case 5:
        return 'Poručík';
      case 6:
        return 'Kapitán';
      case 7:
        return 'Major';
      case 8:
        return 'Podplukovník';
      case 9:
        return 'Plukovník';
      default:
        return 'Polní Maršál';
    }
  }

  static int requiredXpForLevel(int lvl) {
    return (lvl * 150) + (lvl > 5 ? (lvl - 5) * 100 : 0);
  }

  ConquestCombatDoctrine copyWith({
    int? level,
    int? currentXp,
    int? xpToNextLevel,
    int? totalXpAccumulated,
    String? rankTitle,
    List<String>? unlockedPerks,
    int? lastXpGain,
  }) {
    return ConquestCombatDoctrine(
      id: id,
      type: type,
      level: level ?? this.level,
      currentXp: currentXp ?? this.currentXp,
      xpToNextLevel: xpToNextLevel ?? this.xpToNextLevel,
      totalXpAccumulated: totalXpAccumulated ?? this.totalXpAccumulated,
      rankTitle: rankTitle ?? this.rankTitle,
      unlockedPerks: unlockedPerks ?? this.unlockedPerks,
      lastXpGain: lastXpGain ?? this.lastXpGain,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'level': level,
    'currentXp': currentXp,
    'xpToNextLevel': xpToNextLevel,
    'totalXpAccumulated': totalXpAccumulated,
    'rankTitle': rankTitle,
    'unlockedPerks': unlockedPerks,
    'lastXpGain': lastXpGain,
  };

  factory ConquestCombatDoctrine.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'speedCavalry';
    final doctrineType = ConquestDoctrineType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => ConquestDoctrineType.speedCavalry,
    );
    final lvl = (json['level'] as num?)?.toInt() ?? 1;

    return ConquestCombatDoctrine(
      id: json['id'] as String,
      type: doctrineType,
      level: lvl,
      currentXp: (json['currentXp'] as num?)?.toInt() ?? 0,
      xpToNextLevel:
          (json['xpToNextLevel'] as num?)?.toInt() ?? requiredXpForLevel(lvl),
      totalXpAccumulated: (json['totalXpAccumulated'] as num?)?.toInt() ?? 0,
      rankTitle: json['rankTitle'] as String? ?? rankForLevel(lvl),
      unlockedPerks:
          (json['unlockedPerks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      lastXpGain: (json['lastXpGain'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Tactical armored supply convoy traveling between sector hubs.
/// Runners and cyclists must escort the convoy by meeting workout distance
/// while maintaining max allowed pace and min elevation, otherwise ambushes damage convoy integrity.
class ConquestSupplyConvoy {
  final String id;
  final String
  codename; // e.g. "Konvoj Železná Pěst", "Eskorta Vlk-7", "Apex Nákladní Kolos"
  final String originSectorName; // e.g. "Základna Alfa"
  final String destinationSectorName; // e.g. "Přední Linie Delta"
  final double targetDistanceKm; // e.g. 5.0 km
  final double
  maxAllowedPaceMinKm; // e.g. 5.45 min/km (must be <= this pace or convoy gets ambushed)
  final double minElevationGainM; // e.g. 20.0 m
  final double currentDistanceKm;
  final int integrityPercentage; // 0 - 100%
  final bool
  isDispatched; // true if escort is actively activated for upcoming workouts
  final bool isDelivered; // true if reached targetDistanceKm with integrity > 0
  final bool isAmbushed; // true if integrity dropped to 0%
  final int rewardNanoCrystals;
  final int rewardWarChestCharge;
  final int rewardFortificationHours;
  final String iconBadge; // e.g. '🚚', '🚛', '🛡️', '⚡'
  final DateTime? dispatchedAt;
  final DateTime? deliveredAt;

  const ConquestSupplyConvoy({
    required this.id,
    required this.codename,
    required this.originSectorName,
    required this.destinationSectorName,
    required this.targetDistanceKm,
    this.maxAllowedPaceMinKm = 5.5,
    this.minElevationGainM = 0.0,
    this.currentDistanceKm = 0.0,
    this.integrityPercentage = 100,
    this.isDispatched = false,
    this.isDelivered = false,
    this.isAmbushed = false,
    this.rewardNanoCrystals = 600,
    this.rewardWarChestCharge = 35,
    this.rewardFortificationHours = 48,
    this.iconBadge = '🚚',
    this.dispatchedAt,
    this.deliveredAt,
  });

  double get progressRatio => targetDistanceKm <= 0
      ? 1.0
      : (currentDistanceKm / targetDistanceKm).clamp(0.0, 1.0);

  bool get isActive => isDispatched && !isDelivered && !isAmbushed;
  bool get canDispatch => !isDispatched && !isDelivered;

  String get formattedPaceRequirement {
    final m = maxAllowedPaceMinKm.floor();
    final s = ((maxAllowedPaceMinKm - m) * 60).round();
    return '≤ $m:${s.toString().padLeft(2, '0')} /km';
  }

  String get routePathLabel => '$originSectorName ➔ $destinationSectorName';

  ConquestSupplyConvoy copyWith({
    String? codename,
    String? originSectorName,
    String? destinationSectorName,
    double? targetDistanceKm,
    double? maxAllowedPaceMinKm,
    double? minElevationGainM,
    double? currentDistanceKm,
    int? integrityPercentage,
    bool? isDispatched,
    bool? isDelivered,
    bool? isAmbushed,
    int? rewardNanoCrystals,
    int? rewardWarChestCharge,
    int? rewardFortificationHours,
    String? iconBadge,
    DateTime? dispatchedAt,
    DateTime? deliveredAt,
  }) {
    return ConquestSupplyConvoy(
      id: id,
      codename: codename ?? this.codename,
      originSectorName: originSectorName ?? this.originSectorName,
      destinationSectorName:
          destinationSectorName ?? this.destinationSectorName,
      targetDistanceKm: targetDistanceKm ?? this.targetDistanceKm,
      maxAllowedPaceMinKm: maxAllowedPaceMinKm ?? this.maxAllowedPaceMinKm,
      minElevationGainM: minElevationGainM ?? this.minElevationGainM,
      currentDistanceKm: currentDistanceKm ?? this.currentDistanceKm,
      integrityPercentage: integrityPercentage ?? this.integrityPercentage,
      isDispatched: isDispatched ?? this.isDispatched,
      isDelivered: isDelivered ?? this.isDelivered,
      isAmbushed: isAmbushed ?? this.isAmbushed,
      rewardNanoCrystals: rewardNanoCrystals ?? this.rewardNanoCrystals,
      rewardWarChestCharge: rewardWarChestCharge ?? this.rewardWarChestCharge,
      rewardFortificationHours:
          rewardFortificationHours ?? this.rewardFortificationHours,
      iconBadge: iconBadge ?? this.iconBadge,
      dispatchedAt: dispatchedAt ?? this.dispatchedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'codename': codename,
    'originSectorName': originSectorName,
    'destinationSectorName': destinationSectorName,
    'targetDistanceKm': targetDistanceKm,
    'maxAllowedPaceMinKm': maxAllowedPaceMinKm,
    'minElevationGainM': minElevationGainM,
    'currentDistanceKm': currentDistanceKm,
    'integrityPercentage': integrityPercentage,
    'isDispatched': isDispatched,
    'isDelivered': isDelivered,
    'isAmbushed': isAmbushed,
    'rewardNanoCrystals': rewardNanoCrystals,
    'rewardWarChestCharge': rewardWarChestCharge,
    'rewardFortificationHours': rewardFortificationHours,
    'iconBadge': iconBadge,
    'dispatchedAt': dispatchedAt?.toIso8601String(),
    'deliveredAt': deliveredAt?.toIso8601String(),
  };

  factory ConquestSupplyConvoy.fromJson(Map<String, dynamic> json) {
    return ConquestSupplyConvoy(
      id: json['id'] as String,
      codename: json['codename'] as String,
      originSectorName: json['originSectorName'] as String,
      destinationSectorName: json['destinationSectorName'] as String,
      targetDistanceKm: (json['targetDistanceKm'] as num?)?.toDouble() ?? 5.0,
      maxAllowedPaceMinKm:
          (json['maxAllowedPaceMinKm'] as num?)?.toDouble() ?? 5.5,
      minElevationGainM: (json['minElevationGainM'] as num?)?.toDouble() ?? 0.0,
      currentDistanceKm: (json['currentDistanceKm'] as num?)?.toDouble() ?? 0.0,
      integrityPercentage:
          (json['integrityPercentage'] as num?)?.toInt() ?? 100,
      isDispatched: json['isDispatched'] as bool? ?? false,
      isDelivered: json['isDelivered'] as bool? ?? false,
      isAmbushed: json['isAmbushed'] as bool? ?? false,
      rewardNanoCrystals: (json['rewardNanoCrystals'] as num?)?.toInt() ?? 600,
      rewardWarChestCharge:
          (json['rewardWarChestCharge'] as num?)?.toInt() ?? 35,
      rewardFortificationHours:
          (json['rewardFortificationHours'] as num?)?.toInt() ?? 48,
      iconBadge: json['iconBadge'] as String? ?? '🚚',
      dispatchedAt: json['dispatchedAt'] != null
          ? DateTime.tryParse(json['dispatchedAt'] as String)
          : null,
      deliveredAt: json['deliveredAt'] != null
          ? DateTime.tryParse(json['deliveredAt'] as String)
          : null,
    );
  }
}

/// Tactical roles for orbital reconnaissance and kinetic strike satellites.
enum ConquestSatelliteRole {
  solarRecon,
  kineticShield,
  tachyonStrike;

  String get label {
    switch (this) {
      case ConquestSatelliteRole.solarRecon:
        return 'Solární průzkumník';
      case ConquestSatelliteRole.kineticShield:
        return 'Iontový kinetický štít';
      case ConquestSatelliteRole.tachyonStrike:
        return 'Tachyonový kinetický paprsek';
    }
  }

  String get shortLabel {
    switch (this) {
      case ConquestSatelliteRole.solarRecon:
        return 'Solární';
      case ConquestSatelliteRole.kineticShield:
        return 'Štít';
      case ConquestSatelliteRole.tachyonStrike:
        return 'Paprsek';
    }
  }

  String get iconEmoji {
    switch (this) {
      case ConquestSatelliteRole.solarRecon:
        return '☀️';
      case ConquestSatelliteRole.kineticShield:
        return '🛡️';
      case ConquestSatelliteRole.tachyonStrike:
        return '⚡';
    }
  }
}

/// Orbital Recon & Kinetic Strike Satellite orbiting in low/geostationary Earth orbit.
/// Calibrated and powered exclusively through genuine athletic GPS workouts.
class ConquestOrbitalSatellite {
  final String id;
  final String codename;
  final ConquestSatelliteRole role;
  final String coverageArea;
  final String physicalRequirementDesc;
  final String perkBenefitDesc;
  final int syncProgressPercentage; // 0 - 100
  final bool isOperational;
  final DateTime? operationalUntil;
  final int availableKineticStrikes;
  final int totalStrikesFired;
  final String orbitVisualAltitude; // e.g. "LEO 420 km", "GEO 35,786 km"

  const ConquestOrbitalSatellite({
    required this.id,
    required this.codename,
    required this.role,
    required this.coverageArea,
    required this.physicalRequirementDesc,
    required this.perkBenefitDesc,
    this.syncProgressPercentage = 0,
    this.isOperational = false,
    this.operationalUntil,
    this.availableKineticStrikes = 0,
    this.totalStrikesFired = 0,
    this.orbitVisualAltitude = 'LEO 450 km',
  });

  bool get isActiveOperational {
    if (!isOperational) return false;
    if (operationalUntil == null) return true;
    return operationalUntil!.isAfter(DateTime.now());
  }

  double get syncRatio => (syncProgressPercentage / 100.0).clamp(0.0, 1.0);

  int get hoursRemaining {
    if (operationalUntil == null) return 0;
    final diff = operationalUntil!.difference(DateTime.now()).inHours;
    return diff > 0 ? diff : 0;
  }

  bool get hasStrikeReady => availableKineticStrikes > 0;

  String get title => codename;

  int get strikesAvailable => availableKineticStrikes;

  ConquestOrbitalSatellite copyWith({
    String? codename,
    ConquestSatelliteRole? role,
    String? coverageArea,
    String? physicalRequirementDesc,
    String? perkBenefitDesc,
    int? syncProgressPercentage,
    bool? isOperational,
    DateTime? operationalUntil,
    int? availableKineticStrikes,
    int? totalStrikesFired,
    String? orbitVisualAltitude,
  }) {
    return ConquestOrbitalSatellite(
      id: id,
      codename: codename ?? this.codename,
      role: role ?? this.role,
      coverageArea: coverageArea ?? this.coverageArea,
      physicalRequirementDesc:
          physicalRequirementDesc ?? this.physicalRequirementDesc,
      perkBenefitDesc: perkBenefitDesc ?? this.perkBenefitDesc,
      syncProgressPercentage:
          syncProgressPercentage ?? this.syncProgressPercentage,
      isOperational: isOperational ?? this.isOperational,
      operationalUntil: operationalUntil ?? this.operationalUntil,
      availableKineticStrikes:
          availableKineticStrikes ?? this.availableKineticStrikes,
      totalStrikesFired: totalStrikesFired ?? this.totalStrikesFired,
      orbitVisualAltitude: orbitVisualAltitude ?? this.orbitVisualAltitude,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'codename': codename,
    'role': role.name,
    'coverageArea': coverageArea,
    'physicalRequirementDesc': physicalRequirementDesc,
    'perkBenefitDesc': perkBenefitDesc,
    'syncProgressPercentage': syncProgressPercentage,
    'isOperational': isOperational,
    'operationalUntil': operationalUntil?.toIso8601String(),
    'availableKineticStrikes': availableKineticStrikes,
    'totalStrikesFired': totalStrikesFired,
    'orbitVisualAltitude': orbitVisualAltitude,
  };

  factory ConquestOrbitalSatellite.fromJson(Map<String, dynamic> json) {
    final roleName = json['role'] as String? ?? 'solarRecon';
    final parsedRole = ConquestSatelliteRole.values.firstWhere(
      (r) => r.name == roleName,
      orElse: () => ConquestSatelliteRole.solarRecon,
    );

    return ConquestOrbitalSatellite(
      id: json['id'] as String,
      codename: json['codename'] as String,
      role: parsedRole,
      coverageArea: json['coverageArea'] as String? ?? 'Celý sektor',
      physicalRequirementDesc: json['physicalRequirementDesc'] as String? ?? '',
      perkBenefitDesc: json['perkBenefitDesc'] as String? ?? '',
      syncProgressPercentage:
          (json['syncProgressPercentage'] as num?)?.toInt() ?? 0,
      isOperational: json['isOperational'] as bool? ?? false,
      operationalUntil: json['operationalUntil'] != null
          ? DateTime.tryParse(json['operationalUntil'] as String)
          : null,
      availableKineticStrikes:
          (json['availableKineticStrikes'] as num?)?.toInt() ?? 0,
      totalStrikesFired: (json['totalStrikesFired'] as num?)?.toInt() ?? 0,
      orbitVisualAltitude:
          json['orbitVisualAltitude'] as String? ?? 'LEO 450 km',
    );
  }
}

/// Subterranean Geothermal Core Drill tapping into tectonic planetary crust and magma chambers.
/// Driven deeper exclusively through physical workout elevation gain (vertical climb meters).
class ConquestGeothermalDrill {
  final String id;
  final String name;
  final String sectorId;
  final String sectorName;
  final double currentDepthMeters;
  final double targetDepthMeters;
  final int tier;
  final int plasmaCoresExtracted;
  final bool isOverheated;
  final DateTime? lastDrilledAt;

  const ConquestGeothermalDrill({
    required this.id,
    required this.name,
    required this.sectorId,
    required this.sectorName,
    this.currentDepthMeters = 0.0,
    this.targetDepthMeters = 1000.0,
    this.tier = 1,
    this.plasmaCoresExtracted = 0,
    this.isOverheated = false,
    this.lastDrilledAt,
  });

  double get depthProgressRatio =>
      (currentDepthMeters / targetDepthMeters).clamp(0.0, 1.0);

  bool get isCoreReached => currentDepthMeters >= targetDepthMeters;

  double get temperatureCelsius => 15.0 + (currentDepthMeters * 0.85);

  String get temperatureFormatted => '${temperatureCelsius.toInt()} °C';

  String get tierName {
    switch (tier) {
      case 1:
        return 'Svrchní kůra (0–250 m)';
      case 2:
        return 'Čedičový zlom (250–500 m)';
      case 3:
        return 'Magmatická komora (500–1000 m)';
      case 4:
      default:
        return 'Planetární jádro (1000+ m)';
    }
  }

  String get stratumColorHex {
    switch (tier) {
      case 1:
        return '#A3E635';
      case 2:
        return '#FB923C';
      case 3:
        return '#EF4444';
      case 4:
      default:
        return '#A855F7';
    }
  }

  ConquestGeothermalDrill copyWith({
    String? name,
    String? sectorId,
    String? sectorName,
    double? currentDepthMeters,
    double? targetDepthMeters,
    int? tier,
    int? plasmaCoresExtracted,
    bool? isOverheated,
    DateTime? lastDrilledAt,
  }) {
    return ConquestGeothermalDrill(
      id: id,
      name: name ?? this.name,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      currentDepthMeters: currentDepthMeters ?? this.currentDepthMeters,
      targetDepthMeters: targetDepthMeters ?? this.targetDepthMeters,
      tier: tier ?? this.tier,
      plasmaCoresExtracted: plasmaCoresExtracted ?? this.plasmaCoresExtracted,
      isOverheated: isOverheated ?? this.isOverheated,
      lastDrilledAt: lastDrilledAt ?? this.lastDrilledAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'currentDepthMeters': currentDepthMeters,
    'targetDepthMeters': targetDepthMeters,
    'tier': tier,
    'plasmaCoresExtracted': plasmaCoresExtracted,
    'isOverheated': isOverheated,
    'lastDrilledAt': lastDrilledAt?.toIso8601String(),
  };

  factory ConquestGeothermalDrill.fromJson(
    Map<String, dynamic> json,
  ) => ConquestGeothermalDrill(
    id: json['id'] as String,
    name: json['name'] as String,
    sectorId: json['sectorId'] as String? ?? 'alfa',
    sectorName: json['sectorName'] as String? ?? 'Sektor Alfa',
    currentDepthMeters: (json['currentDepthMeters'] as num?)?.toDouble() ?? 0.0,
    targetDepthMeters:
        (json['targetDepthMeters'] as num?)?.toDouble() ?? 1000.0,
    tier: (json['tier'] as num?)?.toInt() ?? 1,
    plasmaCoresExtracted: (json['plasmaCoresExtracted'] as num?)?.toInt() ?? 0,
    isOverheated: json['isOverheated'] as bool? ?? false,
    lastDrilledAt: json['lastDrilledAt'] != null
        ? DateTime.tryParse(json['lastDrilledAt'] as String)
        : null,
  );
}

/// Subterranean pneumatic vacuum maglev tube connecting regional sectors.
/// Excavated and powered by athletic speed and tempo workouts.
class ConquestHyperloopLine {
  final String id;
  final String name;
  final String originSectorId;
  final String originSectorName;
  final String destinationSectorId;
  final String destinationSectorName;
  final double totalLengthKm;
  final double excavatedLengthKm;
  final double transitSpeedKmh;
  final double requiredPaceMinKm; // Workout pace required to advance excavation
  final int dailyFreightCrystals;
  final bool isOperational;
  final int totalFreightRunsDispatched;
  final DateTime? lastDispatchedAt;

  const ConquestHyperloopLine({
    required this.id,
    required this.name,
    required this.originSectorId,
    required this.originSectorName,
    required this.destinationSectorId,
    required this.destinationSectorName,
    required this.totalLengthKm,
    this.excavatedLengthKm = 0.0,
    this.transitSpeedKmh = 450.0,
    this.requiredPaceMinKm = 5.30,
    this.dailyFreightCrystals = 180,
    this.isOperational = false,
    this.totalFreightRunsDispatched = 0,
    this.lastDispatchedAt,
  });

  double get excavationProgressRatio => totalLengthKm <= 0
      ? 1.0
      : (excavatedLengthKm / totalLengthKm).clamp(0.0, 1.0);

  bool get isFullyExcavated => excavatedLengthKm >= totalLengthKm;

  String get routeLabel => '$originSectorName ➔ $destinationSectorName';

  String get statusBadgeText {
    if (isOperational) return 'V PROVOZU (450 km/h)';
    final pct = (excavationProgressRatio * 100).toInt();
    return 'RAŽBA TUNELU ($pct%)';
  }

  String get statusColorHex => isOperational ? '#10B981' : '#06B6D4';

  ConquestHyperloopLine copyWith({
    String? name,
    String? originSectorId,
    String? originSectorName,
    String? destinationSectorId,
    String? destinationSectorName,
    double? totalLengthKm,
    double? excavatedLengthKm,
    double? transitSpeedKmh,
    double? requiredPaceMinKm,
    int? dailyFreightCrystals,
    bool? isOperational,
    int? totalFreightRunsDispatched,
    DateTime? lastDispatchedAt,
  }) {
    return ConquestHyperloopLine(
      id: id,
      name: name ?? this.name,
      originSectorId: originSectorId ?? this.originSectorId,
      originSectorName: originSectorName ?? this.originSectorName,
      destinationSectorId: destinationSectorId ?? this.destinationSectorId,
      destinationSectorName:
          destinationSectorName ?? this.destinationSectorName,
      totalLengthKm: totalLengthKm ?? this.totalLengthKm,
      excavatedLengthKm: excavatedLengthKm ?? this.excavatedLengthKm,
      transitSpeedKmh: transitSpeedKmh ?? this.transitSpeedKmh,
      requiredPaceMinKm: requiredPaceMinKm ?? this.requiredPaceMinKm,
      dailyFreightCrystals: dailyFreightCrystals ?? this.dailyFreightCrystals,
      isOperational: isOperational ?? this.isOperational,
      totalFreightRunsDispatched:
          totalFreightRunsDispatched ?? this.totalFreightRunsDispatched,
      lastDispatchedAt: lastDispatchedAt ?? this.lastDispatchedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'originSectorId': originSectorId,
    'originSectorName': originSectorName,
    'destinationSectorId': destinationSectorId,
    'destinationSectorName': destinationSectorName,
    'totalLengthKm': totalLengthKm,
    'excavatedLengthKm': excavatedLengthKm,
    'transitSpeedKmh': transitSpeedKmh,
    'requiredPaceMinKm': requiredPaceMinKm,
    'dailyFreightCrystals': dailyFreightCrystals,
    'isOperational': isOperational,
    'totalFreightRunsDispatched': totalFreightRunsDispatched,
    'lastDispatchedAt': lastDispatchedAt?.toIso8601String(),
  };

  factory ConquestHyperloopLine.fromJson(
    Map<String, dynamic> json,
  ) => ConquestHyperloopLine(
    id: json['id'] as String,
    name: json['name'] as String,
    originSectorId: json['originSectorId'] as String? ?? 'alfa',
    originSectorName: json['originSectorName'] as String? ?? 'Sektor Alfa',
    destinationSectorId: json['destinationSectorId'] as String? ?? 'beta',
    destinationSectorName:
        json['destinationSectorName'] as String? ?? 'Sektor Beta',
    totalLengthKm: (json['totalLengthKm'] as num?)?.toDouble() ?? 8.0,
    excavatedLengthKm: (json['excavatedLengthKm'] as num?)?.toDouble() ?? 0.0,
    transitSpeedKmh: (json['transitSpeedKmh'] as num?)?.toDouble() ?? 450.0,
    requiredPaceMinKm: (json['requiredPaceMinKm'] as num?)?.toDouble() ?? 5.30,
    dailyFreightCrystals:
        (json['dailyFreightCrystals'] as num?)?.toInt() ?? 180,
    isOperational: json['isOperational'] as bool? ?? false,
    totalFreightRunsDispatched:
        (json['totalFreightRunsDispatched'] as num?)?.toInt() ?? 0,
    lastDispatchedAt: json['lastDispatchedAt'] != null
        ? DateTime.tryParse(json['lastDispatchedAt'] as String)
        : null,
  );
}

class ConquestFusionReactor {
  final String id;
  final String name;
  final String sectorId;
  final String sectorName;
  final double outputMegawatts; // e.g. 0 to 1000 MW
  final double targetMegawatts; // 1000 MW needed for Overdrive Surge
  final double magneticContainment; // 0.0 to 100.0% containment field
  final int plasmaCoresLoaded; // Number of precursor plasma cores inserted
  final bool isOverdriveActive; // Reached critical 1000 MW threshold
  final int totalOverdriveSurges; // Times triggered
  final DateTime? lastSurgeAt;

  const ConquestFusionReactor({
    required this.id,
    required this.name,
    required this.sectorId,
    required this.sectorName,
    this.outputMegawatts = 0.0,
    this.targetMegawatts = 1000.0,
    this.magneticContainment = 40.0,
    this.plasmaCoresLoaded = 0,
    this.isOverdriveActive = false,
    this.totalOverdriveSurges = 0,
    this.lastSurgeAt,
  });

  double get outputProgressRatio => targetMegawatts <= 0
      ? 1.0
      : (outputMegawatts / targetMegawatts).clamp(0.0, 1.0);

  bool get isReadyForSurge => outputMegawatts >= targetMegawatts;

  double get containmentRatio => (magneticContainment / 100.0).clamp(0.0, 1.0);

  String get statusBadgeText {
    if (isOverdriveActive) return 'OVERDRIVE (1000 MW)';
    if (isReadyForSurge) return 'PŘEPĚTÍ PŘIPRAVENO';
    final pct = (outputProgressRatio * 100).toInt();
    return 'ZÁŽEH FÚZE ($pct%)';
  }

  String get statusColorHex {
    if (isOverdriveActive) return '#EC4899'; // Hot plasma pink
    if (isReadyForSurge) return '#8B5CF6'; // Violet pulse
    return '#A855F7'; // Tokamak purple
  }

  ConquestFusionReactor copyWith({
    String? name,
    String? sectorId,
    String? sectorName,
    double? outputMegawatts,
    double? targetMegawatts,
    double? magneticContainment,
    int? plasmaCoresLoaded,
    bool? isOverdriveActive,
    int? totalOverdriveSurges,
    DateTime? lastSurgeAt,
  }) {
    return ConquestFusionReactor(
      id: id,
      name: name ?? this.name,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      outputMegawatts: outputMegawatts ?? this.outputMegawatts,
      targetMegawatts: targetMegawatts ?? this.targetMegawatts,
      magneticContainment: magneticContainment ?? this.magneticContainment,
      plasmaCoresLoaded: plasmaCoresLoaded ?? this.plasmaCoresLoaded,
      isOverdriveActive: isOverdriveActive ?? this.isOverdriveActive,
      totalOverdriveSurges: totalOverdriveSurges ?? this.totalOverdriveSurges,
      lastSurgeAt: lastSurgeAt ?? this.lastSurgeAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'outputMegawatts': outputMegawatts,
    'targetMegawatts': targetMegawatts,
    'magneticContainment': magneticContainment,
    'plasmaCoresLoaded': plasmaCoresLoaded,
    'isOverdriveActive': isOverdriveActive,
    'totalOverdriveSurges': totalOverdriveSurges,
    'lastSurgeAt': lastSurgeAt?.toIso8601String(),
  };

  factory ConquestFusionReactor.fromJson(
    Map<String, dynamic> json,
  ) => ConquestFusionReactor(
    id: json['id'] as String,
    name: json['name'] as String,
    sectorId: json['sectorId'] as String? ?? 'alfa',
    sectorName: json['sectorName'] as String? ?? 'Sektor Alfa',
    outputMegawatts: (json['outputMegawatts'] as num?)?.toDouble() ?? 0.0,
    targetMegawatts: (json['targetMegawatts'] as num?)?.toDouble() ?? 1000.0,
    magneticContainment:
        (json['magneticContainment'] as num?)?.toDouble() ?? 40.0,
    plasmaCoresLoaded: (json['plasmaCoresLoaded'] as num?)?.toInt() ?? 0,
    isOverdriveActive: json['isOverdriveActive'] as bool? ?? false,
    totalOverdriveSurges: (json['totalOverdriveSurges'] as num?)?.toInt() ?? 0,
    lastSurgeAt: json['lastSurgeAt'] != null
        ? DateTime.tryParse(json['lastSurgeAt'] as String)
        : null,
  );
}

/// Forward Operating Base (FOB) established in a sector to anchor player sovereignty,
/// defend against sieges, and harvest regional dividends.
class ConquestForwardBase {
  final String id;
  final String name;
  final String sectorId;
  final String sectorName;
  final int
  tier; // 1: Předsunutá hlídka, 2: Taktické velitelství, 3: Opevněná bašta, 4: Apex Pevnost
  final double constructionPoints;
  final double targetConstructionPoints;
  final int garrisonStrength; // number of automaton defenders
  final int dailyYieldNanoCrystals;
  final bool isShieldPowered;
  final DateTime? lastYieldClaimedAt;
  final String activeModule; // 'radar_beacon', 'nanite_silo', 'defense_turret'
  final String iconEmoji;

  const ConquestForwardBase({
    required this.id,
    required this.name,
    required this.sectorId,
    required this.sectorName,
    this.tier = 1,
    this.constructionPoints = 0.0,
    this.targetConstructionPoints = 300.0,
    this.garrisonStrength = 2,
    this.dailyYieldNanoCrystals = 120,
    this.isShieldPowered = false,
    this.lastYieldClaimedAt,
    this.activeModule = 'radar_beacon',
    this.iconEmoji = '🏰',
  });

  double get constructionProgressRatio => targetConstructionPoints <= 0
      ? 1.0
      : (constructionPoints / targetConstructionPoints).clamp(0.0, 1.0);

  bool get isReadyToUpgrade =>
      constructionPoints >= targetConstructionPoints && tier < 4;

  bool get isMaxTier => tier >= 4;

  String get tierTitle {
    switch (tier) {
      case 1:
        return 'Předsunutá hlídka';
      case 2:
        return 'Taktické velitelství';
      case 3:
        return 'Opevněná bašta';
      case 4:
      default:
        return 'Apex Pevnost';
    }
  }

  String get statusBadgeText {
    if (isMaxTier) return 'APEX PEVNOST (Tier 4)';
    if (isReadyToUpgrade) return 'PŘIPRAVENO K POVÝŠENÍ';
    final pct = (constructionProgressRatio * 100).toInt();
    return '$tierTitle (Tier $tier • $pct%)';
  }

  String get statusColorHex {
    if (isMaxTier) return '#F59E0B'; // Gold
    if (isReadyToUpgrade) return '#10B981'; // Emerald
    switch (tier) {
      case 3:
        return '#6366F1'; // Indigo
      case 2:
        return '#06B6D4'; // Cyan
      case 1:
      default:
        return '#38BDF8'; // Sky
    }
  }

  String get activeModuleDescription {
    switch (activeModule) {
      case 'radar_beacon':
        return '+${tier * 15}% šířka koridoru a detekce dropů';
      case 'nanite_silo':
        return '+${tier * 50} 💎 denní krystalová produkce';
      case 'defense_turret':
        return '+${tier * 25}% obranná podpora proti obléhání';
      default:
        return '+${tier * 15}% teritoriální bonus';
    }
  }

  int get garrisonDefenders => garrisonStrength;

  bool get canClaimDividends =>
      lastYieldClaimedAt == null ||
      DateTime.now().difference(lastYieldClaimedAt!).inHours >= 18;

  int get totalDividendsClaimed =>
      (tier * 2) + (lastYieldClaimedAt != null ? 1 : 0);

  ConquestForwardBase copyWith({
    String? name,
    String? sectorId,
    String? sectorName,
    int? tier,
    double? constructionPoints,
    double? targetConstructionPoints,
    int? garrisonStrength,
    int? dailyYieldNanoCrystals,
    bool? isShieldPowered,
    DateTime? lastYieldClaimedAt,
    String? activeModule,
    String? iconEmoji,
  }) {
    return ConquestForwardBase(
      id: id,
      name: name ?? this.name,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      tier: tier ?? this.tier,
      constructionPoints: constructionPoints ?? this.constructionPoints,
      targetConstructionPoints:
          targetConstructionPoints ?? this.targetConstructionPoints,
      garrisonStrength: garrisonStrength ?? this.garrisonStrength,
      dailyYieldNanoCrystals:
          dailyYieldNanoCrystals ?? this.dailyYieldNanoCrystals,
      isShieldPowered: isShieldPowered ?? this.isShieldPowered,
      lastYieldClaimedAt: lastYieldClaimedAt ?? this.lastYieldClaimedAt,
      activeModule: activeModule ?? this.activeModule,
      iconEmoji: iconEmoji ?? this.iconEmoji,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'tier': tier,
    'constructionPoints': constructionPoints,
    'targetConstructionPoints': targetConstructionPoints,
    'garrisonStrength': garrisonStrength,
    'dailyYieldNanoCrystals': dailyYieldNanoCrystals,
    'isShieldPowered': isShieldPowered,
    'lastYieldClaimedAt': lastYieldClaimedAt?.toIso8601String(),
    'activeModule': activeModule,
    'iconEmoji': iconEmoji,
  };

  factory ConquestForwardBase.fromJson(Map<String, dynamic> json) =>
      ConquestForwardBase(
        id: json['id'] as String,
        name: json['name'] as String,
        sectorId: json['sectorId'] as String? ?? 'alfa',
        sectorName: json['sectorName'] as String? ?? 'Sektor Alfa',
        tier: (json['tier'] as num?)?.toInt() ?? 1,
        constructionPoints:
            (json['constructionPoints'] as num?)?.toDouble() ?? 0.0,
        targetConstructionPoints:
            (json['targetConstructionPoints'] as num?)?.toDouble() ?? 300.0,
        garrisonStrength: (json['garrisonStrength'] as num?)?.toInt() ?? 2,
        dailyYieldNanoCrystals:
            (json['dailyYieldNanoCrystals'] as num?)?.toInt() ?? 120,
        isShieldPowered: json['isShieldPowered'] as bool? ?? false,
        lastYieldClaimedAt: json['lastYieldClaimedAt'] != null
            ? DateTime.tryParse(json['lastYieldClaimedAt'] as String)
            : null,
        activeModule: json['activeModule'] as String? ?? 'radar_beacon',
        iconEmoji: json['iconEmoji'] as String? ?? '🏰',
      );
}

/// Monumental Regional Wonders (Megaprojects) constructed across the district
/// through long-term cumulative athletic milestones.
class ConquestRegionalWonder {
  final String id;
  final String title;
  final String sectorId;
  final String sectorName;
  final String description;
  final String passiveBonusDescription;
  final String iconEmoji;
  final double targetDistanceKm;
  final double currentDistanceKm;
  final double targetElevationM;
  final double currentElevationM;
  final int targetFastWorkouts;
  final int currentFastWorkouts;
  final bool isCompleted;
  final DateTime? completedAt;
  final int crystalsInvested;

  const ConquestRegionalWonder({
    required this.id,
    required this.title,
    String? sectorId,
    String? sectorName,
    String? districtId,
    String? districtName,
    this.description = '',
    String? passiveBonusDescription,
    String? passivePerkDescription,
    this.iconEmoji = '🏛️',
    this.targetDistanceKm = 100.0,
    this.currentDistanceKm = 0.0,
    this.targetElevationM = 0.0,
    this.currentElevationM = 0.0,
    this.targetFastWorkouts = 0,
    this.currentFastWorkouts = 0,
    this.isCompleted = false,
    this.completedAt,
    this.crystalsInvested = 0,
  }) : sectorId = sectorId ?? districtId ?? 'alfa',
       sectorName = sectorName ?? districtName ?? 'Sektor Alfa',
       passiveBonusDescription =
           passiveBonusDescription ?? passivePerkDescription ?? '';

  String get districtId => sectorId;
  String get districtName => sectorName;
  String get passivePerkDescription => passiveBonusDescription;

  double get distanceProgressRatio => targetDistanceKm <= 0
      ? 1.0
      : (currentDistanceKm / targetDistanceKm).clamp(0.0, 1.0);

  double get elevationProgressRatio => targetElevationM <= 0
      ? 1.0
      : (currentElevationM / targetElevationM).clamp(0.0, 1.0);

  double get fastWorkoutsProgressRatio => targetFastWorkouts <= 0
      ? 1.0
      : (currentFastWorkouts / targetFastWorkouts).clamp(0.0, 1.0);

  double get constructionProgressRatio {
    if (isCompleted) return 1.0;
    int criteriaCount = 0;
    double sum = 0.0;
    if (targetDistanceKm > 0) {
      criteriaCount++;
      sum += distanceProgressRatio;
    }
    if (targetElevationM > 0) {
      criteriaCount++;
      sum += elevationProgressRatio;
    }
    if (targetFastWorkouts > 0) {
      criteriaCount++;
      sum += fastWorkoutsProgressRatio;
    }
    return criteriaCount == 0 ? 1.0 : (sum / criteriaCount).clamp(0.0, 1.0);
  }

  bool get isReadyToComplete =>
      !isCompleted &&
      (targetDistanceKm <= 0 || currentDistanceKm >= targetDistanceKm) &&
      (targetElevationM <= 0 || currentElevationM >= targetElevationM) &&
      (targetFastWorkouts <= 0 || currentFastWorkouts >= targetFastWorkouts);

  String get statusBadgeText {
    if (isCompleted) return 'DOKONČENÝ DIV REGIONU';
    if (isReadyToComplete) return 'PŘIPRAVENO K DOKONČENÍ';
    final pct = (constructionProgressRatio * 100).toInt();
    return 'VÝSTAVBA ($pct%)';
  }

  String get statusColorHex {
    if (isCompleted) return '#F59E0B'; // Amber / Gold
    if (isReadyToComplete) return '#10B981'; // Emerald
    return '#8B5CF6'; // Purple
  }

  String get progressSummary {
    final parts = <String>[];
    if (targetDistanceKm > 0) {
      parts.add(
        '${currentDistanceKm.toStringAsFixed(1)} / ${targetDistanceKm.toStringAsFixed(0)} km',
      );
    }
    if (targetElevationM > 0) {
      parts.add(
        '${currentElevationM.toInt()} / ${targetElevationM.toInt()} m převýšení',
      );
    }
    if (targetFastWorkouts > 0) {
      parts.add('$currentFastWorkouts / $targetFastWorkouts rychlých běhů');
    }
    return parts.join(' • ');
  }

  ConquestRegionalWonder copyWith({
    String? title,
    String? sectorId,
    String? sectorName,
    String? districtId,
    String? districtName,
    String? description,
    String? passiveBonusDescription,
    String? passivePerkDescription,
    String? iconEmoji,
    double? targetDistanceKm,
    double? currentDistanceKm,
    double? targetElevationM,
    double? currentElevationM,
    int? targetFastWorkouts,
    int? currentFastWorkouts,
    bool? isCompleted,
    DateTime? completedAt,
    int? crystalsInvested,
  }) {
    return ConquestRegionalWonder(
      id: id,
      title: title ?? this.title,
      sectorId: sectorId ?? districtId ?? this.sectorId,
      sectorName: sectorName ?? districtName ?? this.sectorName,
      description: description ?? this.description,
      passiveBonusDescription:
          passiveBonusDescription ??
          passivePerkDescription ??
          this.passiveBonusDescription,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      targetDistanceKm: targetDistanceKm ?? this.targetDistanceKm,
      currentDistanceKm: currentDistanceKm ?? this.currentDistanceKm,
      targetElevationM: targetElevationM ?? this.targetElevationM,
      currentElevationM: currentElevationM ?? this.currentElevationM,
      targetFastWorkouts: targetFastWorkouts ?? this.targetFastWorkouts,
      currentFastWorkouts: currentFastWorkouts ?? this.currentFastWorkouts,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      crystalsInvested: crystalsInvested ?? this.crystalsInvested,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'description': description,
    'passiveBonusDescription': passiveBonusDescription,
    'iconEmoji': iconEmoji,
    'targetDistanceKm': targetDistanceKm,
    'currentDistanceKm': currentDistanceKm,
    'targetElevationM': targetElevationM,
    'currentElevationM': currentElevationM,
    'targetFastWorkouts': targetFastWorkouts,
    'currentFastWorkouts': currentFastWorkouts,
    'isCompleted': isCompleted,
    'completedAt': completedAt?.toIso8601String(),
    'crystalsInvested': crystalsInvested,
  };

  factory ConquestRegionalWonder.fromJson(
    Map<String, dynamic> json,
  ) => ConquestRegionalWonder(
    id: json['id'] as String,
    title: json['title'] as String,
    sectorId: (json['sectorId'] ?? json['districtId']) as String? ?? 'alfa',
    sectorName:
        (json['sectorName'] ?? json['districtName']) as String? ??
        'Sektor Alfa',
    description: json['description'] as String? ?? '',
    passiveBonusDescription:
        (json['passiveBonusDescription'] ?? json['passivePerkDescription'])
            as String? ??
        '',
    iconEmoji: json['iconEmoji'] as String? ?? '🏛️',
    targetDistanceKm: (json['targetDistanceKm'] as num?)?.toDouble() ?? 100.0,
    currentDistanceKm: (json['currentDistanceKm'] as num?)?.toDouble() ?? 0.0,
    targetElevationM: (json['targetElevationM'] as num?)?.toDouble() ?? 0.0,
    currentElevationM: (json['currentElevationM'] as num?)?.toDouble() ?? 0.0,
    targetFastWorkouts: (json['targetFastWorkouts'] as num?)?.toInt() ?? 0,
    currentFastWorkouts: (json['currentFastWorkouts'] as num?)?.toInt() ?? 0,
    isCompleted: json['isCompleted'] as bool? ?? false,
    completedAt: json['completedAt'] != null
        ? DateTime.tryParse(json['completedAt'] as String)
        : null,
    crystalsInvested: (json['crystalsInvested'] as num?)?.toInt() ?? 0,
  );
}

/// Athletic requirement categories for stabilizing Precursor Chrono-Rifts.
enum ChronoRiftRequirementType {
  paceUnderThreshold,
  elevationClimb,
  longDistance,
  earlyMorningOrNight;

  String get title {
    switch (this) {
      case ChronoRiftRequirementType.paceUnderThreshold:
        return 'Tachyonové Tempo';
      case ChronoRiftRequirementType.elevationClimb:
        return 'Gravitační Výstup';
      case ChronoRiftRequirementType.longDistance:
        return 'Kvantový Ultramaraton';
      case ChronoRiftRequirementType.earlyMorningOrNight:
        return 'Chrono-Synchronizace';
    }
  }

  String get iconEmoji {
    switch (this) {
      case ChronoRiftRequirementType.paceUnderThreshold:
        return '⚡';
      case ChronoRiftRequirementType.elevationClimb:
        return '⛰️';
      case ChronoRiftRequirementType.longDistance:
        return '🌀';
      case ChronoRiftRequirementType.earlyMorningOrNight:
        return '🌌';
    }
  }
}

/// Precursor Chrono-Rifts & Temporal Portals scattered across the regional sectors.
/// Stabilized through focused physical athletic feats before the temporal window closes.
class ConquestChronoRift {
  final String id;
  final String title;
  final String sectorId;
  final String sectorName;
  final String iconEmoji;
  final String description;
  final String? temporalDistortionLore;
  final String? themeColorHex;
  final String temporalPerkDescription;
  final ChronoRiftRequirementType requirementType;
  final double requirementValue;
  final String requirementDescription;
  final int crystalReward;
  final int warChestChargeReward;
  final bool isStabilized;
  final DateTime? stabilizedAt;
  final DateTime expiresAt;
  final int totalStabilizationsCount;

  const ConquestChronoRift({
    required this.id,
    required this.title,
    required this.sectorId,
    required this.sectorName,
    required this.iconEmoji,
    required this.description,
    this.temporalDistortionLore,
    this.themeColorHex,
    required this.temporalPerkDescription,
    required this.requirementType,
    required this.requirementValue,
    required this.requirementDescription,
    this.crystalReward = 350,
    this.warChestChargeReward = 25,
    this.isStabilized = false,
    this.stabilizedAt,
    required this.expiresAt,
    this.totalStabilizationsCount = 0,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt) && !isStabilized;
  bool get isActive => !isStabilized && !isExpired;

  double get requirementThreshold => requirementValue;
  int get bonusRewardCrystals => crystalReward;
  String get bonusDescription => temporalPerkDescription;
  String get lore => temporalDistortionLore ?? description;

  double get hoursRemaining {
    final diff = expiresAt.difference(DateTime.now()).inMinutes;
    return math.max(0.0, diff / 60.0);
  }

  String get timeRemainingFormatted {
    if (isStabilized) return 'STABILNÍ';
    if (isExpired) return 'ZHROUCENO';
    final h = hoursRemaining.floor();
    final m = ((hoursRemaining - h) * 60).round();
    return '${h}h ${m}m';
  }

  String get statusBadgeText {
    if (isStabilized) return 'STABILIZOVÁNO';
    if (isExpired) return 'KOLAPS TRHLINY';
    return 'AKTIVNÍ ($timeRemainingFormatted)';
  }

  String get statusColorHex {
    if (isStabilized) return '#10B981'; // Emerald
    if (isExpired) return '#EF4444'; // Red
    return themeColorHex ?? '#8B5CF6'; // Theme or Purple
  }

  ConquestChronoRift copyWith({
    String? title,
    String? sectorId,
    String? sectorName,
    String? iconEmoji,
    String? description,
    String? temporalDistortionLore,
    String? themeColorHex,
    String? temporalPerkDescription,
    ChronoRiftRequirementType? requirementType,
    double? requirementValue,
    String? requirementDescription,
    int? crystalReward,
    int? warChestChargeReward,
    bool? isStabilized,
    DateTime? stabilizedAt,
    DateTime? expiresAt,
    int? totalStabilizationsCount,
  }) {
    return ConquestChronoRift(
      id: id,
      title: title ?? this.title,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      description: description ?? this.description,
      temporalDistortionLore:
          temporalDistortionLore ?? this.temporalDistortionLore,
      themeColorHex: themeColorHex ?? this.themeColorHex,
      temporalPerkDescription:
          temporalPerkDescription ?? this.temporalPerkDescription,
      requirementType: requirementType ?? this.requirementType,
      requirementValue: requirementValue ?? this.requirementValue,
      requirementDescription:
          requirementDescription ?? this.requirementDescription,
      crystalReward: crystalReward ?? this.crystalReward,
      warChestChargeReward: warChestChargeReward ?? this.warChestChargeReward,
      isStabilized: isStabilized ?? this.isStabilized,
      stabilizedAt: stabilizedAt ?? this.stabilizedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      totalStabilizationsCount:
          totalStabilizationsCount ?? this.totalStabilizationsCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'iconEmoji': iconEmoji,
    'description': description,
    'temporalDistortionLore': temporalDistortionLore,
    'themeColorHex': themeColorHex,
    'temporalPerkDescription': temporalPerkDescription,
    'requirementType': requirementType.name,
    'requirementValue': requirementValue,
    'requirementDescription': requirementDescription,
    'crystalReward': crystalReward,
    'warChestChargeReward': warChestChargeReward,
    'isStabilized': isStabilized,
    'stabilizedAt': stabilizedAt?.toIso8601String(),
    'expiresAt': expiresAt.toIso8601String(),
    'totalStabilizationsCount': totalStabilizationsCount,
  };

  factory ConquestChronoRift.fromJson(
    Map<String, dynamic> json,
  ) => ConquestChronoRift(
    id: json['id'] as String,
    title: json['title'] as String,
    sectorId: json['sectorId'] as String? ?? 'alfa',
    sectorName: json['sectorName'] as String? ?? 'Sektor Alfa',
    iconEmoji: json['iconEmoji'] as String? ?? '⏳',
    description: json['description'] as String? ?? '',
    temporalDistortionLore: json['temporalDistortionLore'] as String?,
    themeColorHex: json['themeColorHex'] as String?,
    temporalPerkDescription: json['temporalPerkDescription'] as String? ?? '',
    requirementType: ChronoRiftRequirementType.values.firstWhere(
      (e) => e.name == json['requirementType'],
      orElse: () => ChronoRiftRequirementType.paceUnderThreshold,
    ),
    requirementValue: (json['requirementValue'] as num?)?.toDouble() ?? 5.0,
    requirementDescription: json['requirementDescription'] as String? ?? '',
    crystalReward: (json['crystalReward'] as num?)?.toInt() ?? 350,
    warChestChargeReward: (json['warChestChargeReward'] as num?)?.toInt() ?? 25,
    isStabilized: json['isStabilized'] as bool? ?? false,
    stabilizedAt: json['stabilizedAt'] != null
        ? DateTime.tryParse(json['stabilizedAt'] as String)
        : null,
    expiresAt: json['expiresAt'] != null
        ? DateTime.parse(json['expiresAt'] as String)
        : DateTime.now().add(const Duration(hours: 24)),
    totalStabilizationsCount:
        (json['totalStabilizationsCount'] as num?)?.toInt() ?? 0,
  );
}

/// Modular Bio-Mechanical Exo-Suit upgrade component.
class ConquestExoModule {
  final String id;
  final String name;
  final String iconEmoji;
  final String description;
  final int level;
  final int calibrationXp;
  final int calibrationTargetXp;
  final String bonusPerkDescription;
  final String colorHex;

  const ConquestExoModule({
    required this.id,
    required this.name,
    required this.iconEmoji,
    required this.description,
    this.level = 1,
    this.calibrationXp = 0,
    this.calibrationTargetXp = 200,
    required this.bonusPerkDescription,
    this.colorHex = '#38BDF8',
  });

  bool get isMaxLevel => level >= 5;
  double get calibrationProgress =>
      (calibrationXp / math.max(1, calibrationTargetXp)).clamp(0.0, 1.0);
  int get upgradeCostCrystals => level * 180;
  String get levelBadgeText => 'ÚROVEŇ $level / 5';

  ConquestExoModule copyWith({
    String? name,
    String? iconEmoji,
    String? description,
    int? level,
    int? calibrationXp,
    int? calibrationTargetXp,
    String? bonusPerkDescription,
    String? colorHex,
  }) {
    return ConquestExoModule(
      id: id,
      name: name ?? this.name,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      description: description ?? this.description,
      level: level ?? this.level,
      calibrationXp: calibrationXp ?? this.calibrationXp,
      calibrationTargetXp: calibrationTargetXp ?? this.calibrationTargetXp,
      bonusPerkDescription: bonusPerkDescription ?? this.bonusPerkDescription,
      colorHex: colorHex ?? this.colorHex,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'iconEmoji': iconEmoji,
    'description': description,
    'level': level,
    'calibrationXp': calibrationXp,
    'calibrationTargetXp': calibrationTargetXp,
    'bonusPerkDescription': bonusPerkDescription,
    'colorHex': colorHex,
  };

  factory ConquestExoModule.fromJson(Map<String, dynamic> json) =>
      ConquestExoModule(
        id: json['id'] as String,
        name: json['name'] as String,
        iconEmoji: json['iconEmoji'] as String? ?? '⚙️',
        description: json['description'] as String? ?? '',
        level: (json['level'] as num?)?.toInt() ?? 1,
        calibrationXp: (json['calibrationXp'] as num?)?.toInt() ?? 0,
        calibrationTargetXp:
            (json['calibrationTargetXp'] as num?)?.toInt() ?? 200,
        bonusPerkDescription: json['bonusPerkDescription'] as String? ?? '',
        colorHex: json['colorHex'] as String? ?? '#38BDF8',
      );
}

/// The athlete's bio-mechanical kinetic exoskeleton suit with modular upgrades and overdrive states.
class ConquestExoChassis {
  final String id;
  final String name;
  final int tier;
  final List<ConquestExoModule> modules;
  final int plasmaCoresInstalled;
  final int overdriveActivationsCount;
  final bool isOverdriveActive;
  final DateTime? overdriveExpiresAt;

  const ConquestExoChassis({
    this.id = 'chassis_prime',
    this.name = 'Kinetický Bio-Mech Exoskeleton',
    this.tier = 1,
    this.modules = const [],
    this.plasmaCoresInstalled = 0,
    this.overdriveActivationsCount = 0,
    this.isOverdriveActive = false,
    this.overdriveExpiresAt,
  });

  String get tierTitle {
    switch (tier) {
      case 1:
        return 'Apex-Scout Mk.I';
      case 2:
        return 'Titan-Stryder Mk.II';
      case 3:
        return 'Chronos-Vanguard Mk.III';
      case 4:
        return 'Archon-Overlord Mk.IV';
      default:
        return 'Apex-Scout Mk.I';
    }
  }

  int get totalModuleLevels => modules.fold<int>(0, (sum, m) => sum + m.level);

  double get averageModuleLevel =>
      modules.isEmpty ? 1.0 : totalModuleLevels / modules.length;

  bool get canAscendTier => tier < 4 && totalModuleLevels >= (tier * 5);

  bool get isOverdriveCurrentlyActive {
    if (!isOverdriveActive) return false;
    if (overdriveExpiresAt == null) return false;
    return DateTime.now().isBefore(overdriveExpiresAt!);
  }

  String get tierColorHex {
    switch (tier) {
      case 1:
        return '#38BDF8'; // Sky blue
      case 2:
        return '#10B981'; // Emerald
      case 3:
        return '#A855F7'; // Purple
      case 4:
        return '#F59E0B'; // Amber
      default:
        return '#38BDF8';
    }
  }

  String get statusBadgeText {
    if (isOverdriveCurrentlyActive) return '⚡ OVERDRIVE AKTIVNÍ';
    return tierTitle;
  }

  ConquestExoChassis copyWith({
    String? name,
    int? tier,
    List<ConquestExoModule>? modules,
    int? plasmaCoresInstalled,
    int? overdriveActivationsCount,
    bool? isOverdriveActive,
    DateTime? overdriveExpiresAt,
  }) {
    return ConquestExoChassis(
      id: id,
      name: name ?? this.name,
      tier: tier ?? this.tier,
      modules: modules ?? this.modules,
      plasmaCoresInstalled: plasmaCoresInstalled ?? this.plasmaCoresInstalled,
      overdriveActivationsCount:
          overdriveActivationsCount ?? this.overdriveActivationsCount,
      isOverdriveActive: isOverdriveActive ?? this.isOverdriveActive,
      overdriveExpiresAt: overdriveExpiresAt ?? this.overdriveExpiresAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tier': tier,
    'modules': modules.map((m) => m.toJson()).toList(),
    'plasmaCoresInstalled': plasmaCoresInstalled,
    'overdriveActivationsCount': overdriveActivationsCount,
    'isOverdriveActive': isOverdriveActive,
    'overdriveExpiresAt': overdriveExpiresAt?.toIso8601String(),
  };

  factory ConquestExoChassis.fromJson(Map<String, dynamic> json) =>
      ConquestExoChassis(
        id: json['id'] as String? ?? 'chassis_prime',
        name: json['name'] as String? ?? 'Kinetický Bio-Mech Exoskeleton',
        tier: (json['tier'] as num?)?.toInt() ?? 1,
        modules:
            (json['modules'] as List<dynamic>?)
                ?.map(
                  (item) =>
                      ConquestExoModule.fromJson(item as Map<String, dynamic>),
                )
                .toList() ??
            const [],
        plasmaCoresInstalled:
            (json['plasmaCoresInstalled'] as num?)?.toInt() ?? 0,
        overdriveActivationsCount:
            (json['overdriveActivationsCount'] as num?)?.toInt() ?? 0,
        isOverdriveActive: json['isOverdriveActive'] as bool? ?? false,
        overdriveExpiresAt: json['overdriveExpiresAt'] != null
            ? DateTime.tryParse(json['overdriveExpiresAt'] as String)
            : null,
      );
}

/// Offline tactical gadget for sabotage and boosting against local AI rivals ("Mario Kart mechanics").
class ConquestTacticalGadget {
  final String id;
  final String
  type; // 'emp_jammer', 'tachyon_nitro', 'kinetic_siphon', 'decoy_flare'
  final String name;
  final String description;
  final String iconEmoji;
  final int crystalCost;
  final int durationHours;
  final bool isActive;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final String? targetRivalId;
  final String? targetRivalName;

  const ConquestTacticalGadget({
    required this.id,
    required this.type,
    required this.name,
    required this.description,
    required this.iconEmoji,
    required this.crystalCost,
    this.durationHours = 48,
    this.isActive = false,
    this.activatedAt,
    this.expiresAt,
    this.targetRivalId,
    this.targetRivalName,
  });

  bool get isExpired {
    if (!isActive) return false;
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  bool get isCurrentlyActive => isActive && !isExpired;

  String get timeRemainingFormatted {
    if (!isCurrentlyActive || expiresAt == null) return 'Neaktivní';
    final diff = expiresAt!.difference(DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '${h}h ${m}m';
  }

  ConquestTacticalGadget copyWith({
    String? id,
    String? type,
    String? name,
    String? description,
    String? iconEmoji,
    int? crystalCost,
    int? durationHours,
    bool? isActive,
    DateTime? activatedAt,
    DateTime? expiresAt,
    String? targetRivalId,
    String? targetRivalName,
  }) {
    return ConquestTacticalGadget(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      crystalCost: crystalCost ?? this.crystalCost,
      durationHours: durationHours ?? this.durationHours,
      isActive: isActive ?? this.isActive,
      activatedAt: activatedAt ?? this.activatedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      targetRivalId: targetRivalId ?? this.targetRivalId,
      targetRivalName: targetRivalName ?? this.targetRivalName,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'name': name,
    'description': description,
    'iconEmoji': iconEmoji,
    'crystalCost': crystalCost,
    'durationHours': durationHours,
    'isActive': isActive,
    'activatedAt': activatedAt?.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'targetRivalId': targetRivalId,
    'targetRivalName': targetRivalName,
  };

  factory ConquestTacticalGadget.fromJson(Map<String, dynamic> json) =>
      ConquestTacticalGadget(
        id: json['id'] as String,
        type: json['type'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        iconEmoji: json['iconEmoji'] as String? ?? '⚡',
        crystalCost: (json['crystalCost'] as num?)?.toInt() ?? 150,
        durationHours: (json['durationHours'] as num?)?.toInt() ?? 48,
        isActive: json['isActive'] as bool? ?? false,
        activatedAt: json['activatedAt'] != null
            ? DateTime.tryParse(json['activatedAt'] as String)
            : null,
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'] as String)
            : null,
        targetRivalId: json['targetRivalId'] as String?,
        targetRivalName: json['targetRivalName'] as String?,
      );
}

/// Offline Roguelite Perk Card chosen in post-workout draft ("Hades / Slay the Spire mechanics").
class ConquestRoguelitePerkCard {
  final String id;
  final String title;
  final String description;
  final String
  category; // 'speed', 'elevation', 'endurance', 'economy', 'combat'
  final String rarity; // 'Běžná', 'Vzácná', 'Epická', 'Legendární'
  final String rarityColorHex;
  final String iconEmoji;
  final double bonusMultiplier;
  final String
  perkEffectType; // 'speed_bonus', 'elevation_shield', 'finisher_battery', 'night_crystals', 'magnet_radius', 'boss_slayer'
  final bool isDrafted;
  final DateTime? draftedAt;
  final DateTime? expiresAt;

  const ConquestRoguelitePerkCard({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.rarity = 'Vzácná',
    this.rarityColorHex = '#38BDF8',
    required this.iconEmoji,
    this.bonusMultiplier = 1.25,
    required this.perkEffectType,
    this.isDrafted = false,
    this.draftedAt,
    this.expiresAt,
  });

  bool get isExpired {
    if (!isDrafted) return false;
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  bool get isCurrentlyActive => isDrafted && !isExpired;

  String get timeRemainingFormatted {
    if (expiresAt == null) return 'Aktivní';
    final diff = expiresAt!.difference(DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final d = diff.inDays;
    final h = diff.inHours % 24;
    if (d > 0) return '${d}d ${h}h';
    return '${h}h';
  }

  ConquestRoguelitePerkCard copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    String? rarity,
    String? rarityColorHex,
    String? iconEmoji,
    double? bonusMultiplier,
    String? perkEffectType,
    bool? isDrafted,
    DateTime? draftedAt,
    DateTime? expiresAt,
  }) {
    return ConquestRoguelitePerkCard(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      rarity: rarity ?? this.rarity,
      rarityColorHex: rarityColorHex ?? this.rarityColorHex,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      bonusMultiplier: bonusMultiplier ?? this.bonusMultiplier,
      perkEffectType: perkEffectType ?? this.perkEffectType,
      isDrafted: isDrafted ?? this.isDrafted,
      draftedAt: draftedAt ?? this.draftedAt,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'rarity': rarity,
    'rarityColorHex': rarityColorHex,
    'iconEmoji': iconEmoji,
    'bonusMultiplier': bonusMultiplier,
    'perkEffectType': perkEffectType,
    'isDrafted': isDrafted,
    'draftedAt': draftedAt?.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
  };

  factory ConquestRoguelitePerkCard.fromJson(Map<String, dynamic> json) =>
      ConquestRoguelitePerkCard(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        category: json['category'] as String? ?? 'speed',
        rarity: json['rarity'] as String? ?? 'Vzácná',
        rarityColorHex: json['rarityColorHex'] as String? ?? '#38BDF8',
        iconEmoji: json['iconEmoji'] as String? ?? '🃏',
        bonusMultiplier: (json['bonusMultiplier'] as num?)?.toDouble() ?? 1.25,
        perkEffectType: json['perkEffectType'] as String? ?? 'speed_bonus',
        isDrafted: json['isDrafted'] as bool? ?? false,
        draftedAt: json['draftedAt'] != null
            ? DateTime.tryParse(json['draftedAt'] as String)
            : null,
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'] as String)
            : null,
      );
}

/// Offline dynamic world event (nanite meteor, smuggler cache, bounty target)
/// spawned on player's real GPS routes.
class ConquestWorldEvent {
  final String id;
  final String title;
  final String description;
  final String category; // 'meteor_shower', 'smuggler_cache', 'bounty_target'
  final String iconEmoji;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final int rewardCrystals;
  final int rewardKineticFuel;
  final String? rewardGadgetType;
  final bool isCollected;
  final DateTime? collectedAt;
  final DateTime expiresAt;

  const ConquestWorldEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.iconEmoji,
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 75.0,
    this.rewardCrystals = 250,
    this.rewardKineticFuel = 30,
    this.rewardGadgetType,
    this.isCollected = false,
    this.collectedAt,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isActive => !isCollected && !isExpired;

  String get timeRemainingFormatted {
    if (isCollected) return 'Sebráno';
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '${h}h ${m}m';
  }

  ConquestWorldEvent copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    String? iconEmoji,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    int? rewardCrystals,
    int? rewardKineticFuel,
    String? rewardGadgetType,
    bool? isCollected,
    DateTime? collectedAt,
    DateTime? expiresAt,
  }) {
    return ConquestWorldEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardKineticFuel: rewardKineticFuel ?? this.rewardKineticFuel,
      rewardGadgetType: rewardGadgetType ?? this.rewardGadgetType,
      isCollected: isCollected ?? this.isCollected,
      collectedAt: collectedAt ?? this.collectedAt,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'iconEmoji': iconEmoji,
    'latitude': latitude,
    'longitude': longitude,
    'radiusMeters': radiusMeters,
    'rewardCrystals': rewardCrystals,
    'rewardKineticFuel': rewardKineticFuel,
    'rewardGadgetType': rewardGadgetType,
    'isCollected': isCollected,
    'collectedAt': collectedAt?.toIso8601String(),
    'expiresAt': expiresAt.toIso8601String(),
  };

  factory ConquestWorldEvent.fromJson(Map<String, dynamic> json) =>
      ConquestWorldEvent(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        category: json['category'] as String? ?? 'meteor_shower',
        iconEmoji: json['iconEmoji'] as String? ?? '☄️',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 50.0755,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 14.4378,
        radiusMeters: (json['radiusMeters'] as num?)?.toDouble() ?? 75.0,
        rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 250,
        rewardKineticFuel: (json['rewardKineticFuel'] as num?)?.toInt() ?? 30,
        rewardGadgetType: json['rewardGadgetType'] as String?,
        isCollected: json['isCollected'] as bool? ?? false,
        collectedAt: json['collectedAt'] != null
            ? DateTime.tryParse(json['collectedAt'] as String)
            : null,
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'] as String) ??
                  DateTime.now().add(const Duration(hours: 24))
            : DateTime.now().add(const Duration(hours: 24)),
      );
}

/// Offline weekly Grand Prix finale state and countdown ("Sunday Derby mechanics").
class ConquestSundayGrandPrixState {
  final bool isActive;
  final DateTime? closesAt;
  final int currentRank;
  final double playerWeeklyKm;
  final double leadOrDeficitKm;
  final bool isChampionTitleAwarded;
  final bool hasClaimedCeremony;

  const ConquestSundayGrandPrixState({
    this.isActive = false,
    this.closesAt,
    this.currentRank = 1,
    this.playerWeeklyKm = 0.0,
    this.leadOrDeficitKm = 0.0,
    this.isChampionTitleAwarded = false,
    this.hasClaimedCeremony = false,
  });

  bool get isPromotionZone => currentRank <= 2;
  bool get isRelegationDanger => currentRank >= 4;

  int get hoursRemaining => getHoursRemaining();
  int get minutesRemaining => getMinutesRemaining();

  int getHoursRemaining([DateTime? referenceDate]) {
    if (!isActive || closesAt == null) return 0;
    final now = referenceDate ?? DateTime.now();
    final diff = closesAt!.difference(now);
    return diff.isNegative ? 0 : diff.inHours;
  }

  int getMinutesRemaining([DateTime? referenceDate]) {
    if (!isActive || closesAt == null) return 0;
    final now = referenceDate ?? DateTime.now();
    final diff = closesAt!.difference(now);
    return diff.isNegative ? 0 : diff.inMinutes % 60;
  }

  String get countdownFormatted => formatCountdown();
  String formatCountdown([DateTime? referenceDate]) =>
      '${getHoursRemaining(referenceDate)}h ${getMinutesRemaining(referenceDate)}m';

  ConquestSundayGrandPrixState copyWith({
    bool? isActive,
    DateTime? closesAt,
    int? currentRank,
    double? playerWeeklyKm,
    double? leadOrDeficitKm,
    bool? isChampionTitleAwarded,
    bool? hasClaimedCeremony,
  }) {
    return ConquestSundayGrandPrixState(
      isActive: isActive ?? this.isActive,
      closesAt: closesAt ?? this.closesAt,
      currentRank: currentRank ?? this.currentRank,
      playerWeeklyKm: playerWeeklyKm ?? this.playerWeeklyKm,
      leadOrDeficitKm: leadOrDeficitKm ?? this.leadOrDeficitKm,
      isChampionTitleAwarded:
          isChampionTitleAwarded ?? this.isChampionTitleAwarded,
      hasClaimedCeremony: hasClaimedCeremony ?? this.hasClaimedCeremony,
    );
  }

  Map<String, dynamic> toJson() => {
    'isActive': isActive,
    'closesAt': closesAt?.toIso8601String(),
    'currentRank': currentRank,
    'playerWeeklyKm': playerWeeklyKm,
    'leadOrDeficitKm': leadOrDeficitKm,
    'isChampionTitleAwarded': isChampionTitleAwarded,
    'hasClaimedCeremony': hasClaimedCeremony,
  };

  factory ConquestSundayGrandPrixState.fromJson(Map<String, dynamic> json) =>
      ConquestSundayGrandPrixState(
        isActive: json['isActive'] as bool? ?? false,
        closesAt: json['closesAt'] != null
            ? DateTime.tryParse(json['closesAt'] as String)
            : null,
        currentRank: (json['currentRank'] as num?)?.toInt() ?? 1,
        playerWeeklyKm: (json['playerWeeklyKm'] as num?)?.toDouble() ?? 0.0,
        leadOrDeficitKm: (json['leadOrDeficitKm'] as num?)?.toDouble() ?? 0.0,
        isChampionTitleAwarded:
            json['isChampionTitleAwarded'] as bool? ?? false,
        hasClaimedCeremony: json['hasClaimedCeremony'] as bool? ?? false,
      );
}

/// Offline kinetic workout streak combo multiplier state ("Kinetic Combo System").
class ConquestKineticComboState {
  final int currentStreakDays;
  final double multiplier;
  final DateTime? lastWorkoutDate;
  final DateTime? comboExpiresAt;
  final int freezeShieldsAvailable;
  final int totalCombosCompleted;

  const ConquestKineticComboState({
    this.currentStreakDays = 0,
    this.multiplier = 1.0,
    this.lastWorkoutDate,
    this.comboExpiresAt,
    this.freezeShieldsAvailable = 1,
    this.totalCombosCompleted = 0,
  });

  bool isComboActiveAt([DateTime? referenceDate]) {
    if (currentStreakDays <= 0) return false;
    if (comboExpiresAt == null) return false;
    return (referenceDate ?? DateTime.now()).isBefore(comboExpiresAt!);
  }

  bool get isComboActive => isComboActiveAt();

  int getHoursRemaining([DateTime? referenceDate]) {
    if (comboExpiresAt == null) return 0;
    final diff = comboExpiresAt!.difference(referenceDate ?? DateTime.now());
    return diff.isNegative ? 0 : diff.inHours;
  }

  int get hoursRemainingToKeepCombo => getHoursRemaining();

  String formatTimeRemaining([DateTime? referenceDate]) {
    if (comboExpiresAt == null) return '0h';
    final diff = comboExpiresAt!.difference(referenceDate ?? DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '${h}h ${m}m';
  }

  String get timeRemainingFormatted => formatTimeRemaining();

  String get comboLevelName {
    if (currentStreakDays >= 14) return 'Supernova';
    if (currentStreakDays >= 7) return 'Plazmové Peklo';
    if (currentStreakDays >= 5) return 'Vznětlivý Žár';
    if (currentStreakDays >= 3) return 'Plamen';
    if (currentStreakDays >= 2) return 'Jiskra';
    return 'Základní';
  }

  String get flameEmoji {
    if (currentStreakDays >= 7) return '⚡🔥';
    if (currentStreakDays >= 3) return '🔥';
    return '✨';
  }

  String get flameColorHex {
    if (currentStreakDays >= 7) return '#A855F7'; // Purple plasma
    if (currentStreakDays >= 5) return '#EF4444'; // Red fire
    if (currentStreakDays >= 3) return '#F97316'; // Orange fire
    if (currentStreakDays >= 2) return '#FBBF24'; // Yellow spark
    return '#38BDF8';
  }

  int get bonusPercentage => ((multiplier - 1.0) * 100).round();

  ConquestKineticComboState copyWith({
    int? currentStreakDays,
    double? multiplier,
    DateTime? lastWorkoutDate,
    DateTime? comboExpiresAt,
    int? freezeShieldsAvailable,
    int? totalCombosCompleted,
  }) {
    return ConquestKineticComboState(
      currentStreakDays: currentStreakDays ?? this.currentStreakDays,
      multiplier: multiplier ?? this.multiplier,
      lastWorkoutDate: lastWorkoutDate ?? this.lastWorkoutDate,
      comboExpiresAt: comboExpiresAt ?? this.comboExpiresAt,
      freezeShieldsAvailable:
          freezeShieldsAvailable ?? this.freezeShieldsAvailable,
      totalCombosCompleted: totalCombosCompleted ?? this.totalCombosCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'currentStreakDays': currentStreakDays,
    'multiplier': multiplier,
    'lastWorkoutDate': lastWorkoutDate?.toIso8601String(),
    'comboExpiresAt': comboExpiresAt?.toIso8601String(),
    'freezeShieldsAvailable': freezeShieldsAvailable,
    'totalCombosCompleted': totalCombosCompleted,
  };

  factory ConquestKineticComboState.fromJson(Map<String, dynamic> json) =>
      ConquestKineticComboState(
        currentStreakDays: (json['currentStreakDays'] as num?)?.toInt() ?? 0,
        multiplier: (json['multiplier'] as num?)?.toDouble() ?? 1.0,
        lastWorkoutDate: json['lastWorkoutDate'] != null
            ? DateTime.tryParse(json['lastWorkoutDate'] as String)
            : null,
        comboExpiresAt: json['comboExpiresAt'] != null
            ? DateTime.tryParse(json['comboExpiresAt'] as String)
            : null,
        freezeShieldsAvailable:
            (json['freezeShieldsAvailable'] as num?)?.toInt() ?? 1,
        totalCombosCompleted:
            (json['totalCombosCompleted'] as num?)?.toInt() ?? 0,
      );
}

/// Dynamic offline sector biome & atmospheric anomaly.
class ConquestSectorBiomeAnomaly {
  final String id;
  final String sectorId;
  final String sectorName;
  final String
  biomeType; // 'ion_storm', 'gravity_well', 'cryo_mist', 'solar_flare'
  final String title;
  final String description;
  final String bonusEffectDescription;
  final String iconEmoji;
  final String themeColorHex;
  final double modifierValue;
  final DateTime expiresAt;

  const ConquestSectorBiomeAnomaly({
    required this.id,
    required this.sectorId,
    required this.sectorName,
    required this.biomeType,
    required this.title,
    required this.description,
    required this.bonusEffectDescription,
    required this.iconEmoji,
    this.themeColorHex = '#38BDF8',
    this.modifierValue = 1.5,
    required this.expiresAt,
  });

  bool isExpiredAt([DateTime? referenceDate]) =>
      (referenceDate ?? DateTime.now()).isAfter(expiresAt);
  bool isActiveAt([DateTime? referenceDate]) => !isExpiredAt(referenceDate);

  bool get isExpired => isExpiredAt();
  bool get isActive => isActiveAt();

  String formatTimeRemaining([DateTime? referenceDate]) {
    final diff = expiresAt.difference(referenceDate ?? DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '${h}h ${m}m';
  }

  String get timeRemainingFormatted => formatTimeRemaining();

  ConquestSectorBiomeAnomaly copyWith({
    String? id,
    String? sectorId,
    String? sectorName,
    String? biomeType,
    String? title,
    String? description,
    String? bonusEffectDescription,
    String? iconEmoji,
    String? themeColorHex,
    double? modifierValue,
    DateTime? expiresAt,
  }) {
    return ConquestSectorBiomeAnomaly(
      id: id ?? this.id,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      biomeType: biomeType ?? this.biomeType,
      title: title ?? this.title,
      description: description ?? this.description,
      bonusEffectDescription:
          bonusEffectDescription ?? this.bonusEffectDescription,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      themeColorHex: themeColorHex ?? this.themeColorHex,
      modifierValue: modifierValue ?? this.modifierValue,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'biomeType': biomeType,
    'title': title,
    'description': description,
    'bonusEffectDescription': bonusEffectDescription,
    'iconEmoji': iconEmoji,
    'themeColorHex': themeColorHex,
    'modifierValue': modifierValue,
    'expiresAt': expiresAt.toIso8601String(),
  };

  factory ConquestSectorBiomeAnomaly.fromJson(Map<String, dynamic> json) =>
      ConquestSectorBiomeAnomaly(
        id: json['id'] as String,
        sectorId: json['sectorId'] as String,
        sectorName: json['sectorName'] as String,
        biomeType: json['biomeType'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        bonusEffectDescription: json['bonusEffectDescription'] as String,
        iconEmoji: json['iconEmoji'] as String? ?? '⚡',
        themeColorHex: json['themeColorHex'] as String? ?? '#38BDF8',
        modifierValue: (json['modifierValue'] as num?)?.toDouble() ?? 1.5,
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'] as String) ??
                  DateTime.now().add(const Duration(hours: 48))
            : DateTime.now().add(const Duration(hours: 48)),
      );
}

/// Offline Rogue Commander / Outlaw bounty contract ("Bounty Hunter System").
class ConquestBountyContract {
  final String id;
  final String targetName;
  final String targetAlias;
  final String factionName;
  final String targetSectorId;
  final String sectorName;
  final String description;
  final String requirementDescription;
  final String iconEmoji;
  final String
  bountyType; // 'distance_km', 'elevation_m', 'fast_pace', 'night_op'
  final double targetValue;
  final double currentValue;
  final bool isCompleted;
  final bool isClaimed;
  final int rewardCrystals;
  final int rewardWarChestCharge;
  final String difficulty; // 'Standard', 'Elitní', 'Legenda'
  final DateTime expiresAt;

  const ConquestBountyContract({
    required this.id,
    required this.targetName,
    required this.targetAlias,
    required this.factionName,
    required this.targetSectorId,
    required this.sectorName,
    required this.description,
    required this.requirementDescription,
    required this.iconEmoji,
    required this.bountyType,
    required this.targetValue,
    this.currentValue = 0.0,
    this.isCompleted = false,
    this.isClaimed = false,
    required this.rewardCrystals,
    this.rewardWarChestCharge = 20,
    this.difficulty = 'Standard',
    required this.expiresAt,
  });

  bool isExpiredAt([DateTime? referenceDate]) =>
      (referenceDate ?? DateTime.now()).isAfter(expiresAt);
  bool isActiveAt([DateTime? referenceDate]) =>
      !isExpiredAt(referenceDate) && !isClaimed;

  bool get isExpired => isExpiredAt();
  bool get isActive => isActiveAt();

  double get progressRatio =>
      targetValue <= 0 ? 1.0 : (currentValue / targetValue).clamp(0.0, 1.0);

  String formatTimeRemaining([DateTime? referenceDate]) {
    final diff = expiresAt.difference(referenceDate ?? DateTime.now());
    if (diff.isNegative) return 'Vypršelo';
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '${h}h ${m}m';
  }

  String get timeRemainingFormatted => formatTimeRemaining();

  String get difficultyColorHex {
    switch (difficulty) {
      case 'Legenda':
        return '#EF4444'; // Red
      case 'Elitní':
        return '#F59E0B'; // Amber
      default:
        return '#38BDF8'; // Sky blue
    }
  }

  ConquestBountyContract copyWith({
    String? id,
    String? targetName,
    String? targetAlias,
    String? factionName,
    String? targetSectorId,
    String? sectorName,
    String? description,
    String? requirementDescription,
    String? iconEmoji,
    String? bountyType,
    double? targetValue,
    double? currentValue,
    bool? isCompleted,
    bool? isClaimed,
    int? rewardCrystals,
    int? rewardWarChestCharge,
    String? difficulty,
    DateTime? expiresAt,
  }) {
    return ConquestBountyContract(
      id: id ?? this.id,
      targetName: targetName ?? this.targetName,
      targetAlias: targetAlias ?? this.targetAlias,
      factionName: factionName ?? this.factionName,
      targetSectorId: targetSectorId ?? this.targetSectorId,
      sectorName: sectorName ?? this.sectorName,
      description: description ?? this.description,
      requirementDescription:
          requirementDescription ?? this.requirementDescription,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      bountyType: bountyType ?? this.bountyType,
      targetValue: targetValue ?? this.targetValue,
      currentValue: currentValue ?? this.currentValue,
      isCompleted: isCompleted ?? this.isCompleted,
      isClaimed: isClaimed ?? this.isClaimed,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardWarChestCharge: rewardWarChestCharge ?? this.rewardWarChestCharge,
      difficulty: difficulty ?? this.difficulty,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetName': targetName,
    'targetAlias': targetAlias,
    'factionName': factionName,
    'targetSectorId': targetSectorId,
    'sectorName': sectorName,
    'description': description,
    'requirementDescription': requirementDescription,
    'iconEmoji': iconEmoji,
    'bountyType': bountyType,
    'targetValue': targetValue,
    'currentValue': currentValue,
    'isCompleted': isCompleted,
    'isClaimed': isClaimed,
    'rewardCrystals': rewardCrystals,
    'rewardWarChestCharge': rewardWarChestCharge,
    'difficulty': difficulty,
    'expiresAt': expiresAt.toIso8601String(),
  };

  factory ConquestBountyContract.fromJson(Map<String, dynamic> json) =>
      ConquestBountyContract(
        id: json['id'] as String,
        targetName: json['targetName'] as String,
        targetAlias: json['targetAlias'] as String? ?? 'Záškodník',
        factionName: json['factionName'] as String? ?? 'Neznámá frakce',
        targetSectorId: json['targetSectorId'] as String? ?? '',
        sectorName: json['sectorName'] as String? ?? 'Centrální sektor',
        description: json['description'] as String? ?? '',
        requirementDescription: json['requirementDescription'] as String? ?? '',
        iconEmoji: json['iconEmoji'] as String? ?? '💀',
        bountyType: json['bountyType'] as String? ?? 'distance_km',
        targetValue: (json['targetValue'] as num?)?.toDouble() ?? 3.0,
        currentValue: (json['currentValue'] as num?)?.toDouble() ?? 0.0,
        isCompleted: json['isCompleted'] as bool? ?? false,
        isClaimed: json['isClaimed'] as bool? ?? false,
        rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 100,
        rewardWarChestCharge:
            (json['rewardWarChestCharge'] as num?)?.toInt() ?? 20,
        difficulty: json['difficulty'] as String? ?? 'Standard',
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'] as String) ??
                  DateTime.now().add(const Duration(hours: 36))
            : DateTime.now().add(const Duration(hours: 36)),
      );
}

/// Offline District Championship Belt ("Mistrovský pás okresu").
class ConquestDistrictBelt {
  final String id;
  final String sectorId;
  final String sectorName;
  final String beltTitle;
  final String
  category; // 'endurance_km', 'hill_climb_m', 'speed_pace', 'night_owl'
  final String iconEmoji;
  final bool isPlayerHolder;
  final String holderName;
  final double playerRecord;
  final double rivalRecord;
  final String rivalHolderName;
  final int dailyDividendCrystals;
  final DateTime? lastClaimedDividendAt;
  final String beltTier; // 'bronze', 'silver', 'gold', 'apex'
  final String description;

  const ConquestDistrictBelt({
    required this.id,
    required this.sectorId,
    required this.sectorName,
    required this.beltTitle,
    required this.category,
    required this.iconEmoji,
    this.isPlayerHolder = false,
    required this.holderName,
    this.playerRecord = 0.0,
    required this.rivalRecord,
    required this.rivalHolderName,
    this.dailyDividendCrystals = 25,
    this.lastClaimedDividendAt,
    this.beltTier = 'gold',
    required this.description,
  });

  bool canClaimDividend([DateTime? now]) {
    if (!isPlayerHolder) return false;
    if (lastClaimedDividendAt == null) return true;
    final ref = now ?? DateTime.now();
    return ref.difference(lastClaimedDividendAt!).inHours >= 20;
  }

  String get tierColorHex {
    switch (beltTier) {
      case 'apex':
        return '#EC4899'; // Neon Pink Apex
      case 'gold':
        return '#FFD700'; // Gold
      case 'silver':
        return '#E2E8F0'; // Platinum Silver
      default:
        return '#CD7F32'; // Bronze
    }
  }

  String get recordUnit {
    switch (category) {
      case 'hill_climb_m':
        return 'm';
      case 'speed_pace':
        return 'min/km';
      default:
        return 'km';
    }
  }

  String get formattedPlayerRecord {
    if (category == 'speed_pace') {
      if (playerRecord <= 0.0) return '--:--';
      final min = playerRecord.toInt();
      final sec = ((playerRecord - min) * 60).round();
      return '$min:${sec.toString().padLeft(2, '0')} $recordUnit';
    }
    return '${playerRecord.toStringAsFixed(1)} $recordUnit';
  }

  String get formattedRivalRecord {
    if (category == 'speed_pace') {
      final min = rivalRecord.toInt();
      final sec = ((rivalRecord - min) * 60).round();
      return '$min:${sec.toString().padLeft(2, '0')} $recordUnit';
    }
    return '${rivalRecord.toStringAsFixed(1)} $recordUnit';
  }

  ConquestDistrictBelt copyWith({
    String? id,
    String? sectorId,
    String? sectorName,
    String? beltTitle,
    String? category,
    String? iconEmoji,
    bool? isPlayerHolder,
    String? holderName,
    double? playerRecord,
    double? rivalRecord,
    String? rivalHolderName,
    int? dailyDividendCrystals,
    DateTime? lastClaimedDividendAt,
    String? beltTier,
    String? description,
  }) {
    return ConquestDistrictBelt(
      id: id ?? this.id,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      beltTitle: beltTitle ?? this.beltTitle,
      category: category ?? this.category,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      isPlayerHolder: isPlayerHolder ?? this.isPlayerHolder,
      holderName: holderName ?? this.holderName,
      playerRecord: playerRecord ?? this.playerRecord,
      rivalRecord: rivalRecord ?? this.rivalRecord,
      rivalHolderName: rivalHolderName ?? this.rivalHolderName,
      dailyDividendCrystals:
          dailyDividendCrystals ?? this.dailyDividendCrystals,
      lastClaimedDividendAt:
          lastClaimedDividendAt ?? this.lastClaimedDividendAt,
      beltTier: beltTier ?? this.beltTier,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'beltTitle': beltTitle,
    'category': category,
    'iconEmoji': iconEmoji,
    'isPlayerHolder': isPlayerHolder,
    'holderName': holderName,
    'playerRecord': playerRecord,
    'rivalRecord': rivalRecord,
    'rivalHolderName': rivalHolderName,
    'dailyDividendCrystals': dailyDividendCrystals,
    'lastClaimedDividendAt': lastClaimedDividendAt?.toIso8601String(),
    'beltTier': beltTier,
    'description': description,
  };

  factory ConquestDistrictBelt.fromJson(Map<String, dynamic> json) =>
      ConquestDistrictBelt(
        id: json['id'] as String,
        sectorId: json['sectorId'] as String,
        sectorName: json['sectorName'] as String,
        beltTitle: json['beltTitle'] as String,
        category: json['category'] as String? ?? 'endurance_km',
        iconEmoji: json['iconEmoji'] as String? ?? '👑',
        isPlayerHolder: json['isPlayerHolder'] as bool? ?? false,
        holderName: json['holderName'] as String? ?? 'Neznámý vyzyvatel',
        playerRecord: (json['playerRecord'] as num?)?.toDouble() ?? 0.0,
        rivalRecord: (json['rivalRecord'] as num?)?.toDouble() ?? 10.0,
        rivalHolderName: json['rivalHolderName'] as String? ?? 'Viktor Vor',
        dailyDividendCrystals:
            (json['dailyDividendCrystals'] as num?)?.toInt() ?? 25,
        lastClaimedDividendAt: json['lastClaimedDividendAt'] != null
            ? DateTime.tryParse(json['lastClaimedDividendAt'] as String)
            : null,
        beltTier: json['beltTier'] as String? ?? 'gold',
        description: json['description'] as String? ?? '',
      );
}

/// Autonomous Cyber-Companion Drone partner for territory workouts ("Kyber-Doprovod").
class ConquestCompanion {
  final String id;
  final String name;
  final String callsign;
  final String archetype; // 'guardian', 'scavenger', 'pacer'
  final String iconEmoji;
  final int level;
  final int currentXp;
  final int xpToNextLevel;
  final int batteryPercent; // 0 to 100
  final bool isActive;
  final String accentColorHex;
  final String description;
  final String traitDescription;
  final List<String> unlockedPerks;

  const ConquestCompanion({
    required this.id,
    required this.name,
    required this.callsign,
    required this.archetype,
    required this.iconEmoji,
    this.level = 1,
    this.currentXp = 0,
    this.xpToNextLevel = 250,
    this.batteryPercent = 100,
    this.isActive = false,
    this.accentColorHex = '#38BDF8',
    required this.description,
    required this.traitDescription,
    this.unlockedPerks = const [],
  });

  double get progressRatio =>
      xpToNextLevel <= 0 ? 1.0 : (currentXp / xpToNextLevel).clamp(0.0, 1.0);

  bool get isMaxLevel => level >= 10;
  bool get isBatteryLow => batteryPercent <= 20;

  String get batteryFormatted => '$batteryPercent%';

  ConquestCompanion copyWith({
    String? id,
    String? name,
    String? callsign,
    String? archetype,
    String? iconEmoji,
    int? level,
    int? currentXp,
    int? xpToNextLevel,
    int? batteryPercent,
    bool? isActive,
    String? accentColorHex,
    String? description,
    String? traitDescription,
    List<String>? unlockedPerks,
  }) {
    return ConquestCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      callsign: callsign ?? this.callsign,
      archetype: archetype ?? this.archetype,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      level: level ?? this.level,
      currentXp: currentXp ?? this.currentXp,
      xpToNextLevel: xpToNextLevel ?? this.xpToNextLevel,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      isActive: isActive ?? this.isActive,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      description: description ?? this.description,
      traitDescription: traitDescription ?? this.traitDescription,
      unlockedPerks: unlockedPerks ?? this.unlockedPerks,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'callsign': callsign,
    'archetype': archetype,
    'iconEmoji': iconEmoji,
    'level': level,
    'currentXp': currentXp,
    'xpToNextLevel': xpToNextLevel,
    'batteryPercent': batteryPercent,
    'isActive': isActive,
    'accentColorHex': accentColorHex,
    'description': description,
    'traitDescription': traitDescription,
    'unlockedPerks': unlockedPerks,
  };

  factory ConquestCompanion.fromJson(Map<String, dynamic> json) =>
      ConquestCompanion(
        id: json['id'] as String,
        name: json['name'] as String,
        callsign: json['callsign'] as String? ?? 'Dron',
        archetype: json['archetype'] as String? ?? 'guardian',
        iconEmoji: json['iconEmoji'] as String? ?? '🤖',
        level: (json['level'] as num?)?.toInt() ?? 1,
        currentXp: (json['currentXp'] as num?)?.toInt() ?? 0,
        xpToNextLevel: (json['xpToNextLevel'] as num?)?.toInt() ?? 250,
        batteryPercent: (json['batteryPercent'] as num?)?.toInt() ?? 100,
        isActive: json['isActive'] as bool? ?? false,
        accentColorHex: json['accentColorHex'] as String? ?? '#38BDF8',
        description: json['description'] as String? ?? '',
        traitDescription: json['traitDescription'] as String? ?? '',
        unlockedPerks:
            (json['unlockedPerks'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );
}

/// Hostile faction tactical installation placed in sectors ("Frakční Sabotáž").
class ConquestSabotageTarget {
  final String id;
  final String sectorId;
  final String sectorName;
  final String factionName;
  final String structureType; // 'jammer', 'turret', 'depot'
  final String structureName;
  final String description;
  final String iconEmoji;
  final String objectiveType; // 'distance_km', 'elevation_m', 'fast_pace'
  final double targetRequirement;
  final double currentProgress;
  final int rewardCrystals;
  final int rewardWarChestCharge;
  final bool isDemolished;
  final DateTime? demolishedAt;

  const ConquestSabotageTarget({
    required this.id,
    required this.sectorId,
    required this.sectorName,
    required this.factionName,
    required this.structureType,
    required this.structureName,
    required this.description,
    required this.iconEmoji,
    required this.objectiveType,
    required this.targetRequirement,
    this.currentProgress = 0.0,
    this.rewardCrystals = 150,
    this.rewardWarChestCharge = 25,
    this.isDemolished = false,
    this.demolishedAt,
  });

  double get progressRatio => targetRequirement <= 0
      ? 1.0
      : (currentProgress / targetRequirement).clamp(0.0, 1.0);

  String get formattedRequirement {
    switch (objectiveType) {
      case 'elevation_m':
        return '+${targetRequirement.toInt()} m';
      case 'fast_pace':
        final min = targetRequirement.toInt();
        final sec = ((targetRequirement - min) * 60).round();
        return '$min:${sec.toString().padLeft(2, '0')} /km';
      default:
        return '${targetRequirement.toStringAsFixed(1)} km';
    }
  }

  String get formattedProgress {
    switch (objectiveType) {
      case 'elevation_m':
        return '+${currentProgress.toInt()} m';
      case 'fast_pace':
        if (currentProgress <= 0) return '--:--';
        final min = currentProgress.toInt();
        final sec = ((currentProgress - min) * 60).round();
        return '$min:${sec.toString().padLeft(2, '0')} /km';
      default:
        return '${currentProgress.toStringAsFixed(1)} km';
    }
  }

  ConquestSabotageTarget copyWith({
    String? id,
    String? sectorId,
    String? sectorName,
    String? factionName,
    String? structureType,
    String? structureName,
    String? description,
    String? iconEmoji,
    String? objectiveType,
    double? targetRequirement,
    double? currentProgress,
    int? rewardCrystals,
    int? rewardWarChestCharge,
    bool? isDemolished,
    DateTime? demolishedAt,
  }) {
    return ConquestSabotageTarget(
      id: id ?? this.id,
      sectorId: sectorId ?? this.sectorId,
      sectorName: sectorName ?? this.sectorName,
      factionName: factionName ?? this.factionName,
      structureType: structureType ?? this.structureType,
      structureName: structureName ?? this.structureName,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      objectiveType: objectiveType ?? this.objectiveType,
      targetRequirement: targetRequirement ?? this.targetRequirement,
      currentProgress: currentProgress ?? this.currentProgress,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardWarChestCharge: rewardWarChestCharge ?? this.rewardWarChestCharge,
      isDemolished: isDemolished ?? this.isDemolished,
      demolishedAt: demolishedAt ?? this.demolishedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sectorId': sectorId,
    'sectorName': sectorName,
    'factionName': factionName,
    'structureType': structureType,
    'structureName': structureName,
    'description': description,
    'iconEmoji': iconEmoji,
    'objectiveType': objectiveType,
    'targetRequirement': targetRequirement,
    'currentProgress': currentProgress,
    'rewardCrystals': rewardCrystals,
    'rewardWarChestCharge': rewardWarChestCharge,
    'isDemolished': isDemolished,
    'demolishedAt': demolishedAt?.toIso8601String(),
  };

  factory ConquestSabotageTarget.fromJson(
    Map<String, dynamic> json,
  ) => ConquestSabotageTarget(
    id: json['id'] as String,
    sectorId: json['sectorId'] as String,
    sectorName: json['sectorName'] as String,
    factionName: json['factionName'] as String,
    structureType: json['structureType'] as String? ?? 'jammer',
    structureName: json['structureName'] as String,
    description: json['description'] as String? ?? '',
    iconEmoji: json['iconEmoji'] as String? ?? '📡',
    objectiveType: json['objectiveType'] as String? ?? 'distance_km',
    targetRequirement: (json['targetRequirement'] as num?)?.toDouble() ?? 4.0,
    currentProgress: (json['currentProgress'] as num?)?.toDouble() ?? 0.0,
    rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 150,
    rewardWarChestCharge: (json['rewardWarChestCharge'] as num?)?.toInt() ?? 25,
    isDemolished: json['isDemolished'] as bool? ?? false,
    demolishedAt: json['demolishedAt'] != null
        ? DateTime.tryParse(json['demolishedAt'] as String)
        : null,
  );
}

/// Encrypted tactical data disk containing classified military blueprints
class ConquestDecryptionDisk {
  final String id;
  final String name;
  final String rarity; // 'rare', 'epic', 'legendary'
  final String iconEmoji;
  final String description;
  final String passiveBuffDescription;
  final String
  computingRequirementType; // 'distance_km', 'elevation_m', 'pace_burst'
  final double targetFlops;
  final double currentFlops;
  final bool isSlotActive;
  final bool isDecrypted;
  final DateTime? decryptedAt;
  final int rewardCrystals;
  final int rewardWarChestCharge;

  const ConquestDecryptionDisk({
    required this.id,
    required this.name,
    required this.rarity,
    required this.iconEmoji,
    required this.description,
    required this.passiveBuffDescription,
    required this.computingRequirementType,
    required this.targetFlops,
    this.currentFlops = 0.0,
    this.isSlotActive = false,
    this.isDecrypted = false,
    this.decryptedAt,
    this.rewardCrystals = 250,
    this.rewardWarChestCharge = 25,
  });

  double get progressRatio =>
      targetFlops > 0 ? (currentFlops / targetFlops).clamp(0.0, 1.0) : 0.0;

  bool get isFullyDecrypted => isDecrypted || currentFlops >= targetFlops;

  String get formattedRequirement {
    switch (computingRequirementType) {
      case 'distance_km':
        return '${targetFlops.toStringAsFixed(1)} km vzdálenost';
      case 'elevation_m':
        return '${targetFlops.toStringAsFixed(0)} m převýšení';
      case 'pace_burst':
        return '${targetFlops.toStringAsFixed(0)} min tempo';
      default:
        return '${targetFlops.toStringAsFixed(1)} FLOPS';
    }
  }

  String get formattedProgress {
    switch (computingRequirementType) {
      case 'distance_km':
        return '${currentFlops.toStringAsFixed(1)} / ${targetFlops.toStringAsFixed(1)} km';
      case 'elevation_m':
        return '${currentFlops.toStringAsFixed(0)} / ${targetFlops.toStringAsFixed(0)} m';
      case 'pace_burst':
        return '${currentFlops.toStringAsFixed(0)} / ${targetFlops.toStringAsFixed(0)} min';
      default:
        return '${currentFlops.toStringAsFixed(1)} / ${targetFlops.toStringAsFixed(1)} FLOPS';
    }
  }

  String get rarityColorHex {
    switch (rarity) {
      case 'legendary':
        return '#F59E0B';
      case 'epic':
        return '#8B5CF6';
      case 'rare':
      default:
        return '#06B6D4';
    }
  }

  String get rarityLabel {
    switch (rarity) {
      case 'legendary':
        return 'Legendární';
      case 'epic':
        return 'Epický';
      case 'rare':
      default:
        return 'Vzácný';
    }
  }

  ConquestDecryptionDisk copyWith({
    String? id,
    String? name,
    String? rarity,
    String? iconEmoji,
    String? description,
    String? passiveBuffDescription,
    String? computingRequirementType,
    double? targetFlops,
    double? currentFlops,
    bool? isSlotActive,
    bool? isDecrypted,
    DateTime? decryptedAt,
    int? rewardCrystals,
    int? rewardWarChestCharge,
  }) {
    return ConquestDecryptionDisk(
      id: id ?? this.id,
      name: name ?? this.name,
      rarity: rarity ?? this.rarity,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      description: description ?? this.description,
      passiveBuffDescription:
          passiveBuffDescription ?? this.passiveBuffDescription,
      computingRequirementType:
          computingRequirementType ?? this.computingRequirementType,
      targetFlops: targetFlops ?? this.targetFlops,
      currentFlops: currentFlops ?? this.currentFlops,
      isSlotActive: isSlotActive ?? this.isSlotActive,
      isDecrypted: isDecrypted ?? this.isDecrypted,
      decryptedAt: decryptedAt ?? this.decryptedAt,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardWarChestCharge: rewardWarChestCharge ?? this.rewardWarChestCharge,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'rarity': rarity,
    'iconEmoji': iconEmoji,
    'description': description,
    'passiveBuffDescription': passiveBuffDescription,
    'computingRequirementType': computingRequirementType,
    'targetFlops': targetFlops,
    'currentFlops': currentFlops,
    'isSlotActive': isSlotActive,
    'isDecrypted': isDecrypted,
    'decryptedAt': decryptedAt?.toIso8601String(),
    'rewardCrystals': rewardCrystals,
    'rewardWarChestCharge': rewardWarChestCharge,
  };

  factory ConquestDecryptionDisk.fromJson(Map<String, dynamic> json) =>
      ConquestDecryptionDisk(
        id: json['id'] as String,
        name: json['name'] as String,
        rarity: json['rarity'] as String? ?? 'rare',
        iconEmoji: json['iconEmoji'] as String? ?? '💾',
        description: json['description'] as String? ?? '',
        passiveBuffDescription: json['passiveBuffDescription'] as String? ?? '',
        computingRequirementType:
            json['computingRequirementType'] as String? ?? 'distance_km',
        targetFlops: (json['targetFlops'] as num?)?.toDouble() ?? 5.0,
        currentFlops: (json['currentFlops'] as num?)?.toDouble() ?? 0.0,
        isSlotActive: json['isSlotActive'] as bool? ?? false,
        isDecrypted: json['isDecrypted'] as bool? ?? false,
        decryptedAt: json['decryptedAt'] != null
            ? DateTime.tryParse(json['decryptedAt'] as String)
            : null,
        rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 250,
        rewardWarChestCharge:
            (json['rewardWarChestCharge'] as num?)?.toInt() ?? 25,
      );
}

/// Offline state of the player's Quantum Decryption Terminal
class ConquestDecryptionTerminalState {
  final bool isOverclocked;
  final DateTime? overclockExpiresAt;
  final int totalDisksDecrypted;
  final double totalFlopsGenerated;

  const ConquestDecryptionTerminalState({
    this.isOverclocked = false,
    this.overclockExpiresAt,
    this.totalDisksDecrypted = 0,
    this.totalFlopsGenerated = 0.0,
  });

  bool isOverclockActive([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    if (!isOverclocked || overclockExpiresAt == null) return false;
    return now.isBefore(overclockExpiresAt!);
  }

  String formattedOverclockCountdown([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    if (!isOverclockActive(now) || overclockExpiresAt == null) {
      return 'Neaktivní';
    }
    final remaining = overclockExpiresAt!.difference(now);
    final hours = remaining.inHours;
    final mins = remaining.inMinutes % 60;
    return '$hours h $mins m';
  }

  ConquestDecryptionTerminalState copyWith({
    bool? isOverclocked,
    DateTime? overclockExpiresAt,
    int? totalDisksDecrypted,
    double? totalFlopsGenerated,
  }) {
    return ConquestDecryptionTerminalState(
      isOverclocked: isOverclocked ?? this.isOverclocked,
      overclockExpiresAt: overclockExpiresAt ?? this.overclockExpiresAt,
      totalDisksDecrypted: totalDisksDecrypted ?? this.totalDisksDecrypted,
      totalFlopsGenerated: totalFlopsGenerated ?? this.totalFlopsGenerated,
    );
  }

  Map<String, dynamic> toJson() => {
    'isOverclocked': isOverclocked,
    'overclockExpiresAt': overclockExpiresAt?.toIso8601String(),
    'totalDisksDecrypted': totalDisksDecrypted,
    'totalFlopsGenerated': totalFlopsGenerated,
  };

  factory ConquestDecryptionTerminalState.fromJson(Map<String, dynamic> json) =>
      ConquestDecryptionTerminalState(
        isOverclocked: json['isOverclocked'] as bool? ?? false,
        overclockExpiresAt: json['overclockExpiresAt'] != null
            ? DateTime.tryParse(json['overclockExpiresAt'] as String)
            : null,
        totalDisksDecrypted:
            (json['totalDisksDecrypted'] as num?)?.toInt() ?? 0,
        totalFlopsGenerated:
            (json['totalFlopsGenerated'] as num?)?.toDouble() ?? 0.0,
      );
}

/// Rarity and item representation for contraband merchandise sold on the Syndicate Black Market
class ConquestBlackMarketItem {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final String rarity; // 'common', 'rare', 'epic', 'legendary', 'contraband'
  final int tokenCost; // Black Market Chips
  final int crystalCost; // Nanocrystals fallback/supplement
  final String
  effectType; // 'crypto_inject', 'battery_recharge', 'diamond_shield', 'citadel_breach', 'governor_immunity', 'speed_injector'
  final double effectValue;
  final bool isPurchased;

  const ConquestBlackMarketItem({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    this.rarity = 'rare',
    this.tokenCost = 2,
    this.crystalCost = 120,
    required this.effectType,
    this.effectValue = 1.0,
    this.isPurchased = false,
  });

  String get rarityLabel {
    switch (rarity) {
      case 'common':
        return 'Běžné';
      case 'rare':
        return 'Vzácné';
      case 'epic':
        return 'Epické';
      case 'legendary':
        return 'Legendární';
      case 'contraband':
        return 'Kontraband';
      default:
        return 'Speciální';
    }
  }

  int get rarityColorHex {
    switch (rarity) {
      case 'common':
        return 0xFF94A3B8; // Slate
      case 'rare':
        return 0xFF38BDF8; // Sky blue
      case 'epic':
        return 0xFFA855F7; // Purple
      case 'legendary':
        return 0xFFF59E0B; // Amber gold
      case 'contraband':
        return 0xFFEF4444; // Crimson red
      default:
        return 0xFF10B981;
    }
  }

  ConquestBlackMarketItem copyWith({
    String? title,
    String? description,
    String? iconEmoji,
    String? rarity,
    int? tokenCost,
    int? crystalCost,
    String? effectType,
    double? effectValue,
    bool? isPurchased,
  }) {
    return ConquestBlackMarketItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      rarity: rarity ?? this.rarity,
      tokenCost: tokenCost ?? this.tokenCost,
      crystalCost: crystalCost ?? this.crystalCost,
      effectType: effectType ?? this.effectType,
      effectValue: effectValue ?? this.effectValue,
      isPurchased: isPurchased ?? this.isPurchased,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'iconEmoji': iconEmoji,
    'rarity': rarity,
    'tokenCost': tokenCost,
    'crystalCost': crystalCost,
    'effectType': effectType,
    'effectValue': effectValue,
    'isPurchased': isPurchased,
  };

  factory ConquestBlackMarketItem.fromJson(Map<String, dynamic> json) =>
      ConquestBlackMarketItem(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        iconEmoji: json['iconEmoji'] as String? ?? '📦',
        rarity: json['rarity'] as String? ?? 'rare',
        tokenCost: (json['tokenCost'] as num?)?.toInt() ?? 2,
        crystalCost: (json['crystalCost'] as num?)?.toInt() ?? 120,
        effectType: json['effectType'] as String? ?? 'speed_injector',
        effectValue: (json['effectValue'] as num?)?.toDouble() ?? 1.0,
        isPurchased: json['isPurchased'] as bool? ?? false,
      );
}

/// Offline clandestine smuggler contract / heist completed via genuine athletic performance
class ConquestSmugglerContract {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final String
  targetType; // 'distance_km', 'elevation_m', 'pace_fast', 'duration_mins'
  final double targetRequirement;
  final double currentProgress;
  final bool isCompleted;
  final int rewardTokens;
  final int rewardCrystals;
  final int rewardWarChestCharge;

  const ConquestSmugglerContract({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.targetType,
    required this.targetRequirement,
    this.currentProgress = 0.0,
    this.isCompleted = false,
    this.rewardTokens = 2,
    this.rewardCrystals = 150,
    this.rewardWarChestCharge = 20,
  });

  double get progressRatio => targetRequirement > 0
      ? (currentProgress / targetRequirement).clamp(0.0, 1.0)
      : 0.0;

  String get formattedRequirement {
    switch (targetType) {
      case 'distance_km':
        return '${targetRequirement.toStringAsFixed(1)} km běh';
      case 'elevation_m':
        return '${targetRequirement.round()} m převýšení';
      case 'pace_fast':
        return '${targetRequirement.toStringAsFixed(1)} km pod 5:15 min/km';
      case 'duration_mins':
        return '${targetRequirement.round()} min kardio';
      default:
        return '${targetRequirement.toStringAsFixed(1)} cíl';
    }
  }

  String get formattedProgress {
    switch (targetType) {
      case 'distance_km':
      case 'pace_fast':
        return '${currentProgress.toStringAsFixed(1)} / ${targetRequirement.toStringAsFixed(1)} km';
      case 'elevation_m':
        return '${currentProgress.round()} / ${targetRequirement.round()} m';
      case 'duration_mins':
        return '${currentProgress.round()} / ${targetRequirement.round()} min';
      default:
        return '${currentProgress.toStringAsFixed(1)} / ${targetRequirement.toStringAsFixed(1)}';
    }
  }

  ConquestSmugglerContract copyWith({
    String? title,
    String? description,
    String? iconEmoji,
    String? targetType,
    double? targetRequirement,
    double? currentProgress,
    bool? isCompleted,
    int? rewardTokens,
    int? rewardCrystals,
    int? rewardWarChestCharge,
  }) {
    return ConquestSmugglerContract(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      targetType: targetType ?? this.targetType,
      targetRequirement: targetRequirement ?? this.targetRequirement,
      currentProgress: currentProgress ?? this.currentProgress,
      isCompleted: isCompleted ?? this.isCompleted,
      rewardTokens: rewardTokens ?? this.rewardTokens,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardWarChestCharge: rewardWarChestCharge ?? this.rewardWarChestCharge,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'iconEmoji': iconEmoji,
    'targetType': targetType,
    'targetRequirement': targetRequirement,
    'currentProgress': currentProgress,
    'isCompleted': isCompleted,
    'rewardTokens': rewardTokens,
    'rewardCrystals': rewardCrystals,
    'rewardWarChestCharge': rewardWarChestCharge,
  };

  factory ConquestSmugglerContract.fromJson(
    Map<String, dynamic> json,
  ) => ConquestSmugglerContract(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    iconEmoji: json['iconEmoji'] as String? ?? '📜',
    targetType: json['targetType'] as String? ?? 'distance_km',
    targetRequirement: (json['targetRequirement'] as num?)?.toDouble() ?? 5.0,
    currentProgress: (json['currentProgress'] as num?)?.toDouble() ?? 0.0,
    isCompleted: json['isCompleted'] as bool? ?? false,
    rewardTokens: (json['rewardTokens'] as num?)?.toInt() ?? 2,
    rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 150,
    rewardWarChestCharge: (json['rewardWarChestCharge'] as num?)?.toInt() ?? 20,
  );
}

/// Offline state of the player's Syndicate Black Market Outpost
class ConquestBlackMarketState {
  final int
  outpostLevel; // 1 to 4: 1=Stoka & Úkryt, 2=Tajné Skladiště, 3=Černý Syndikátní Přístav, 4=Stínová Centrála
  final int blackTokens; // Black Market Chips
  final int totalPurchases;
  final int totalContractsCompleted;
  final DateTime? nextRefreshAt;
  final List<ConquestBlackMarketItem> items;
  final List<ConquestSmugglerContract> contracts;

  const ConquestBlackMarketState({
    this.outpostLevel = 1,
    this.blackTokens = 5,
    this.totalPurchases = 0,
    this.totalContractsCompleted = 0,
    this.nextRefreshAt,
    this.items = const [],
    this.contracts = const [],
  });

  String get outpostLevelName {
    switch (outpostLevel) {
      case 1:
        return 'Stoka & Úkryt';
      case 2:
        return 'Tajné Skladiště';
      case 3:
        return 'Černý Syndikátní Přístav';
      case 4:
        return 'Stínová Centrála';
      default:
        return 'Pašerácká Základna Lv.$outpostLevel';
    }
  }

  int get availableItemsCount => items.where((i) => !i.isPurchased).length;
  int get activeContractsCount => contracts.where((c) => !c.isCompleted).length;
  int get completedContractsCount =>
      contracts.where((c) => c.isCompleted).length;

  int get upgradeCostCrystals {
    switch (outpostLevel) {
      case 1:
        return 180;
      case 2:
        return 350;
      case 3:
        return 600;
      default:
        return 9999;
    }
  }

  bool get isMaxLevel => outpostLevel >= 4;

  ConquestBlackMarketState copyWith({
    int? outpostLevel,
    int? blackTokens,
    int? totalPurchases,
    int? totalContractsCompleted,
    DateTime? nextRefreshAt,
    List<ConquestBlackMarketItem>? items,
    List<ConquestSmugglerContract>? contracts,
  }) {
    return ConquestBlackMarketState(
      outpostLevel: outpostLevel ?? this.outpostLevel,
      blackTokens: blackTokens ?? this.blackTokens,
      totalPurchases: totalPurchases ?? this.totalPurchases,
      totalContractsCompleted:
          totalContractsCompleted ?? this.totalContractsCompleted,
      nextRefreshAt: nextRefreshAt ?? this.nextRefreshAt,
      items: items ?? this.items,
      contracts: contracts ?? this.contracts,
    );
  }

  Map<String, dynamic> toJson() => {
    'outpostLevel': outpostLevel,
    'blackTokens': blackTokens,
    'totalPurchases': totalPurchases,
    'totalContractsCompleted': totalContractsCompleted,
    'nextRefreshAt': nextRefreshAt?.toIso8601String(),
    'items': items.map((i) => i.toJson()).toList(),
    'contracts': contracts.map((c) => c.toJson()).toList(),
  };

  factory ConquestBlackMarketState.fromJson(Map<String, dynamic> json) =>
      ConquestBlackMarketState(
        outpostLevel: (json['outpostLevel'] as num?)?.toInt() ?? 1,
        blackTokens: (json['blackTokens'] as num?)?.toInt() ?? 5,
        totalPurchases: (json['totalPurchases'] as num?)?.toInt() ?? 0,
        totalContractsCompleted:
            (json['totalContractsCompleted'] as num?)?.toInt() ?? 0,
        nextRefreshAt: json['nextRefreshAt'] != null
            ? DateTime.tryParse(json['nextRefreshAt'] as String)
            : null,
        items: json['items'] != null
            ? (json['items'] as List<dynamic>)
                  .map(
                    (e) => ConquestBlackMarketItem.fromJson(
                      e as Map<String, dynamic>,
                    ),
                  )
                  .toList()
            : const [],
        contracts: json['contracts'] != null
            ? (json['contracts'] as List<dynamic>)
                  .map(
                    (e) => ConquestSmugglerContract.fromJson(
                      e as Map<String, dynamic>,
                    ),
                  )
                  .toList()
            : const [],
      );
}

/// Modular systems installed on the Faction Sky Dreadnought
class ConquestDreadnoughtModule {
  final String id;
  final String name;
  final String type; // 'turbines', 'cannons', 'shield', 'hangar'
  final int level; // 1 to 5
  final int upgradeCostCrystals;
  final String bonusDescription;
  final String iconEmoji;

  const ConquestDreadnoughtModule({
    required this.id,
    required this.name,
    required this.type,
    this.level = 1,
    this.upgradeCostCrystals = 150,
    required this.bonusDescription,
    required this.iconEmoji,
  });

  bool get isMaxLevel => level >= 5;
  int get tier => level;

  ConquestDreadnoughtModule copyWith({
    int? level,
    int? upgradeCostCrystals,
    String? bonusDescription,
  }) {
    return ConquestDreadnoughtModule(
      id: id,
      name: name,
      type: type,
      level: level ?? this.level,
      upgradeCostCrystals: upgradeCostCrystals ?? this.upgradeCostCrystals,
      bonusDescription: bonusDescription ?? this.bonusDescription,
      iconEmoji: iconEmoji,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'level': level,
    'upgradeCostCrystals': upgradeCostCrystals,
    'bonusDescription': bonusDescription,
    'iconEmoji': iconEmoji,
  };

  factory ConquestDreadnoughtModule.fromJson(Map<String, dynamic> json) =>
      ConquestDreadnoughtModule(
        id: json['id'] as String,
        name: json['name'] as String,
        type: json['type'] as String,
        level: (json['level'] as num?)?.toInt() ?? 1,
        upgradeCostCrystals:
            (json['upgradeCostCrystals'] as num?)?.toInt() ?? 150,
        bonusDescription: json['bonusDescription'] as String? ?? '',
        iconEmoji: json['iconEmoji'] as String? ?? '⚙️',
      );
}

/// The player's Faction Sky Dreadnought Flagship
class ConquestSkyDreadnought {
  final String name;
  final String callsign;
  final String archetype; // 'cruiser', 'destroyer', 'fortress'
  final int level;
  final int hullPercent; // 0 to 100
  final int fuelPercent; // 0 to 100
  final double totalFlightKm;
  final String stationedSectorId; // 'alfa', 'beta', 'gamma', 'delta', 'patrol'
  final DateTime? lastBombardmentAt;
  final bool isBombardmentReady;
  final List<ConquestDreadnoughtModule> modules;

  const ConquestSkyDreadnought({
    this.name = 'SMS Borealis',
    this.callsign = 'Vlajková Loď Syndikátu',
    this.archetype = 'cruiser',
    this.level = 1,
    this.hullPercent = 100,
    this.fuelPercent = 80,
    this.totalFlightKm = 0.0,
    this.stationedSectorId = 'alfa',
    this.lastBombardmentAt,
    this.isBombardmentReady = true,
    this.modules = const [],
  });

  bool get isAirCoverActive => fuelPercent > 0 && hullPercent > 20;

  String get stationedSectorName {
    switch (stationedSectorId) {
      case 'alfa':
        return 'Sektor Alfa';
      case 'beta':
        return 'Sektor Beta';
      case 'gamma':
        return 'Sektor Gamma';
      case 'delta':
        return 'Sektor Delta';
      case 'patrol':
      default:
        return 'Hlídková Trasa Kraje';
    }
  }

  int get bombardmentDamage {
    final cannonModule = modules.firstWhere(
      (m) => m.type == 'cannons',
      orElse: () => const ConquestDreadnoughtModule(
        id: '',
        name: '',
        type: 'cannons',
        level: 1,
        bonusDescription: '',
        iconEmoji: '',
      ),
    );
    return 300 + (cannonModule.level - 1) * 100;
  }

  String get levelTitle {
    switch (level) {
      case 1:
        return 'Průzkumný Letoun';
      case 2:
        return 'Bojový Křižník';
      case 3:
        return 'Těžký Leviatan';
      default:
        return 'Nebeská Citadela';
    }
  }

  ConquestSkyDreadnought copyWith({
    String? name,
    String? callsign,
    String? archetype,
    int? level,
    int? hullPercent,
    int? fuelPercent,
    double? totalFlightKm,
    String? stationedSectorId,
    DateTime? lastBombardmentAt,
    bool? isBombardmentReady,
    List<ConquestDreadnoughtModule>? modules,
  }) {
    return ConquestSkyDreadnought(
      name: name ?? this.name,
      callsign: callsign ?? this.callsign,
      archetype: archetype ?? this.archetype,
      level: level ?? this.level,
      hullPercent: hullPercent ?? this.hullPercent,
      fuelPercent: fuelPercent ?? this.fuelPercent,
      totalFlightKm: totalFlightKm ?? this.totalFlightKm,
      stationedSectorId: stationedSectorId ?? this.stationedSectorId,
      lastBombardmentAt: lastBombardmentAt ?? this.lastBombardmentAt,
      isBombardmentReady: isBombardmentReady ?? this.isBombardmentReady,
      modules: modules ?? this.modules,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'callsign': callsign,
    'archetype': archetype,
    'level': level,
    'hullPercent': hullPercent,
    'fuelPercent': fuelPercent,
    'totalFlightKm': totalFlightKm,
    'stationedSectorId': stationedSectorId,
    'lastBombardmentAt': lastBombardmentAt?.toIso8601String(),
    'isBombardmentReady': isBombardmentReady,
    'modules': modules.map((m) => m.toJson()).toList(),
  };

  factory ConquestSkyDreadnought.fromJson(Map<String, dynamic> json) =>
      ConquestSkyDreadnought(
        name: json['name'] as String? ?? 'SMS Borealis',
        callsign: json['callsign'] as String? ?? 'Vlajková Loď Syndikátu',
        archetype: json['archetype'] as String? ?? 'cruiser',
        level: (json['level'] as num?)?.toInt() ?? 1,
        hullPercent: (json['hullPercent'] as num?)?.toInt() ?? 100,
        fuelPercent: (json['fuelPercent'] as num?)?.toInt() ?? 80,
        totalFlightKm: (json['totalFlightKm'] as num?)?.toDouble() ?? 0.0,
        stationedSectorId: json['stationedSectorId'] as String? ?? 'alfa',
        lastBombardmentAt: json['lastBombardmentAt'] != null
            ? DateTime.tryParse(json['lastBombardmentAt'] as String)
            : null,
        isBombardmentReady: json['isBombardmentReady'] as bool? ?? true,
        modules: json['modules'] != null
            ? (json['modules'] as List<dynamic>)
                  .map(
                    (e) => ConquestDreadnoughtModule.fromJson(
                      e as Map<String, dynamic>,
                    ),
                  )
                  .toList()
            : const [],
      );
}

/// Tactical directive issued by the High Command
class ConquestWarDirective {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final String
  targetType; // 'distance_km', 'elevation_m', 'fast_pace', 'combos'
  final double targetRequirement;
  final double currentProgress;
  final bool isCompleted;
  final int rewardCrystals;
  final int rewardMedals;
  final int phaseTier; // 1 = Bronzová fáze, 2 = Stříbrná fáze, 3 = Zlatá fáze

  const ConquestWarDirective({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.targetType,
    required this.targetRequirement,
    this.currentProgress = 0.0,
    this.isCompleted = false,
    this.rewardCrystals = 150,
    this.rewardMedals = 1,
    this.phaseTier = 1,
  });

  double get progressRatio => targetRequirement > 0
      ? (currentProgress / targetRequirement).clamp(0.0, 1.0)
      : 0.0;

  String get phaseTierLabel {
    switch (phaseTier) {
      case 1:
        return 'Bronzová Směrnice';
      case 2:
        return 'Stříbrná Směrnice';
      case 3:
      default:
        return 'Zlatá Směrnice';
    }
  }

  String get formattedRequirement {
    switch (targetType) {
      case 'distance_km':
        return '${targetRequirement.toStringAsFixed(1)} km běh';
      case 'elevation_m':
        return '${targetRequirement.round()} m převýšení';
      case 'fast_pace':
        return '${targetRequirement.toStringAsFixed(1)} km v tempu';
      default:
        return '${targetRequirement.toStringAsFixed(1)} cíl';
    }
  }

  String get formattedProgress {
    switch (targetType) {
      case 'distance_km':
      case 'fast_pace':
        return '${currentProgress.toStringAsFixed(1)} / ${targetRequirement.toStringAsFixed(1)} km';
      case 'elevation_m':
        return '${currentProgress.round()} / ${targetRequirement.round()} m';
      default:
        return '${currentProgress.toStringAsFixed(1)} / ${targetRequirement.toStringAsFixed(1)}';
    }
  }

  ConquestWarDirective copyWith({
    String? title,
    String? description,
    String? iconEmoji,
    String? targetType,
    double? targetRequirement,
    double? currentProgress,
    bool? isCompleted,
    int? rewardCrystals,
    int? rewardMedals,
    int? phaseTier,
  }) {
    return ConquestWarDirective(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      targetType: targetType ?? this.targetType,
      targetRequirement: targetRequirement ?? this.targetRequirement,
      currentProgress: currentProgress ?? this.currentProgress,
      isCompleted: isCompleted ?? this.isCompleted,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      rewardMedals: rewardMedals ?? this.rewardMedals,
      phaseTier: phaseTier ?? this.phaseTier,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'iconEmoji': iconEmoji,
    'targetType': targetType,
    'targetRequirement': targetRequirement,
    'currentProgress': currentProgress,
    'isCompleted': isCompleted,
    'rewardCrystals': rewardCrystals,
    'rewardMedals': rewardMedals,
    'phaseTier': phaseTier,
  };

  factory ConquestWarDirective.fromJson(Map<String, dynamic> json) =>
      ConquestWarDirective(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        iconEmoji: json['iconEmoji'] as String? ?? '📜',
        targetType: json['targetType'] as String? ?? 'distance_km',
        targetRequirement:
            (json['targetRequirement'] as num?)?.toDouble() ?? 5.0,
        currentProgress: (json['currentProgress'] as num?)?.toDouble() ?? 0.0,
        isCompleted: json['isCompleted'] as bool? ?? false,
        rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 150,
        rewardMedals: (json['rewardMedals'] as num?)?.toInt() ?? 1,
        phaseTier: (json['phaseTier'] as num?)?.toInt() ?? 1,
      );
}

/// Offline state of the Faction Sky Dreadnought & High Command War Council
class ConquestWarCouncilState {
  final ConquestSkyDreadnought dreadnought;
  final List<ConquestWarDirective> directives;
  final int commandMedals;
  final int militaryRankLevel; // 1 to 6
  final int totalDirectivesCompleted;
  final int totalBombardmentsFired;

  const ConquestWarCouncilState({
    this.dreadnought = const ConquestSkyDreadnought(),
    this.directives = const [],
    this.commandMedals = 0,
    this.militaryRankLevel = 1,
    this.totalDirectivesCompleted = 0,
    this.totalBombardmentsFired = 0,
  });

  String get militaryRankTitle {
    switch (militaryRankLevel) {
      case 1:
        return 'Poručík Letky';
      case 2:
        return 'Kapitán Vzducholodi';
      case 3:
        return 'Komandér Flotily';
      case 4:
        return 'Plukovník Vzdušných Sil';
      case 5:
        return 'Generál Válečné Rady';
      case 6:
      default:
        return 'Polní Maršál Okresu';
    }
  }

  int get medalsToNextRank {
    switch (militaryRankLevel) {
      case 1:
        return 3;
      case 2:
        return 6;
      case 3:
        return 10;
      case 4:
        return 15;
      case 5:
        return 22;
      default:
        return 999;
    }
  }

  bool get isMaxMilitaryRank => militaryRankLevel >= 6;

  int get activeDirectivesCount =>
      directives.where((d) => !d.isCompleted).length;
  int get completedDirectivesCount =>
      directives.where((d) => d.isCompleted).length;

  ConquestWarCouncilState copyWith({
    ConquestSkyDreadnought? dreadnought,
    List<ConquestWarDirective>? directives,
    int? commandMedals,
    int? militaryRankLevel,
    int? totalDirectivesCompleted,
    int? totalBombardmentsFired,
  }) {
    return ConquestWarCouncilState(
      dreadnought: dreadnought ?? this.dreadnought,
      directives: directives ?? this.directives,
      commandMedals: commandMedals ?? this.commandMedals,
      militaryRankLevel: militaryRankLevel ?? this.militaryRankLevel,
      totalDirectivesCompleted:
          totalDirectivesCompleted ?? this.totalDirectivesCompleted,
      totalBombardmentsFired:
          totalBombardmentsFired ?? this.totalBombardmentsFired,
    );
  }

  Map<String, dynamic> toJson() => {
    'dreadnought': dreadnought.toJson(),
    'directives': directives.map((d) => d.toJson()).toList(),
    'commandMedals': commandMedals,
    'militaryRankLevel': militaryRankLevel,
    'totalDirectivesCompleted': totalDirectivesCompleted,
    'totalBombardmentsFired': totalBombardmentsFired,
  };

  factory ConquestWarCouncilState.fromJson(Map<String, dynamic> json) =>
      ConquestWarCouncilState(
        dreadnought: json['dreadnought'] != null
            ? ConquestSkyDreadnought.fromJson(
                json['dreadnought'] as Map<String, dynamic>,
              )
            : const ConquestSkyDreadnought(),
        directives: json['directives'] != null
            ? (json['directives'] as List<dynamic>)
                  .map(
                    (e) => ConquestWarDirective.fromJson(
                      e as Map<String, dynamic>,
                    ),
                  )
                  .toList()
            : const [],
        commandMedals: (json['commandMedals'] as num?)?.toInt() ?? 0,
        militaryRankLevel: (json['militaryRankLevel'] as num?)?.toInt() ?? 1,
        totalDirectivesCompleted:
            (json['totalDirectivesCompleted'] as num?)?.toInt() ?? 0,
        totalBombardmentsFired:
            (json['totalBombardmentsFired'] as num?)?.toInt() ?? 0,
      );
}

/// Represents a technology node in the Faction Research Academy
class ConquestTechNode {
  final String id;
  final String title;
  final String branch; // 'kinetics', 'cyberBio', 'astro', 'precursor'
  final String branchTitle;
  final String description;
  final int rpCost;
  final int currentRp;
  final bool isUnlocked;
  final bool isResearching;
  final String iconEmoji;
  final int tier;
  final String passiveBuffDescription;

  const ConquestTechNode({
    required this.id,
    required this.title,
    required this.branch,
    required this.branchTitle,
    required this.description,
    required this.rpCost,
    this.currentRp = 0,
    this.isUnlocked = false,
    this.isResearching = false,
    required this.iconEmoji,
    this.tier = 1,
    required this.passiveBuffDescription,
  });

  double get progress =>
      rpCost > 0 ? (currentRp / rpCost).clamp(0.0, 1.0) : 1.0;
  int get remainingRp => (rpCost - currentRp).clamp(0, rpCost);

  ConquestTechNode copyWith({
    String? id,
    String? title,
    String? branch,
    String? branchTitle,
    String? description,
    int? rpCost,
    int? currentRp,
    bool? isUnlocked,
    bool? isResearching,
    String? iconEmoji,
    int? tier,
    String? passiveBuffDescription,
  }) {
    return ConquestTechNode(
      id: id ?? this.id,
      title: title ?? this.title,
      branch: branch ?? this.branch,
      branchTitle: branchTitle ?? this.branchTitle,
      description: description ?? this.description,
      rpCost: rpCost ?? this.rpCost,
      currentRp: currentRp ?? this.currentRp,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      isResearching: isResearching ?? this.isResearching,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      tier: tier ?? this.tier,
      passiveBuffDescription:
          passiveBuffDescription ?? this.passiveBuffDescription,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'branch': branch,
    'branchTitle': branchTitle,
    'description': description,
    'rpCost': rpCost,
    'currentRp': currentRp,
    'isUnlocked': isUnlocked,
    'isResearching': isResearching,
    'iconEmoji': iconEmoji,
    'tier': tier,
    'passiveBuffDescription': passiveBuffDescription,
  };

  factory ConquestTechNode.fromJson(Map<String, dynamic> json) =>
      ConquestTechNode(
        id: json['id'] as String,
        title: json['title'] as String,
        branch: json['branch'] as String? ?? 'kinetics',
        branchTitle: json['branchTitle'] as String? ?? 'Vojenská kinetika',
        description: json['description'] as String? ?? '',
        rpCost: (json['rpCost'] as num?)?.toInt() ?? 100,
        currentRp: (json['currentRp'] as num?)?.toInt() ?? 0,
        isUnlocked: json['isUnlocked'] as bool? ?? false,
        isResearching: json['isResearching'] as bool? ?? false,
        iconEmoji: json['iconEmoji'] as String? ?? '🔬',
        tier: (json['tier'] as num?)?.toInt() ?? 1,
        passiveBuffDescription: json['passiveBuffDescription'] as String? ?? '',
      );
}

/// Offline state of the Faction Research Academy & Tech Tree
class ConquestResearchAcademyState {
  final int researchPoints;
  final List<ConquestTechNode> nodes;
  final String? activeResearchNodeId;
  final int totalTechsUnlocked;

  const ConquestResearchAcademyState({
    this.researchPoints = 0,
    this.nodes = const [],
    this.activeResearchNodeId,
    this.totalTechsUnlocked = 0,
  });

  ConquestTechNode? get activeNode {
    if (activeResearchNodeId == null) return null;
    for (final node in nodes) {
      if (node.id == activeResearchNodeId) return node;
    }
    return null;
  }

  int get unlockedCount => nodes.where((n) => n.isUnlocked).length;
  int get totalNodesCount => nodes.length;
  double get totalResearchProgress =>
      totalNodesCount > 0 ? (unlockedCount / totalNodesCount) : 0.0;

  ConquestResearchAcademyState copyWith({
    int? researchPoints,
    List<ConquestTechNode>? nodes,
    String? activeResearchNodeId,
    int? totalTechsUnlocked,
  }) {
    return ConquestResearchAcademyState(
      researchPoints: researchPoints ?? this.researchPoints,
      nodes: nodes ?? this.nodes,
      activeResearchNodeId: activeResearchNodeId ?? this.activeResearchNodeId,
      totalTechsUnlocked: totalTechsUnlocked ?? this.totalTechsUnlocked,
    );
  }

  Map<String, dynamic> toJson() => {
    'researchPoints': researchPoints,
    'nodes': nodes.map((n) => n.toJson()).toList(),
    'activeResearchNodeId': activeResearchNodeId,
    'totalTechsUnlocked': totalTechsUnlocked,
  };

  factory ConquestResearchAcademyState.fromJson(Map<String, dynamic> json) =>
      ConquestResearchAcademyState(
        researchPoints: (json['researchPoints'] as num?)?.toInt() ?? 0,
        nodes: json['nodes'] != null
            ? (json['nodes'] as List<dynamic>)
                  .map(
                    (e) => ConquestTechNode.fromJson(e as Map<String, dynamic>),
                  )
                  .toList()
            : const [],
        activeResearchNodeId: json['activeResearchNodeId'] as String?,
        totalTechsUnlocked: (json['totalTechsUnlocked'] as num?)?.toInt() ?? 0,
      );
}

/// Rival champion in the Grand Coliseum tournament
class ConquestArenaChampion {
  final String id;
  final String name;
  final String title;
  final int divisionTier; // 1 to 5
  final String avatarEmoji;
  final double requiredDistanceKm;
  final double requiredMaxPaceMinKm;
  final double requiredElevationM;
  final int rewardGlory;
  final int rewardCrystals;
  final bool isDefeated;
  final bool isCurrentChallenger;
  final String tacticalQuote;

  const ConquestArenaChampion({
    required this.id,
    required this.name,
    required this.title,
    required this.divisionTier,
    required this.avatarEmoji,
    required this.requiredDistanceKm,
    required this.requiredMaxPaceMinKm,
    this.requiredElevationM = 0.0,
    required this.rewardGlory,
    required this.rewardCrystals,
    this.isDefeated = false,
    this.isCurrentChallenger = false,
    required this.tacticalQuote,
  });

  ConquestArenaChampion copyWith({
    String? id,
    String? name,
    String? title,
    int? divisionTier,
    String? avatarEmoji,
    double? requiredDistanceKm,
    double? requiredMaxPaceMinKm,
    double? requiredElevationM,
    int? rewardGlory,
    int? rewardCrystals,
    bool? isDefeated,
    bool? isCurrentChallenger,
    String? tacticalQuote,
  }) {
    return ConquestArenaChampion(
      id: id ?? this.id,
      name: name ?? this.name,
      title: title ?? this.title,
      divisionTier: divisionTier ?? this.divisionTier,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      requiredDistanceKm: requiredDistanceKm ?? this.requiredDistanceKm,
      requiredMaxPaceMinKm: requiredMaxPaceMinKm ?? this.requiredMaxPaceMinKm,
      requiredElevationM: requiredElevationM ?? this.requiredElevationM,
      rewardGlory: rewardGlory ?? this.rewardGlory,
      rewardCrystals: rewardCrystals ?? this.rewardCrystals,
      isDefeated: isDefeated ?? this.isDefeated,
      isCurrentChallenger: isCurrentChallenger ?? this.isCurrentChallenger,
      tacticalQuote: tacticalQuote ?? this.tacticalQuote,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'title': title,
    'divisionTier': divisionTier,
    'avatarEmoji': avatarEmoji,
    'requiredDistanceKm': requiredDistanceKm,
    'requiredMaxPaceMinKm': requiredMaxPaceMinKm,
    'requiredElevationM': requiredElevationM,
    'rewardGlory': rewardGlory,
    'rewardCrystals': rewardCrystals,
    'isDefeated': isDefeated,
    'isCurrentChallenger': isCurrentChallenger,
    'tacticalQuote': tacticalQuote,
  };

  factory ConquestArenaChampion.fromJson(
    Map<String, dynamic> json,
  ) => ConquestArenaChampion(
    id: json['id'] as String,
    name: json['name'] as String,
    title: json['title'] as String,
    divisionTier: (json['divisionTier'] as num?)?.toInt() ?? 1,
    avatarEmoji: json['avatarEmoji'] as String? ?? '🤺',
    requiredDistanceKm: (json['requiredDistanceKm'] as num?)?.toDouble() ?? 5.0,
    requiredMaxPaceMinKm:
        (json['requiredMaxPaceMinKm'] as num?)?.toDouble() ?? 6.0,
    requiredElevationM: (json['requiredElevationM'] as num?)?.toDouble() ?? 0.0,
    rewardGlory: (json['rewardGlory'] as num?)?.toInt() ?? 100,
    rewardCrystals: (json['rewardCrystals'] as num?)?.toInt() ?? 200,
    isDefeated: json['isDefeated'] as bool? ?? false,
    isCurrentChallenger: json['isCurrentChallenger'] as bool? ?? false,
    tacticalQuote: json['tacticalQuote'] as String? ?? 'Ukaž, co v tobě je!',
  );
}

/// Offline state of the Grand Coliseum & Gladiator Tournaments
class ConquestColiseumState {
  final int gloryPoints;
  final int currentDivisionTier; // 1 to 5
  final List<ConquestArenaChampion> champions;
  final String? activeChallengerId;
  final int trophiesCount;

  const ConquestColiseumState({
    this.gloryPoints = 0,
    this.currentDivisionTier = 1,
    this.champions = const [],
    this.activeChallengerId,
    this.trophiesCount = 0,
  });

  String get divisionTitle {
    switch (currentDivisionTier) {
      case 1:
        return 'Bronzová Divize (Nováčci)';
      case 2:
        return 'Stříbrná Divize (Veteráni)';
      case 3:
        return 'Zlatá Divize (Šampioni)';
      case 4:
        return 'Diamantová Divize (Gladiátoři)';
      case 5:
      default:
        return 'Titánská Divize (Vládci Arény)';
    }
  }

  bool get isMaxDivision => currentDivisionTier >= 5;

  ConquestArenaChampion? get activeChallenger {
    if (activeChallengerId == null) return null;
    for (final champ in champions) {
      if (champ.id == activeChallengerId) return champ;
    }
    return null;
  }

  int get defeatedCount => champions.where((c) => c.isDefeated).length;

  ConquestColiseumState copyWith({
    int? gloryPoints,
    int? currentDivisionTier,
    List<ConquestArenaChampion>? champions,
    String? activeChallengerId,
    int? trophiesCount,
  }) {
    return ConquestColiseumState(
      gloryPoints: gloryPoints ?? this.gloryPoints,
      currentDivisionTier: currentDivisionTier ?? this.currentDivisionTier,
      champions: champions ?? this.champions,
      activeChallengerId: activeChallengerId ?? this.activeChallengerId,
      trophiesCount: trophiesCount ?? this.trophiesCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'gloryPoints': gloryPoints,
    'currentDivisionTier': currentDivisionTier,
    'champions': champions.map((c) => c.toJson()).toList(),
    'activeChallengerId': activeChallengerId,
    'trophiesCount': trophiesCount,
  };

  factory ConquestColiseumState.fromJson(
    Map<String, dynamic> json,
  ) => ConquestColiseumState(
    gloryPoints: (json['gloryPoints'] as num?)?.toInt() ?? 0,
    currentDivisionTier: (json['currentDivisionTier'] as num?)?.toInt() ?? 1,
    champions: json['champions'] != null
        ? (json['champions'] as List<dynamic>)
              .map(
                (e) =>
                    ConquestArenaChampion.fromJson(e as Map<String, dynamic>),
              )
              .toList()
        : const [],
    activeChallengerId: json['activeChallengerId'] as String?,
    trophiesCount: (json['trophiesCount'] as num?)?.toInt() ?? 0,
  );
}

/// Modular upgrade part for the Titan Mech
class ConquestMechModule {
  final String id;
  final String slotName;
  final String name;
  final int level;
  final int maxLevel;
  final String bonusType;
  final double bonusValue;
  final int upgradeCostCrystals;
  final int upgradeCostRp;
  final String iconEmoji;

  const ConquestMechModule({
    required this.id,
    required this.slotName,
    required this.name,
    this.level = 1,
    this.maxLevel = 5,
    required this.bonusType,
    required this.bonusValue,
    required this.upgradeCostCrystals,
    required this.upgradeCostRp,
    required this.iconEmoji,
  });

  bool get isMaxLevel => level >= maxLevel;

  ConquestMechModule copyWith({
    String? id,
    String? slotName,
    String? name,
    int? level,
    int? maxLevel,
    String? bonusType,
    double? bonusValue,
    int? upgradeCostCrystals,
    int? upgradeCostRp,
    String? iconEmoji,
  }) {
    return ConquestMechModule(
      id: id ?? this.id,
      slotName: slotName ?? this.slotName,
      name: name ?? this.name,
      level: level ?? this.level,
      maxLevel: maxLevel ?? this.maxLevel,
      bonusType: bonusType ?? this.bonusType,
      bonusValue: bonusValue ?? this.bonusValue,
      upgradeCostCrystals: upgradeCostCrystals ?? this.upgradeCostCrystals,
      upgradeCostRp: upgradeCostRp ?? this.upgradeCostRp,
      iconEmoji: iconEmoji ?? this.iconEmoji,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slotName': slotName,
    'name': name,
    'level': level,
    'maxLevel': maxLevel,
    'bonusType': bonusType,
    'bonusValue': bonusValue,
    'upgradeCostCrystals': upgradeCostCrystals,
    'upgradeCostRp': upgradeCostRp,
    'iconEmoji': iconEmoji,
  };

  factory ConquestMechModule.fromJson(Map<String, dynamic> json) =>
      ConquestMechModule(
        id: json['id'] as String,
        slotName: json['slotName'] as String,
        name: json['name'] as String,
        level: (json['level'] as num?)?.toInt() ?? 1,
        maxLevel: (json['maxLevel'] as num?)?.toInt() ?? 5,
        bonusType: json['bonusType'] as String? ?? 'defense',
        bonusValue: (json['bonusValue'] as num?)?.toDouble() ?? 10.0,
        upgradeCostCrystals:
            (json['upgradeCostCrystals'] as num?)?.toInt() ?? 150,
        upgradeCostRp: (json['upgradeCostRp'] as num?)?.toInt() ?? 50,
        iconEmoji: json['iconEmoji'] as String? ?? '🤖',
      );
}

/// Offline state of the Precursor Titan Mech Arsenal
class ConquestTitanMechState {
  final String name;
  final int powerCoreCharge; // 0 to 100%
  final bool isDeployed;
  final String? deployedSectorId;
  final String? deployedSectorName;
  final String pilotCallsign;
  final List<ConquestMechModule> modules;
  final int totalDeployments;

  const ConquestTitanMechState({
    this.name = 'Předzvěstný Titán MK-IV',
    this.powerCoreCharge = 35,
    this.isDeployed = false,
    this.deployedSectorId,
    this.deployedSectorName,
    this.pilotCallsign = 'Alfa-Pilot',
    this.modules = const [],
    this.totalDeployments = 0,
  });

  bool get isOverdriveReady => powerCoreCharge >= 100;
  double get averageModuleLevel => modules.isEmpty
      ? 1.0
      : modules.fold<int>(0, (sum, m) => sum + m.level) / modules.length;

  ConquestTitanMechState copyWith({
    String? name,
    int? powerCoreCharge,
    bool? isDeployed,
    String? deployedSectorId,
    String? deployedSectorName,
    String? pilotCallsign,
    List<ConquestMechModule>? modules,
    int? totalDeployments,
  }) {
    return ConquestTitanMechState(
      name: name ?? this.name,
      powerCoreCharge: powerCoreCharge ?? this.powerCoreCharge,
      isDeployed: isDeployed ?? this.isDeployed,
      deployedSectorId: deployedSectorId ?? this.deployedSectorId,
      deployedSectorName: deployedSectorName ?? this.deployedSectorName,
      pilotCallsign: pilotCallsign ?? this.pilotCallsign,
      modules: modules ?? this.modules,
      totalDeployments: totalDeployments ?? this.totalDeployments,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'powerCoreCharge': powerCoreCharge,
    'isDeployed': isDeployed,
    'deployedSectorId': deployedSectorId,
    'deployedSectorName': deployedSectorName,
    'pilotCallsign': pilotCallsign,
    'modules': modules.map((m) => m.toJson()).toList(),
    'totalDeployments': totalDeployments,
  };

  factory ConquestTitanMechState.fromJson(Map<String, dynamic> json) =>
      ConquestTitanMechState(
        name: json['name'] as String? ?? 'Předzvěstný Titán MK-IV',
        powerCoreCharge: (json['powerCoreCharge'] as num?)?.toInt() ?? 35,
        isDeployed: json['isDeployed'] as bool? ?? false,
        deployedSectorId: json['deployedSectorId'] as String?,
        deployedSectorName: json['deployedSectorName'] as String?,
        pilotCallsign: json['pilotCallsign'] as String? ?? 'Alfa-Pilot',
        modules: json['modules'] != null
            ? (json['modules'] as List<dynamic>)
                  .map(
                    (e) =>
                        ConquestMechModule.fromJson(e as Map<String, dynamic>),
                  )
                  .toList()
            : const [],
        totalDeployments: (json['totalDeployments'] as num?)?.toInt() ?? 0,
      );
}

/// Unified offline state of the Apex Expansion: Tech Tree, Coliseum & Titan Mech
class ConquestApexExpansionState {
  final ConquestResearchAcademyState academy;
  final ConquestColiseumState coliseum;
  final ConquestTitanMechState mech;

  const ConquestApexExpansionState({
    this.academy = const ConquestResearchAcademyState(),
    this.coliseum = const ConquestColiseumState(),
    this.mech = const ConquestTitanMechState(),
  });

  ConquestApexExpansionState copyWith({
    ConquestResearchAcademyState? academy,
    ConquestColiseumState? coliseum,
    ConquestTitanMechState? mech,
  }) {
    return ConquestApexExpansionState(
      academy: academy ?? this.academy,
      coliseum: coliseum ?? this.coliseum,
      mech: mech ?? this.mech,
    );
  }

  Map<String, dynamic> toJson() => {
    'academy': academy.toJson(),
    'coliseum': coliseum.toJson(),
    'mech': mech.toJson(),
  };

  factory ConquestApexExpansionState.fromJson(Map<String, dynamic> json) =>
      ConquestApexExpansionState(
        academy: json['academy'] != null
            ? ConquestResearchAcademyState.fromJson(
                json['academy'] as Map<String, dynamic>,
              )
            : const ConquestResearchAcademyState(),
        coliseum: json['coliseum'] != null
            ? ConquestColiseumState.fromJson(
                json['coliseum'] as Map<String, dynamic>,
              )
            : const ConquestColiseumState(),
        mech: json['mech'] != null
            ? ConquestTitanMechState.fromJson(
                json['mech'] as Map<String, dynamic>,
              )
            : const ConquestTitanMechState(),
      );
}
