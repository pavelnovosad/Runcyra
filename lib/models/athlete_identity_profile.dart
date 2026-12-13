import 'dart:convert';

class AthleteIdentityProfile {
  static const int currentVersion = 2;

  const AthleteIdentityProfile({
    required this.athleteName,
    required this.primaryGoal,
    required this.primaryFocus,
    required this.experienceLevel,
    required this.athleteType,
    required this.seasonTarget,
    required this.weeklyCadence,
    required this.socialMode,
    required this.createdAt,
    this.version = currentVersion,
  });

  final int version;
  final String athleteName;
  final String primaryGoal;
  final String primaryFocus;
  final String experienceLevel;
  final String athleteType;
  final String seasonTarget;
  final String weeklyCadence;
  final String socialMode;
  final DateTime createdAt;

  factory AthleteIdentityProfile.defaults({String athleteName = 'Athlete'}) {
    return AthleteIdentityProfile(
      athleteName: athleteName.trim().isEmpty ? 'Athlete' : athleteName.trim(),
      primaryGoal: 'Build consistency',
      primaryFocus: 'Running',
      experienceLevel: 'Building',
      athleteType: 'All-round builder',
      seasonTarget: 'Stay healthy all season',
      weeklyCadence: '4 days / week',
      socialMode: 'Private focus',
      createdAt: DateTime.now(),
    );
  }

  factory AthleteIdentityProfile.fromLegacy({
    String? athleteName,
    String? primaryGoal,
    String? primaryFocus,
    String? weeklyCadence,
  }) {
    final focus = primaryFocus ?? 'Running';
    return AthleteIdentityProfile(
      athleteName: athleteName?.trim().isNotEmpty == true
          ? athleteName!.trim()
          : 'Athlete',
      primaryGoal: primaryGoal ?? 'Build consistency',
      primaryFocus: focus,
      experienceLevel: 'Building',
      athleteType: focus == 'Recovery first'
          ? 'Comeback athlete'
          : focus == 'Athletics'
          ? 'Explosive sprinter'
          : focus == 'Hybrid training'
          ? 'All-round builder'
          : 'Durable engine',
      seasonTarget: primaryGoal == 'Prepare for racing'
          ? 'Peak for a target race'
          : primaryGoal == 'Chase performance'
          ? 'Set a breakthrough PB'
          : primaryGoal == 'Return after a break'
          ? 'Rebuild without setbacks'
          : 'Stay healthy all season',
      weeklyCadence: weeklyCadence ?? '4 days / week',
      socialMode: 'Private focus',
      createdAt: DateTime.now(),
    );
  }

  factory AthleteIdentityProfile.fromJson(Map<String, dynamic> json) {
    return AthleteIdentityProfile(
      version: json['version'] as int? ?? 1,
      athleteName: json['athleteName'] as String? ?? 'Athlete',
      primaryGoal: json['primaryGoal'] as String? ?? 'Build consistency',
      primaryFocus: json['primaryFocus'] as String? ?? 'Running',
      experienceLevel: json['experienceLevel'] as String? ?? 'Building',
      athleteType: json['athleteType'] as String? ?? 'All-round builder',
      seasonTarget:
          json['seasonTarget'] as String? ?? 'Stay healthy all season',
      weeklyCadence: json['weeklyCadence'] as String? ?? '4 days / week',
      socialMode: json['socialMode'] as String? ?? 'Private focus',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }

  AthleteIdentityProfile copyWith({
    String? athleteName,
    String? primaryGoal,
    String? primaryFocus,
    String? experienceLevel,
    String? athleteType,
    String? seasonTarget,
    String? weeklyCadence,
    String? socialMode,
    DateTime? createdAt,
  }) {
    return AthleteIdentityProfile(
      version: version,
      athleteName: athleteName ?? this.athleteName,
      primaryGoal: primaryGoal ?? this.primaryGoal,
      primaryFocus: primaryFocus ?? this.primaryFocus,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      athleteType: athleteType ?? this.athleteType,
      seasonTarget: seasonTarget ?? this.seasonTarget,
      weeklyCadence: weeklyCadence ?? this.weeklyCadence,
      socialMode: socialMode ?? this.socialMode,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  int get cadenceSessionsPerWeek {
    if (weeklyCadence.startsWith('2')) return 2;
    if (weeklyCadence.startsWith('4')) return 4;
    if (weeklyCadence.startsWith('6')) return 6;
    return 4;
  }

  bool get isRaceDriven =>
      primaryGoal == 'Prepare for racing' ||
      seasonTarget == 'Peak for a target race' ||
      seasonTarget == 'Set a breakthrough PB';

  String get focusEvent {
    switch (athleteType) {
      case 'Explosive sprinter':
        return '100m';
      case 'Durable engine':
        return primaryFocus == 'Running' ? '5K' : '1500m';
      case 'Comeback athlete':
        return '10K';
      default:
        return primaryFocus == 'Athletics' ? 'Long Jump' : '1500m';
    }
  }

  String get dailyIdentityLine {
    return '$athleteType | $seasonTarget';
  }

  String get recoveryBias {
    if (primaryGoal == 'Return after a break' ||
        athleteType == 'Comeback athlete') {
      return 'Protect recovery windows first';
    }
    if (isRaceDriven) {
      return 'Protect freshness for the next key effort';
    }
    return 'Keep the stack stable enough to repeat tomorrow';
  }

  String get socialTrigger {
    switch (socialMode) {
      case 'Rival pressure':
        return 'Rivals create urgency.';
      case 'Team battle':
        return 'Team standings create return pressure.';
      case 'Shareable wins':
        return 'Shareable cards keep momentum visible.';
      default:
        return 'A quiet private streak still needs one visible win.';
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': version,
      'athleteName': athleteName,
      'primaryGoal': primaryGoal,
      'primaryFocus': primaryFocus,
      'experienceLevel': experienceLevel,
      'athleteType': athleteType,
      'seasonTarget': seasonTarget,
      'weeklyCadence': weeklyCadence,
      'socialMode': socialMode,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  String encode() => jsonEncode(toJson());

  static AthleteIdentityProfile decode(String raw) {
    return AthleteIdentityProfile.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}
