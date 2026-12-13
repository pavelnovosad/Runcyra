import 'package:flutter/material.dart';

import 'challenge.dart';

class ChallengeHubMission {
  const ChallengeHubMission({
    required this.id,
    required this.title,
    required this.category,
    required this.current,
    required this.target,
    required this.progress,
    required this.summary,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String title;
  final ChallengeCategory category;
  final int current;
  final int target;
  final double progress;
  final String summary;
  final Color accent;
  final IconData icon;
}

class ChallengeHubLane {
  const ChallengeHubLane({
    required this.category,
    required this.unlocked,
    required this.total,
    required this.progress,
    required this.momentumLabel,
    required this.nextChallenge,
    required this.accent,
  });

  final ChallengeCategory category;
  final int unlocked;
  final int total;
  final double progress;
  final String momentumLabel;
  final Challenge? nextChallenge;
  final Color accent;
}

class ChallengeForgeCard {
  const ChallengeForgeCard({
    required this.id,
    required this.title,
    required this.focusArea,
    required this.summary,
    required this.windowLabel,
    required this.consistencyRule,
    required this.current,
    required this.target,
    required this.progress,
    required this.participants,
    required this.momentumLabel,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String title;
  final String focusArea;
  final String summary;
  final String windowLabel;
  final String consistencyRule;
  final int current;
  final int target;
  final double progress;
  final int participants;
  final String momentumLabel;
  final Color accent;
  final IconData icon;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'focusArea': focusArea,
      'summary': summary,
      'windowLabel': windowLabel,
      'consistencyRule': consistencyRule,
      'current': current,
      'target': target,
      'progress': progress,
      'participants': participants,
      'momentumLabel': momentumLabel,
      'accent': accent.toARGB32(),
      'icon': icon.codePoint,
      'iconFontFamily': icon.fontFamily,
      'iconFontPackage': icon.fontPackage,
    };
  }

  factory ChallengeForgeCard.fromJson(Map<String, dynamic> json) {
    return ChallengeForgeCard(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      focusArea: json['focusArea']?.toString() ?? 'training_days',
      summary: json['summary']?.toString() ?? '',
      windowLabel: json['windowLabel']?.toString() ?? '7-day sprint',
      consistencyRule: json['consistencyRule']?.toString() ?? '',
      current: (json['current'] as num?)?.round() ?? 0,
      target: (json['target'] as num?)?.round() ?? 1,
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      participants: (json['participants'] as num?)?.round() ?? 1,
      momentumLabel: json['momentumLabel']?.toString() ?? 'Building',
      accent: Color((json['accent'] as num?)?.toInt() ?? 0xFF38BDF8),
      icon: _iconFromCodePoint((json['icon'] as num?)?.toInt()),
    );
  }

  static IconData _iconFromCodePoint(int? codePoint) {
    if (codePoint == Icons.local_fire_department_rounded.codePoint) {
      return Icons.local_fire_department_rounded;
    }
    if (codePoint == Icons.restaurant_rounded.codePoint) {
      return Icons.restaurant_rounded;
    }
    if (codePoint == Icons.water_drop_rounded.codePoint) {
      return Icons.water_drop_rounded;
    }
    if (codePoint == Icons.check_circle_rounded.codePoint) {
      return Icons.check_circle_rounded;
    }
    if (codePoint == Icons.fitness_center_rounded.codePoint) {
      return Icons.fitness_center_rounded;
    }
    if (codePoint == Icons.directions_run_rounded.codePoint) {
      return Icons.directions_run_rounded;
    }
    return Icons.emoji_events_rounded;
  }
}

class SquadBattleCard {
  const SquadBattleCard({
    required this.id,
    required this.title,
    required this.focusArea,
    required this.leftName,
    required this.leftScore,
    required this.rightName,
    required this.rightScore,
    required this.leadLabel,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String id;
  final String title;
  final String focusArea;
  final String leftName;
  final int leftScore;
  final String rightName;
  final int rightScore;
  final String leadLabel;
  final String summary;
  final double progress;
  final Color accent;
}

class ChallengeHubSnapshot {
  const ChallengeHubSnapshot({
    required this.totalUnlocked,
    required this.totalChallenges,
    required this.momentumScore,
    required this.momentumLabel,
    required this.unlockedDensity,
    required this.activeMissions,
    required this.lanes,
    required this.pinnedChallenges,
    required this.nearUnlocks,
    required this.forgeCards,
    required this.squadBattles,
  });

  final int totalUnlocked;
  final int totalChallenges;
  final int momentumScore;
  final String momentumLabel;
  final double unlockedDensity;
  final List<ChallengeHubMission> activeMissions;
  final List<ChallengeHubLane> lanes;
  final List<Challenge> pinnedChallenges;
  final List<Challenge> nearUnlocks;
  final List<ChallengeForgeCard> forgeCards;
  final List<SquadBattleCard> squadBattles;
}
