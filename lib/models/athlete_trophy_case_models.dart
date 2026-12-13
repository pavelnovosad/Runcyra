import '../widgets/effects/spatial_3d_trophy_showcase.dart';

/// Represents a championship trophy, crown, or medal in the athlete's showcase
class AthleteTrophyItem {
  final String id;
  final String title;
  final String subtitle;
  final String eventCategory;
  final String achievementValue; // e.g. "32:45 PB", "KOM Koruna", "1. Místo"
  final TrophyDesign design;
  final TrophyMaterial material;
  final DateTime dateAchieved;
  final bool isUnlocked;
  final int xpReward;
  final String loreDescription;

  const AthleteTrophyItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.eventCategory,
    required this.achievementValue,
    required this.design,
    required this.material,
    required this.dateAchieved,
    this.isUnlocked = true,
    this.xpReward = 500,
    required this.loreDescription,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'eventCategory': eventCategory,
    'achievementValue': achievementValue,
    'design': design.index,
    'material': material.index,
    'dateAchieved': dateAchieved.toIso8601String(),
    'isUnlocked': isUnlocked,
    'xpReward': xpReward,
    'loreDescription': loreDescription,
  };

  factory AthleteTrophyItem.fromJson(Map<String, dynamic> json) {
    return AthleteTrophyItem(
      id: json['id'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      eventCategory: json['eventCategory'] as String,
      achievementValue: json['achievementValue'] as String,
      design: TrophyDesign.values[(json['design'] as num).toInt()],
      material: TrophyMaterial.values[(json['material'] as num).toInt()],
      dateAchieved: DateTime.parse(json['dateAchieved'] as String),
      isUnlocked: json['isUnlocked'] as bool? ?? true,
      xpReward: (json['xpReward'] as num?)?.toInt() ?? 500,
      loreDescription: json['loreDescription'] as String? ?? '',
    );
  }
}

/// Athlete personal records & championship milestones
class AthletePersonalRecords {
  final Duration oneKm;
  final Duration fiveKm;
  final Duration tenKm;
  final Duration halfMarathon;
  final Duration marathon;
  final int vo2Max;
  final int longestStreakDays;
  final double totalKilometersAllTime;

  const AthletePersonalRecords({
    required this.oneKm,
    required this.fiveKm,
    required this.tenKm,
    required this.halfMarathon,
    required this.marathon,
    required this.vo2Max,
    required this.longestStreakDays,
    required this.totalKilometersAllTime,
  });

  String formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// Athlete holographic identity credentials
class AthleteHolographicIdentity {
  final String fullName;
  final String callsign;
  final String divisionTier; // e.g. "APEX DIAMOND", "PRO DIVISION I"
  final String licenseCode; // e.g. "CZE-ATH-2026-X9"
  final int athleteLevel;
  final int totalTrophiesWon;
  final AthletePersonalRecords records;
  final List<AthleteTrophyItem> trophies;

  const AthleteHolographicIdentity({
    required this.fullName,
    required this.callsign,
    required this.divisionTier,
    required this.licenseCode,
    required this.athleteLevel,
    required this.totalTrophiesWon,
    required this.records,
    required this.trophies,
  });
}
