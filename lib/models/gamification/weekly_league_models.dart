import 'package:flutter/material.dart';

/// The 5 tiers of the Runcyra Weekly Cohort League system.
enum LeagueTier {
  bronze,
  silver,
  gold,
  tartan,
  diamond;

  String get displayName {
    switch (this) {
      case LeagueTier.bronze:
        return 'Bronzová liga';
      case LeagueTier.silver:
        return 'Stříbrná liga';
      case LeagueTier.gold:
        return 'Zlatá liga';
      case LeagueTier.tartan:
        return 'Tartanová liga';
      case LeagueTier.diamond:
        return 'Diamantová liga (Elite)';
    }
  }

  String get shortName {
    switch (this) {
      case LeagueTier.bronze:
        return 'Bronz';
      case LeagueTier.silver:
        return 'Stříbro';
      case LeagueTier.gold:
        return 'Zlato';
      case LeagueTier.tartan:
        return 'Tartan';
      case LeagueTier.diamond:
        return 'Diamant';
    }
  }

  Color get color {
    switch (this) {
      case LeagueTier.bronze:
        return const Color(0xFFCD7F32);
      case LeagueTier.silver:
        return const Color(0xFFD1D5DB);
      case LeagueTier.gold:
        return const Color(0xFFFFD700);
      case LeagueTier.tartan:
        return const Color(0xFFFF5722); // Authentic red tartan track
      case LeagueTier.diamond:
        return const Color(0xFF5AC8FA); // Electric cyan crystal
    }
  }

  IconData get icon {
    switch (this) {
      case LeagueTier.bronze:
        return Icons.shield_outlined;
      case LeagueTier.silver:
        return Icons.military_tech_outlined;
      case LeagueTier.gold:
        return Icons.workspace_premium_rounded;
      case LeagueTier.tartan:
        return Icons.local_fire_department_rounded;
      case LeagueTier.diamond:
        return Icons.diamond_rounded;
    }
  }

  /// XP reward granted when user finishes in Top 5 (promotion zone).
  int get promotionXpBonus {
    switch (this) {
      case LeagueTier.bronze:
        return 50;
      case LeagueTier.silver:
        return 75;
      case LeagueTier.gold:
        return 100;
      case LeagueTier.tartan:
        return 150;
      case LeagueTier.diamond:
        return 250;
    }
  }

  LeagueTier? get nextTier {
    final nextIdx = index + 1;
    if (nextIdx < LeagueTier.values.length) {
      return LeagueTier.values[nextIdx];
    }
    return null;
  }

  LeagueTier? get previousTier {
    final prevIdx = index - 1;
    if (prevIdx >= 0) {
      return LeagueTier.values[prevIdx];
    }
    return null;
  }
}

/// The status zone of a runner in the weekly 30-athlete cohort.
enum LeagueZone {
  promotion, // Top 5: Ranks 1 - 5
  safe, // Ranks 6 - 25
  relegation; // Bottom 5: Ranks 26 - 30

  Color get color {
    switch (this) {
      case LeagueZone.promotion:
        return const Color(0xFF30D158); // Apple emerald green
      case LeagueZone.safe:
        return const Color(0xFF8E8E93); // Apple muted neutral
      case LeagueZone.relegation:
        return const Color(0xFFFF453A); // Apple coral red
    }
  }

  String get label {
    switch (this) {
      case LeagueZone.promotion:
        return 'Postupová zóna';
      case LeagueZone.safe:
        return 'Udržení v lize';
      case LeagueZone.relegation:
        return 'Sestupová zóna';
    }
  }
}

/// A participant within the 30-member weekly cohort.
class LeagueParticipant {
  final String id;
  final String name;
  final String? avatarUrl;
  final int weeklyPoints; // XP gathered this week
  final int rank; // 1 to 30
  final bool isCurrentUser;
  final double weeklyKm;
  final String? paceSnippet;
  final int workoutsCount;
  final int streakDays;

  const LeagueParticipant({
    required this.id,
    required this.name,
    this.avatarUrl,
    required this.weeklyPoints,
    required this.rank,
    this.isCurrentUser = false,
    this.weeklyKm = 0.0,
    this.paceSnippet,
    this.workoutsCount = 0,
    this.streakDays = 0,
  });

  LeagueZone get zone {
    if (rank <= 5) return LeagueZone.promotion;
    if (rank >= 26) return LeagueZone.relegation;
    return LeagueZone.safe;
  }

  LeagueParticipant copyWith({
    String? id,
    String? name,
    String? avatarUrl,
    int? weeklyPoints,
    int? rank,
    bool? isCurrentUser,
    double? weeklyKm,
    String? paceSnippet,
    int? workoutsCount,
    int? streakDays,
  }) {
    return LeagueParticipant(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      weeklyPoints: weeklyPoints ?? this.weeklyPoints,
      rank: rank ?? this.rank,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      weeklyKm: weeklyKm ?? this.weeklyKm,
      paceSnippet: paceSnippet ?? this.paceSnippet,
      workoutsCount: workoutsCount ?? this.workoutsCount,
      streakDays: streakDays ?? this.streakDays,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'avatarUrl': avatarUrl,
    'weeklyPoints': weeklyPoints,
    'rank': rank,
    'isCurrentUser': isCurrentUser,
    'weeklyKm': weeklyKm,
    'paceSnippet': paceSnippet,
    'workoutsCount': workoutsCount,
    'streakDays': streakDays,
  };

  factory LeagueParticipant.fromJson(Map<String, dynamic> json) {
    return LeagueParticipant(
      id: json['id'] as String,
      name: json['name'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      weeklyPoints: json['weeklyPoints'] as int? ?? 0,
      rank: json['rank'] as int? ?? 1,
      isCurrentUser: json['isCurrentUser'] as bool? ?? false,
      weeklyKm: (json['weeklyKm'] as num?)?.toDouble() ?? 0.0,
      paceSnippet: json['paceSnippet'] as String?,
      workoutsCount: json['workoutsCount'] as int? ?? 0,
      streakDays: json['streakDays'] as int? ?? 0,
    );
  }
}

/// A closed 30-member weekly league cohort running from Monday 00:01 to Sunday 23:59.
class LeagueCohort {
  static const int cohortSize = 30;
  static const int promotionCutoff = 5;
  static const int relegationCutoff = 26;

  final String id;
  final LeagueTier tier;
  final DateTime weekStartDate; // Monday 00:00:00
  final DateTime weekEndDate; // Sunday 23:59:59
  final List<LeagueParticipant> participants; // Exactly 30 runners

  const LeagueCohort({
    required this.id,
    required this.tier,
    required this.weekStartDate,
    required this.weekEndDate,
    required this.participants,
  });

  /// The current logged-in user in this cohort.
  LeagueParticipant? get currentUser {
    try {
      return participants.firstWhere((p) => p.isCurrentUser);
    } catch (_) {
      return null;
    }
  }

  /// Calculates remaining duration until Sunday 23:59:59.
  Duration get timeRemaining {
    final now = DateTime.now();
    if (now.isAfter(weekEndDate)) return Duration.zero;
    return weekEndDate.difference(now);
  }

  /// Formatted Czech countdown string (e.g. "4 hod 12 min" or "2 dny 5 hod").
  String get formattedTimeRemaining {
    final rem = timeRemaining;
    if (rem == Duration.zero) return 'Liga skončila';
    if (rem.inDays > 0) {
      final hours = rem.inHours % 24;
      return '${rem.inDays} d $hours hod';
    }
    final mins = rem.inMinutes % 60;
    return '${rem.inHours} hod $mins min';
  }

  /// Gap in XP needed to reach next tier / escape relegation / reach promotion.
  int get pointsToPromotion {
    final user = currentUser;
    if (user == null || user.rank <= 5) return 0;
    if (participants.length < 5) return 0;
    final fifthPoints = participants[4].weeklyPoints;
    return (fifthPoints - user.weeklyPoints + 1).clamp(0, 9999);
  }

  /// Safe buffer points above relegation.
  int get pointsAboveRelegation {
    final user = currentUser;
    if (user == null || user.rank >= 26) return 0;
    if (participants.length < 26) return 0;
    final twentySixthPoints = participants[25].weeklyPoints;
    return (user.weeklyPoints - twentySixthPoints).clamp(0, 9999);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'tier': tier.index,
    'weekStartDate': weekStartDate.toIso8601String(),
    'weekEndDate': weekEndDate.toIso8601String(),
    'participants': participants.map((p) => p.toJson()).toList(),
  };

  factory LeagueCohort.fromJson(Map<String, dynamic> json) {
    return LeagueCohort(
      id: json['id'] as String,
      tier:
          LeagueTier.values[(json['tier'] as int? ?? 0).clamp(
            0,
            LeagueTier.values.length - 1,
          )],
      weekStartDate: DateTime.parse(json['weekStartDate'] as String),
      weekEndDate: DateTime.parse(json['weekEndDate'] as String),
      participants: (json['participants'] as List<dynamic>? ?? [])
          .map((p) => LeagueParticipant.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }
}
