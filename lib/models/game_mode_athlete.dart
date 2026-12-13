import 'dart:math' as math;

class GameRaceResult {
  final String meetName;
  final String event;
  final int place;
  final String performance;
  final String summary;
  final int prestigeChange;
  final int fansChange;
  final DateTime timestamp;

  const GameRaceResult({
    required this.meetName,
    required this.event,
    required this.place,
    required this.performance,
    required this.summary,
    required this.prestigeChange,
    required this.fansChange,
    required this.timestamp,
  });

  factory GameRaceResult.fromJson(Map<String, dynamic> json) {
    return GameRaceResult(
      meetName: json['meetName'] as String? ?? 'Meet',
      event: json['event'] as String? ?? '100m',
      place: json['place'] as int? ?? 1,
      performance: json['performance'] as String? ?? '--',
      summary: json['summary'] as String? ?? '',
      prestigeChange: json['prestigeChange'] as int? ?? 0,
      fansChange: json['fansChange'] as int? ?? 0,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'meetName': meetName,
      'event': event,
      'place': place,
      'performance': performance,
      'summary': summary,
      'prestigeChange': prestigeChange,
      'fansChange': fansChange,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class GameModeAthlete {
  static const List<String> supportedEvents = <String>[
    '60m',
    '100m',
    '200m',
    '300m',
    '400m',
    '800m',
    '1500m',
    '110m Hurdles',
    '300m Hurdles',
    '3000m Steeplechase',
    'Long Jump',
    'Triple Jump',
    'High Jump',
    'Pole Vault',
    'Shot Put',
    'Discus',
    'Hammer Throw',
    'Javelin',
  ];
  static const List<String> supportedStrategies = <String>[
    'Balanced',
    'Aggressive',
    'Controlled',
  ];
  static const int dailyMeetSimulationLimit = 5;
  static const List<String> supportedResearchTracks = <String>[
    'nutrition',
    'analysis',
    'mindset',
    'conditioning',
  ];

  final String name;
  final String focusEvent;
  final String raceStrategy;
  final int season;
  final int seasonWeek;
  final int speed;
  final int power;
  final int technique;
  final int endurance;
  final int reaction;
  final int mental;
  final int coachLevel;
  final int recoveryLabLevel;
  final int biomechanicsLevel;
  final int energy;
  final int morale;
  final int form;
  final int prestige;
  final int fans;
  final int wins;
  final int podiums;
  final int trainingSessions;
  final int raceCount;
  final String runnerGender;
  final String runnerKitKey;
  final int runnerKitColorValue;
  final String dailyMeetDate;
  final Map<String, int> dailyMeetCountsByEvent;
  final Map<String, int> gearLevels;
  final Map<String, int> researchLevels;
  final List<GameRaceResult> raceHistory;
  final bool isPro;
  final int rnaShards;
  final int glycogenCores;
  final int talentPoints;
  final int actn3Level;
  final int pparLevel;
  final int mct1Level;
  final int aceLevel;
  final int mstnLevel;

  const GameModeAthlete({
    required this.name,
    required this.focusEvent,
    required this.raceStrategy,
    required this.season,
    required this.seasonWeek,
    required this.speed,
    required this.power,
    required this.technique,
    required this.endurance,
    required this.reaction,
    required this.mental,
    required this.coachLevel,
    required this.recoveryLabLevel,
    required this.biomechanicsLevel,
    required this.energy,
    required this.morale,
    required this.form,
    required this.prestige,
    required this.fans,
    required this.wins,
    required this.podiums,
    required this.trainingSessions,
    required this.raceCount,
    required this.runnerGender,
    required this.runnerKitKey,
    required this.runnerKitColorValue,
    required this.dailyMeetDate,
    required this.dailyMeetCountsByEvent,
    required this.gearLevels,
    required this.researchLevels,
    this.raceHistory = const <GameRaceResult>[],
    this.isPro = false,
    this.rnaShards = 12,
    this.glycogenCores = 4,
    this.talentPoints = 16,
    this.actn3Level = 1,
    this.pparLevel = 1,
    this.mct1Level = 1,
    this.aceLevel = 1,
    this.mstnLevel = 1,
  });

  factory GameModeAthlete.defaultFor(String profileName) {
    final cleanName = profileName.trim().isEmpty
        ? 'Athlete'
        : profileName.trim();
    final today = _ymd(DateTime.now());
    return GameModeAthlete(
      name: cleanName == 'Athlete' ? 'Project Velocity' : '$cleanName Academy',
      focusEvent: '100m',
      raceStrategy: 'Balanced',
      season: 1,
      seasonWeek: 1,
      speed: 34,
      power: 32,
      technique: 30,
      endurance: 28,
      reaction: 30,
      mental: 31,
      coachLevel: 0,
      recoveryLabLevel: 0,
      biomechanicsLevel: 0,
      energy: 62,
      morale: 58,
      form: 54,
      prestige: 0,
      fans: 0,
      wins: 0,
      podiums: 0,
      trainingSessions: 0,
      raceCount: 0,
      runnerGender: 'male',
      runnerKitKey: 'aurora',
      runnerKitColorValue: 0xFF2ED6FF,
      dailyMeetDate: today,
      dailyMeetCountsByEvent: const <String, int>{},
      gearLevels: _defaultGearLevels(),
      researchLevels: _defaultResearchLevels(),
      isPro: false,
      rnaShards: 12,
      glycogenCores: 4,
      talentPoints: 16,
      actn3Level: 1,
      pparLevel: 1,
      mct1Level: 1,
      aceLevel: 1,
      mstnLevel: 1,
    );
  }

  factory GameModeAthlete.fromJson(Map<String, dynamic> json) {
    final savedFocusEvent = json['focusEvent'] as String? ?? '100m';
    final savedStrategy = json['raceStrategy'] as String? ?? 'Balanced';
    final today = _ymd(DateTime.now());
    return GameModeAthlete(
      name: json['name'] as String? ?? 'Project Velocity',
      focusEvent: supportedEvents.contains(savedFocusEvent)
          ? savedFocusEvent
          : '100m',
      raceStrategy: supportedStrategies.contains(savedStrategy)
          ? savedStrategy
          : 'Balanced',
      season: json['season'] as int? ?? 1,
      seasonWeek: json['seasonWeek'] as int? ?? 1,
      speed: json['speed'] as int? ?? 34,
      power: json['power'] as int? ?? 32,
      technique: json['technique'] as int? ?? 30,
      endurance: json['endurance'] as int? ?? 28,
      reaction: json['reaction'] as int? ?? 30,
      mental: json['mental'] as int? ?? 31,
      coachLevel: json['coachLevel'] as int? ?? 0,
      recoveryLabLevel: json['recoveryLabLevel'] as int? ?? 0,
      biomechanicsLevel: json['biomechanicsLevel'] as int? ?? 0,
      energy: json['energy'] as int? ?? 62,
      morale: json['morale'] as int? ?? 58,
      form: json['form'] as int? ?? 54,
      prestige: json['prestige'] as int? ?? 0,
      fans: json['fans'] as int? ?? 0,
      wins: json['wins'] as int? ?? 0,
      podiums: json['podiums'] as int? ?? 0,
      trainingSessions: json['trainingSessions'] as int? ?? 0,
      raceCount: json['raceCount'] as int? ?? 0,
      runnerGender: _sanitizeRunnerGender(json['runnerGender'] as String?),
      runnerKitKey: json['runnerKitKey'] as String? ?? 'aurora',
      runnerKitColorValue: json['runnerKitColorValue'] as int? ?? 0xFF2ED6FF,
      dailyMeetDate: json['dailyMeetDate'] as String? ?? today,
      dailyMeetCountsByEvent: _sanitizeDailyMeetCountsByEvent(
        json['dailyMeetCountsByEvent'],
        fallback: _legacyDailyMeetCountsByEvent(
          json['dailyMeetCount'] as int? ?? 0,
          supportedEvents.contains(savedFocusEvent) ? savedFocusEvent : '100m',
        ),
      ),
      gearLevels: _sanitizeLevelMap(
        json['gearLevels'],
        keys: supportedEvents,
        fallback: _defaultGearLevels(),
      ),
      researchLevels: _sanitizeLevelMap(
        json['researchLevels'],
        keys: supportedResearchTracks,
        fallback: _defaultResearchLevels(),
      ),
      raceHistory: _parseRaceHistory(json['raceHistory']),
      isPro: json['isPro'] as bool? ?? false,
      rnaShards: json['rnaShards'] as int? ?? 12,
      glycogenCores: json['glycogenCores'] as int? ?? 4,
      talentPoints: json['talentPoints'] as int? ?? 16,
      actn3Level: json['actn3Level'] as int? ?? 1,
      pparLevel: json['pparLevel'] as int? ?? 1,
      mct1Level: json['mct1Level'] as int? ?? 1,
      aceLevel: json['aceLevel'] as int? ?? 1,
      mstnLevel: json['mstnLevel'] as int? ?? 1,
    ).ensureDailyCounters(DateTime.now());
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'focusEvent': focusEvent,
      'raceStrategy': raceStrategy,
      'season': season,
      'seasonWeek': seasonWeek,
      'speed': speed,
      'power': power,
      'technique': technique,
      'endurance': endurance,
      'reaction': reaction,
      'mental': mental,
      'coachLevel': coachLevel,
      'recoveryLabLevel': recoveryLabLevel,
      'biomechanicsLevel': biomechanicsLevel,
      'energy': energy,
      'morale': morale,
      'form': form,
      'prestige': prestige,
      'fans': fans,
      'wins': wins,
      'podiums': podiums,
      'trainingSessions': trainingSessions,
      'raceCount': raceCount,
      'runnerGender': runnerGender,
      'runnerKitKey': runnerKitKey,
      'runnerKitColorValue': runnerKitColorValue,
      'dailyMeetDate': dailyMeetDate,
      'dailyMeetCount': dailyMeetCount,
      'dailyMeetCountsByEvent': dailyMeetCountsByEvent,
      'gearLevels': gearLevels,
      'researchLevels': researchLevels,
      'raceHistory': raceHistory.map((entry) => entry.toJson()).toList(),
      'isPro': isPro,
      'rnaShards': rnaShards,
      'glycogenCores': glycogenCores,
      'talentPoints': talentPoints,
      'actn3Level': actn3Level,
      'pparLevel': pparLevel,
      'mct1Level': mct1Level,
      'aceLevel': aceLevel,
      'mstnLevel': mstnLevel,
    };
  }

  GameModeAthlete copyWith({
    String? name,
    String? focusEvent,
    String? raceStrategy,
    int? season,
    int? seasonWeek,
    int? speed,
    int? power,
    int? technique,
    int? endurance,
    int? reaction,
    int? mental,
    int? coachLevel,
    int? recoveryLabLevel,
    int? biomechanicsLevel,
    int? energy,
    int? morale,
    int? form,
    int? prestige,
    int? fans,
    int? wins,
    int? podiums,
    int? trainingSessions,
    int? raceCount,
    String? runnerGender,
    String? runnerKitKey,
    int? runnerKitColorValue,
    String? dailyMeetDate,
    Map<String, int>? dailyMeetCountsByEvent,
    Map<String, int>? gearLevels,
    Map<String, int>? researchLevels,
    List<GameRaceResult>? raceHistory,
    bool? isPro,
    int? rnaShards,
    int? glycogenCores,
    int? talentPoints,
    int? actn3Level,
    int? pparLevel,
    int? mct1Level,
    int? aceLevel,
    int? mstnLevel,
  }) {
    return GameModeAthlete(
      name: name ?? this.name,
      focusEvent: focusEvent ?? this.focusEvent,
      raceStrategy: raceStrategy ?? this.raceStrategy,
      season: season ?? this.season,
      seasonWeek: seasonWeek ?? this.seasonWeek,
      speed: speed ?? this.speed,
      power: power ?? this.power,
      technique: technique ?? this.technique,
      endurance: endurance ?? this.endurance,
      reaction: reaction ?? this.reaction,
      mental: mental ?? this.mental,
      coachLevel: coachLevel ?? this.coachLevel,
      recoveryLabLevel: recoveryLabLevel ?? this.recoveryLabLevel,
      biomechanicsLevel: biomechanicsLevel ?? this.biomechanicsLevel,
      energy: energy ?? this.energy,
      morale: morale ?? this.morale,
      form: form ?? this.form,
      prestige: prestige ?? this.prestige,
      fans: fans ?? this.fans,
      wins: wins ?? this.wins,
      podiums: podiums ?? this.podiums,
      trainingSessions: trainingSessions ?? this.trainingSessions,
      raceCount: raceCount ?? this.raceCount,
      runnerGender: runnerGender ?? this.runnerGender,
      runnerKitKey: runnerKitKey ?? this.runnerKitKey,
      runnerKitColorValue: runnerKitColorValue ?? this.runnerKitColorValue,
      dailyMeetDate: dailyMeetDate ?? this.dailyMeetDate,
      dailyMeetCountsByEvent:
          dailyMeetCountsByEvent ?? this.dailyMeetCountsByEvent,
      gearLevels: gearLevels ?? this.gearLevels,
      researchLevels: researchLevels ?? this.researchLevels,
      raceHistory: raceHistory ?? this.raceHistory,
      isPro: isPro ?? this.isPro,
      rnaShards: rnaShards ?? this.rnaShards,
      glycogenCores: glycogenCores ?? this.glycogenCores,
      talentPoints: talentPoints ?? this.talentPoints,
      actn3Level: actn3Level ?? this.actn3Level,
      pparLevel: pparLevel ?? this.pparLevel,
      mct1Level: mct1Level ?? this.mct1Level,
      aceLevel: aceLevel ?? this.aceLevel,
      mstnLevel: mstnLevel ?? this.mstnLevel,
    );
  }

  GameModeAthlete cycleRaceStrategy() {
    final idx = supportedStrategies.indexOf(raceStrategy);
    final nextIdx = idx < 0 ? 0 : (idx + 1) % supportedStrategies.length;
    return copyWith(raceStrategy: supportedStrategies[nextIdx]);
  }

  GameModeAthlete cycleFocusEvent() {
    final idx = supportedEvents.indexOf(focusEvent);
    final nextIdx = idx < 0 ? 0 : (idx + 1) % supportedEvents.length;
    return copyWith(focusEvent: supportedEvents[nextIdx]);
  }

  GameModeAthlete applyWarmupActivation() {
    if (energy < 18) return this;
    return copyWith(
      energy: (energy - 3).clamp(0, 100),
      form: (form + 5).clamp(0, 100),
      morale: (morale + 3).clamp(0, 100),
    );
  }

  GameModeAthlete applyCryoRecoveryBoost() {
    if (energy > 94) return this;
    return copyWith(
      energy: (energy + 6).clamp(0, 100),
      morale: (morale + 2).clamp(0, 100),
    );
  }

  int get overall {
    final raw =
        ((speed + power + technique + endurance + reaction + mental) / 6) +
        (coachLevel * 1.3) +
        (recoveryLabLevel * 0.9) +
        (biomechanicsLevel * 1.2);
    return raw.round();
  }

  int get readiness {
    final conditioning = researchLevel('conditioning');
    final mindset = researchLevel('mindset');
    final raw =
        (energy * 0.34) +
        (form * 0.38) +
        (morale * 0.28) +
        (conditioning * 0.9) +
        (mindset * 0.5);
    return raw.round();
  }

  int get academyLevel {
    final raw = ((coachLevel + recoveryLabLevel + biomechanicsLevel) / 3)
        .ceil();
    return math.max(1, raw);
  }

  String get archetype {
    if (focusEvent == '60m') return 'Explosive Starter';
    if (focusEvent == 'Long Jump') return 'Explosive Jumper';
    if (focusEvent == 'Triple Jump') return 'Triple Specialist';
    if (focusEvent == 'Javelin') return 'Technical Thrower';
    if (focusEvent == 'Discus') return 'Power Technician';
    if (focusEvent == 'Hammer Throw') return 'Rotation Titan';
    if (focusEvent == 'Shot Put') return 'Strength Specialist';
    if (focusEvent == 'High Jump') return 'Elastic Leaper';
    if (focusEvent == 'Pole Vault') return 'Aerial Technician';
    if (focusEvent == '110m Hurdles') return 'Rhythm Sprinter';
    if (focusEvent == '300m Hurdles') return 'Lactate Hurdler';
    if (focusEvent == '300m') return 'Rhythm Sprinter';
    if (focusEvent == '800m') return 'Lactate Specialist';
    if (focusEvent == '1500m') return 'Tactical Grinder';
    if (focusEvent == '200m') return 'Curve Sprinter';
    if (focusEvent == '400m') return 'Speed-Endurance Engine';
    if (speed >= mental && speed >= endurance) return 'Pure Sprinter';
    if (mental >= speed && mental >= power) return 'Championship Racer';
    return 'All-Round Prospect';
  }

  String get academyTier {
    if (overall >= 92) return 'World Class';
    if (overall >= 82) return 'Continental Elite';
    if (overall >= 72) return 'National Finalist';
    if (overall >= 62) return 'Emerging Talent';
    return 'Development Squad';
  }

  int gearLevel(String event) {
    final raw = gearLevels[event];
    if (raw == null) return 0;
    return raw.clamp(0, 10);
  }

  int researchLevel(String key) {
    final raw = researchLevels[key];
    if (raw == null) return 0;
    return raw.clamp(0, 12);
  }

  int statValue(String statKey) {
    switch (statKey) {
      case 'speed':
        return speed;
      case 'power':
        return power;
      case 'technique':
        return technique;
      case 'endurance':
        return endurance;
      case 'reaction':
        return reaction;
      case 'mental':
        return mental;
      default:
        return 0;
    }
  }

  int facilityLevel(String facilityKey) {
    switch (facilityKey) {
      case 'coach':
        return coachLevel;
      case 'recovery':
        return recoveryLabLevel;
      case 'biomechanics':
        return biomechanicsLevel;
      default:
        return 0;
    }
  }

  int statUpgradeCost(String statKey) {
    final value = statValue(statKey);
    final scaledValue = math.max(0, value - 25);

    switch (statKey) {
      case 'speed':
        return 85 + scaledValue * 11;
      case 'power':
        return 80 + scaledValue * 11;
      case 'technique':
        return 78 + scaledValue * 10;
      case 'endurance':
        return 72 + scaledValue * 9;
      case 'reaction':
        return 72 + scaledValue * 9;
      case 'mental':
        return 76 + scaledValue * 9;
      default:
        return 9999;
    }
  }

  int facilityUpgradeCost(String facilityKey) {
    final level = facilityLevel(facilityKey);

    switch (facilityKey) {
      case 'coach':
        return 260 + level * 180;
      case 'recovery':
        return 240 + level * 165;
      case 'biomechanics':
        return 300 + level * 210;
      default:
        return 9999;
    }
  }

  int gearUpgradeCost(String event) {
    final level = gearLevel(event);
    return 140 + level * 160;
  }

  bool canUpgradeGear(String event) => gearLevel(event) < 10;

  GameModeAthlete upgradeGear(String event) {
    if (!supportedEvents.contains(event)) return this;
    if (!canUpgradeGear(event)) return this;
    final updated = Map<String, int>.from(gearLevels);
    updated[event] = gearLevel(event) + 1;
    return copyWith(gearLevels: updated);
  }

  int researchUpgradeCost(String track) {
    final level = researchLevel(track);
    return 180 + level * 210;
  }

  bool canUpgradeResearch(String track) => researchLevel(track) < 12;

  GameModeAthlete upgradeResearch(String track) {
    if (!supportedResearchTracks.contains(track)) return this;
    if (!canUpgradeResearch(track)) return this;
    final updated = Map<String, int>.from(researchLevels);
    updated[track] = researchLevel(track) + 1;
    return copyWith(researchLevels: updated);
  }

  bool canUpgradeStat(String statKey) => statValue(statKey) < 99;

  bool canUpgradeFacility(String facilityKey) =>
      facilityLevel(facilityKey) < 10;

  GameModeAthlete upgradeStat(String statKey) {
    switch (statKey) {
      case 'speed':
        return copyWith(speed: math.min(99, speed + 1));
      case 'power':
        return copyWith(power: math.min(99, power + 1));
      case 'technique':
        return copyWith(technique: math.min(99, technique + 1));
      case 'endurance':
        return copyWith(endurance: math.min(99, endurance + 1));
      case 'reaction':
        return copyWith(reaction: math.min(99, reaction + 1));
      case 'mental':
        return copyWith(mental: math.min(99, mental + 1));
      default:
        return this;
    }
  }

  GameModeAthlete upgradeFacility(String facilityKey) {
    switch (facilityKey) {
      case 'coach':
        return copyWith(coachLevel: math.min(10, coachLevel + 1));
      case 'recovery':
        return copyWith(recoveryLabLevel: math.min(10, recoveryLabLevel + 1));
      case 'biomechanics':
        return copyWith(biomechanicsLevel: math.min(10, biomechanicsLevel + 1));
      default:
        return this;
    }
  }

  GameModeAthlete changeRunnerKit({
    required String key,
    required int colorValue,
  }) {
    return copyWith(runnerKitKey: key, runnerKitColorValue: colorValue);
  }

  GameModeAthlete changeRunnerGender(String gender) {
    return copyWith(runnerGender: _sanitizeRunnerGender(gender));
  }

  GameModeAthlete tune({
    int energyDelta = 0,
    int moraleDelta = 0,
    int formDelta = 0,
    int prestigeDelta = 0,
    int fansDelta = 0,
    int winsDelta = 0,
    int podiumsDelta = 0,
    int trainingSessionsDelta = 0,
    int raceCountDelta = 0,
    int seasonWeekDelta = 0,
    GameRaceResult? raceResult,
  }) {
    final updatedHistory = raceResult == null
        ? raceHistory
        : <GameRaceResult>[raceResult, ...raceHistory].take(8).toList();

    return copyWith(
      energy: _clampVital(energy + energyDelta),
      morale: _clampVital(morale + moraleDelta),
      form: _clampVital(form + formDelta),
      prestige: math.max(0, prestige + prestigeDelta),
      fans: math.max(0, fans + fansDelta),
      wins: math.max(0, wins + winsDelta),
      podiums: math.max(0, podiums + podiumsDelta),
      trainingSessions: math.max(0, trainingSessions + trainingSessionsDelta),
      raceCount: math.max(0, raceCount + raceCountDelta),
      seasonWeek: math.max(1, seasonWeek + seasonWeekDelta),
      raceHistory: updatedHistory,
    );
  }

  double eventScore(String event) {
    final supportBonus =
        (coachLevel * 1.15) +
        (recoveryLabLevel * 0.75) +
        (biomechanicsLevel * 1.05) +
        (prestige * 0.008);
    final gearBonus = gearLevel(event) * 0.9;
    final analysisBonus = researchLevel('analysis') * 0.55;
    final liveBonus = (readiness * 0.08) + (math.sqrt(trainingSessions) * 0.18);

    switch (event) {
      case '60m':
        return (speed * 0.42) +
            (reaction * 0.24) +
            (power * 0.16) +
            (technique * 0.18) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '100m':
        return (speed * 0.35) +
            (reaction * 0.23) +
            (power * 0.22) +
            (technique * 0.20) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '200m':
        return (speed * 0.30) +
            (reaction * 0.16) +
            (power * 0.20) +
            (endurance * 0.16) +
            (technique * 0.18) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '300m':
        return (speed * 0.20) +
            (endurance * 0.32) +
            (mental * 0.20) +
            (technique * 0.18) +
            (reaction * 0.06) +
            (power * 0.04) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '400m':
        return (speed * 0.24) +
            (endurance * 0.31) +
            (mental * 0.20) +
            (technique * 0.25) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '800m':
        return (endurance * 0.34) +
            (speed * 0.16) +
            (mental * 0.24) +
            (technique * 0.14) +
            (reaction * 0.12) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '1500m':
        return (endurance * 0.36) +
            (mental * 0.28) +
            (technique * 0.16) +
            (speed * 0.12) +
            (reaction * 0.08) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '110m Hurdles':
        return (speed * 0.26) +
            (reaction * 0.20) +
            (technique * 0.34) +
            (power * 0.12) +
            (mental * 0.08) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case '300m Hurdles':
        return (speed * 0.22) +
            (endurance * 0.18) +
            (technique * 0.28) +
            (reaction * 0.14) +
            (mental * 0.10) +
            (power * 0.08) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Long Jump':
        return (speed * 0.26) +
            (power * 0.33) +
            (technique * 0.24) +
            (reaction * 0.17) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Triple Jump':
        return (speed * 0.23) +
            (power * 0.26) +
            (technique * 0.26) +
            (reaction * 0.12) +
            (endurance * 0.12) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'High Jump':
        return (power * 0.18) +
            (technique * 0.32) +
            (reaction * 0.18) +
            (speed * 0.16) +
            (mental * 0.16) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Pole Vault':
        return (speed * 0.18) +
            (power * 0.22) +
            (technique * 0.36) +
            (reaction * 0.12) +
            (mental * 0.12) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Shot Put':
        return (power * 0.44) +
            (technique * 0.26) +
            (mental * 0.14) +
            (endurance * 0.06) +
            (reaction * 0.10) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Discus':
        return (power * 0.30) +
            (technique * 0.34) +
            (mental * 0.18) +
            (reaction * 0.10) +
            (endurance * 0.08) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Hammer Throw':
        return (power * 0.40) +
            (technique * 0.24) +
            (mental * 0.14) +
            (endurance * 0.10) +
            (reaction * 0.10) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      case 'Javelin':
        return (power * 0.34) +
            (technique * 0.32) +
            (mental * 0.18) +
            (endurance * 0.16) +
            supportBonus +
            gearBonus +
            analysisBonus +
            liveBonus;
      default:
        return overall.toDouble();
    }
  }

  double projectedMetric(String event) {
    final score = eventScore(event);
    final nutrition = researchLevel('nutrition');
    final mindset = researchLevel('mindset');
    final clutchBonus = (nutrition * 0.02) + (mindset * 0.015);

    switch (event) {
      case '60m':
        return (8.20 - (score * 0.035) + clutchBonus).clamp(6.10, 12.20);
      case '100m':
        return (17.30 - (score * 0.050) + clutchBonus).clamp(9.68, 17.30);
      case '200m':
        return (36.80 - (score * 0.115) + clutchBonus).clamp(19.19, 36.80);
      case '300m':
        return (60.00 - (score * 0.280) + clutchBonus).clamp(30.00, 60.00);
      case '400m':
        return (91.00 - (score * 0.255) + clutchBonus).clamp(43.05, 91.00);
      case '800m':
        return (185.0 - (score * 0.55) + clutchBonus).clamp(101.0, 185.0);
      case '1500m':
        return (430.0 - (score * 1.25) + clutchBonus).clamp(210.0, 430.0);
      case '110m Hurdles':
        return (24.00 - (score * 0.055) + clutchBonus).clamp(12.60, 24.00);
      case '300m Hurdles':
        return (56.00 - (score * 0.26) + clutchBonus).clamp(31.00, 68.00);
      case '3000m Steeplechase':
        return (490.0 - (score * 1.38) + clutchBonus).clamp(300.0, 490.0);
      case 'Long Jump':
        return (3.90 + (score * 0.026) - clutchBonus).clamp(3.90, 8.95);
      case 'Triple Jump':
        return (6.10 + (score * 0.055) - clutchBonus).clamp(5.20, 17.80);
      case 'High Jump':
        return (1.10 + (score * 0.009) - clutchBonus).clamp(1.10, 2.60);
      case 'Pole Vault':
        return (1.60 + (score * 0.012) - clutchBonus).clamp(1.60, 6.40);
      case 'Shot Put':
        return (5.50 + (score * 0.045) - clutchBonus).clamp(5.50, 23.50);
      case 'Discus':
        return (12.0 + (score * 0.16) - clutchBonus).clamp(12.0, 75.0);
      case 'Hammer Throw':
        return (18.0 + (score * 0.70) - clutchBonus).clamp(18.0, 86.0);
      case 'Javelin':
        return (22.00 + (score * 0.34) - clutchBonus).clamp(22.00, 92.00);
      default:
        return score;
    }
  }

  String formatPerformance(String event, double metric) {
    switch (event) {
      case '800m':
      case '1500m':
      case '3000m Steeplechase':
        if (metric >= 60.0) {
          final mins = metric ~/ 60;
          final secs = (metric - mins * 60.0).clamp(0.0, 59.99);
          return '$mins:${secs.toStringAsFixed(2).padLeft(5, '0')}';
        }
        return '${metric.toStringAsFixed(2)} s';
      case '60m':
      case '100m':
      case '200m':
      case '300m':
      case '400m':
      case '110m Hurdles':
      case '300m Hurdles':
        return '${metric.toStringAsFixed(2)} s';
      case 'Long Jump':
      case 'High Jump':
      case 'Pole Vault':
      case 'Triple Jump':
        return '${metric.toStringAsFixed(2)} m';
      case 'Shot Put':
      case 'Discus':
      case 'Hammer Throw':
      case 'Javelin':
        return '${metric.toStringAsFixed(1)} m';
      default:
        return '${metric.toStringAsFixed(0)} pts';
    }
  }

  String projectedPerformance(String event) {
    return formatPerformance(event, projectedMetric(event));
  }

  static int _clampVital(int value) => value.clamp(0, 100).toInt();

  static String _sanitizeRunnerGender(String? gender) {
    return gender == 'female' ? 'female' : 'male';
  }

  int dailyMeetCountFor(String event) {
    return dailyMeetCountsByEvent[event] ?? 0;
  }

  int get dailyMeetCount => dailyMeetCountFor(focusEvent);

  bool dailyMeetLimitReachedFor(String event) {
    if (isPro) return false;
    return dailyMeetCountFor(event) >= dailyMeetSimulationLimit;
  }

  bool get dailyMeetLimitReached => dailyMeetLimitReachedFor(focusEvent);

  GameModeAthlete ensureDailyCounters(DateTime now) {
    final today = _ymd(now);
    if (dailyMeetDate == today) {
      return this;
    }
    return copyWith(
      dailyMeetDate: today,
      dailyMeetCountsByEvent: const <String, int>{},
    );
  }

  GameModeAthlete grantExtraDailyPlays(String event, int count) {
    final updatedCounts = Map<String, int>.from(dailyMeetCountsByEvent);
    final current = updatedCounts[event] ?? 0;
    updatedCounts[event] = math.max(0, current - count);
    return copyWith(dailyMeetCountsByEvent: updatedCounts);
  }

  GameModeAthlete recordMeetSimulation(DateTime now, {String? event}) {
    final normalized = ensureDailyCounters(now);
    final eventKey = event ?? normalized.focusEvent;
    final updatedCounts = Map<String, int>.from(
      normalized.dailyMeetCountsByEvent,
    );
    updatedCounts[eventKey] = math.min(
      dailyMeetSimulationLimit,
      (updatedCounts[eventKey] ?? 0) + 1,
    );
    return normalized.copyWith(
      dailyMeetCountsByEvent: updatedCounts,
      dailyMeetDate: _ymd(now),
    );
  }

  static Map<String, int> _legacyDailyMeetCountsByEvent(
    int legacyCount,
    String focusEvent,
  ) {
    if (legacyCount <= 0) {
      return const <String, int>{};
    }
    return <String, int>{focusEvent: legacyCount};
  }

  static Map<String, int> _sanitizeDailyMeetCountsByEvent(
    Object? raw, {
    required Map<String, int> fallback,
  }) {
    if (raw is! Map) {
      return fallback;
    }

    final sanitized = <String, int>{};
    for (final entry in raw.entries) {
      final key = entry.key.toString();
      if (!supportedEvents.contains(key)) {
        continue;
      }

      final value = entry.value;
      final parsed = value is int ? value : int.tryParse(value.toString()) ?? 0;
      sanitized[key] = parsed.clamp(0, dailyMeetSimulationLimit).toInt();
    }

    return sanitized.isEmpty ? fallback : sanitized;
  }

  Map<String, double> bestMetricByEvent() {
    final best = <String, double>{};

    for (final result in raceHistory) {
      final metric = _parsePerformanceMetric(result.event, result.performance);
      if (metric == null) continue;

      final event = result.event;
      final existing = best[event];
      if (existing == null) {
        best[event] = metric;
        continue;
      }

      final lowerIsBetter = _isTimedEvent(event);
      if (lowerIsBetter) {
        if (metric < existing) best[event] = metric;
      } else {
        if (metric > existing) best[event] = metric;
      }
    }

    return best;
  }

  GameModeAthlete applyRaceOutcome({
    required GameRaceResult result,
    required int placement,
    required int energyDelta,
    required int moraleDelta,
    required int formDelta,
    required int prestigeDelta,
    required int fansDelta,
    DateTime? now,
  }) {
    final withDaily = recordMeetSimulation(
      now ?? result.timestamp,
      event: result.event,
    );
    final nextHistory = <GameRaceResult>[
      result,
      ...raceHistory,
    ].take(50).toList();
    return withDaily.copyWith(
      energy: _clampVital(energy + energyDelta),
      morale: _clampVital(morale + moraleDelta),
      form: _clampVital(form + formDelta),
      prestige: math.max(0, prestige + prestigeDelta),
      fans: math.max(0, fans + fansDelta),
      wins: wins + (placement == 1 ? 1 : 0),
      podiums: podiums + (placement <= 3 ? 1 : 0),
      raceCount: raceCount + 1,
      raceHistory: nextHistory,
    );
  }

  GameModeAthlete applyPhysioRecovery({int musclesReleased = 1}) {
    final count = math.max(1, musclesReleased);
    return copyWith(
      energy: _clampVital(energy + count * 14),
      form: _clampVital(form + count * 3),
      morale: _clampVital(morale + count * 3),
    );
  }

  GameModeAthlete applyHrvSession({double hrvIndex = 65.0}) {
    return copyWith(
      energy: _clampVital(energy + 10),
      morale: _clampVital(morale + 8),
      form: _clampVital(form + 4),
      mental: (mental + (hrvIndex >= 64.0 ? 1 : 0)).clamp(1, 99).toInt(),
    );
  }

  GameModeAthlete applyRhythmDrillSession({
    required int score,
    required int maxCombo,
    bool completed = false,
  }) {
    final reactionGain = (maxCombo >= 15 || completed) ? 1 : 0;
    final techniqueGain = (score >= 600 || completed) ? 1 : 0;
    return copyWith(
      trainingSessions: trainingSessions + 1,
      reaction: (reaction + reactionGain).clamp(1, 99).toInt(),
      technique: (technique + techniqueGain).clamp(1, 99).toInt(),
      morale: _clampVital(morale + (completed ? 10 : 4)),
      energy: _clampVital(energy - 6),
    );
  }

  static bool _isTimedEvent(String event) {
    return event == '60m' ||
        event == '100m' ||
        event == '200m' ||
        event == '300m' ||
        event == '400m' ||
        event == '800m' ||
        event == '1500m' ||
        event == '110m Hurdles' ||
        event == '300m Hurdles' ||
        event == '3000m Steeplechase';
  }

  static double? _parsePerformanceMetric(String event, String performance) {
    final trimmed = performance.trim();
    if (trimmed.isEmpty || trimmed == '--') return null;
    final token = trimmed
        .replaceAll('s', '')
        .replaceAll('m', '')
        .trim()
        .split(' ')
        .first;
    if (token.contains(':')) {
      final parts = token.split(':');
      if (parts.length == 2) {
        final mins = int.tryParse(parts[0]);
        final secs = double.tryParse(parts[1]);
        if (mins != null && secs != null) {
          return mins * 60.0 + secs;
        }
      }
    }
    return double.tryParse(token);
  }

  static Map<String, int> _defaultGearLevels() {
    return {for (final event in supportedEvents) event: 0};
  }

  static Map<String, int> _defaultResearchLevels() {
    return {for (final key in supportedResearchTracks) key: 0};
  }

  static Map<String, int> _sanitizeLevelMap(
    Object? raw, {
    required List<String> keys,
    required Map<String, int> fallback,
  }) {
    if (raw is! Map) return Map<String, int>.from(fallback);
    final sanitized = <String, int>{};
    for (final key in keys) {
      final value = raw[key];
      if (value is int) {
        sanitized[key] = value;
      } else if (value is num) {
        sanitized[key] = value.round();
      } else {
        sanitized[key] = fallback[key] ?? 0;
      }
    }
    return sanitized;
  }

  static String _ymd(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static List<GameRaceResult> _parseRaceHistory(dynamic value) {
    if (value is! List) {
      return const <GameRaceResult>[];
    }

    return value
        .whereType<Map>()
        .map((item) => GameRaceResult.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}
