class GameLeaderboardEntry {
  final String userId;
  final int? rank;
  final String displayName;
  final int level;
  final int xp;
  final String regionLabel;
  final String focusEvent;
  final int overall;
  final Map<String, double> bestByEvent;
  final int trend;
  final bool isCurrentUser;
  final String ageGroup; // e.g. '18-29', '30-39', '40-49', '50+'
  final String regionCode; // e.g. 'CZ', 'SK', 'US', 'GB'
  final String performanceTier; // e.g. 'Elite', 'Developing', 'Beginner'

  const GameLeaderboardEntry({
    required this.userId,
    required this.rank,
    required this.displayName,
    required this.level,
    required this.xp,
    required this.regionLabel,
    required this.focusEvent,
    required this.overall,
    required this.bestByEvent,
    required this.trend,
    required this.isCurrentUser,
    this.ageGroup = '30-39',
    this.regionCode = 'CZ',
    this.performanceTier = 'Developing',
  });

  factory GameLeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return GameLeaderboardEntry(
      userId: json['userId'] as String? ?? '',
      rank: json['rank'] as int?,
      displayName: json['displayName'] as String? ?? '',
      level: json['level'] as int? ?? 1,
      xp: json['xp'] as int? ?? 0,
      regionLabel: json['regionLabel'] as String? ?? 'Global',
      focusEvent: json['focusEvent'] as String? ?? '100m',
      overall: json['overall'] as int? ?? 0,
      bestByEvent: _parseBestByEvent(json['bestByEvent']),
      trend: json['trend'] as int? ?? 0,
      isCurrentUser: json['isCurrentUser'] as bool? ?? false,
      ageGroup: json['ageGroup'] as String? ?? '30-39',
      regionCode: json['regionCode'] as String? ?? 'CZ',
      performanceTier: json['performanceTier'] as String? ?? 'Developing',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'rank': rank,
      'displayName': displayName,
      'level': level,
      'xp': xp,
      'regionLabel': regionLabel,
      'focusEvent': focusEvent,
      'overall': overall,
      'bestByEvent': bestByEvent,
      'trend': trend,
      'isCurrentUser': isCurrentUser,
      'ageGroup': ageGroup,
      'regionCode': regionCode,
      'performanceTier': performanceTier,
    };
  }

  GameLeaderboardEntry copyWith({
    String? userId,
    int? rank,
    bool clearRank = false,
    String? displayName,
    int? level,
    int? xp,
    String? regionLabel,
    String? focusEvent,
    int? overall,
    Map<String, double>? bestByEvent,
    int? trend,
    bool? isCurrentUser,
    String? ageGroup,
    String? regionCode,
    String? performanceTier,
  }) {
    return GameLeaderboardEntry(
      userId: userId ?? this.userId,
      rank: clearRank ? null : rank ?? this.rank,
      displayName: displayName ?? this.displayName,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      regionLabel: regionLabel ?? this.regionLabel,
      focusEvent: focusEvent ?? this.focusEvent,
      overall: overall ?? this.overall,
      bestByEvent: bestByEvent ?? this.bestByEvent,
      trend: trend ?? this.trend,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      ageGroup: ageGroup ?? this.ageGroup,
      regionCode: regionCode ?? this.regionCode,
      performanceTier: performanceTier ?? this.performanceTier,
    );
  }

  static Map<String, double> _parseBestByEvent(Object? raw) {
    if (raw is! Map) return const <String, double>{};
    final parsed = <String, double>{};
    raw.forEach((key, value) {
      if (key is! String) return;
      if (value is num) {
        parsed[key] = value.toDouble();
      } else if (value is String) {
        final parsedValue = double.tryParse(value);
        if (parsedValue != null) parsed[key] = parsedValue;
      }
    });
    return parsed;
  }
}

class GameLeaderboardSnapshot {
  final bool hasRemoteData;
  final bool isCached;
  final String status;
  final String seasonLabel;
  final String message;
  final DateTime? lastUpdated;
  final int windowRadius;
  final GameLeaderboardEntry currentUser;
  final List<GameLeaderboardEntry> top200;
  final List<GameLeaderboardEntry> aroundUser;

  const GameLeaderboardSnapshot({
    required this.hasRemoteData,
    required this.isCached,
    required this.status,
    required this.seasonLabel,
    required this.message,
    required this.lastUpdated,
    required this.windowRadius,
    required this.currentUser,
    this.top200 = const <GameLeaderboardEntry>[],
    this.aroundUser = const <GameLeaderboardEntry>[],
  });

  factory GameLeaderboardSnapshot.pending({
    required GameLeaderboardEntry currentUser,
    String message =
        'Multiplayer leaderboard is ready for backend sync, but no live server data has been connected yet.',
  }) {
    return GameLeaderboardSnapshot(
      hasRemoteData: false,
      isCached: false,
      status: 'pending',
      seasonLabel: 'Preseason',
      message: message,
      lastUpdated: null,
      windowRadius: 100,
      currentUser: currentUser,
      aroundUser: <GameLeaderboardEntry>[currentUser],
    );
  }

  factory GameLeaderboardSnapshot.fromJson(Map<String, dynamic> json) {
    return GameLeaderboardSnapshot(
      hasRemoteData: json['hasRemoteData'] as bool? ?? false,
      isCached: json['isCached'] as bool? ?? false,
      status: json['status'] as String? ?? 'pending',
      seasonLabel: json['seasonLabel'] as String? ?? 'Preseason',
      message: json['message'] as String? ?? '',
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'] as String)
          : null,
      windowRadius: json['windowRadius'] as int? ?? 100,
      currentUser: GameLeaderboardEntry.fromJson(
        json['currentUser'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
      top200: _parseEntries(json['top200']),
      aroundUser: _parseEntries(json['aroundUser']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'hasRemoteData': hasRemoteData,
      'isCached': isCached,
      'status': status,
      'seasonLabel': seasonLabel,
      'message': message,
      'lastUpdated': lastUpdated?.toIso8601String(),
      'windowRadius': windowRadius,
      'currentUser': currentUser.toJson(),
      'top200': top200.map((entry) => entry.toJson()).toList(),
      'aroundUser': aroundUser.map((entry) => entry.toJson()).toList(),
    };
  }

  GameLeaderboardSnapshot copyWith({
    bool? hasRemoteData,
    bool? isCached,
    String? status,
    String? seasonLabel,
    String? message,
    DateTime? lastUpdated,
    bool clearLastUpdated = false,
    int? windowRadius,
    GameLeaderboardEntry? currentUser,
    List<GameLeaderboardEntry>? top200,
    List<GameLeaderboardEntry>? aroundUser,
  }) {
    return GameLeaderboardSnapshot(
      hasRemoteData: hasRemoteData ?? this.hasRemoteData,
      isCached: isCached ?? this.isCached,
      status: status ?? this.status,
      seasonLabel: seasonLabel ?? this.seasonLabel,
      message: message ?? this.message,
      lastUpdated: clearLastUpdated ? null : lastUpdated ?? this.lastUpdated,
      windowRadius: windowRadius ?? this.windowRadius,
      currentUser: currentUser ?? this.currentUser,
      top200: top200 ?? this.top200,
      aroundUser: aroundUser ?? this.aroundUser,
    );
  }

  GameLeaderboardEntry? get top200Cutoff {
    if (top200.length < 200) {
      return null;
    }
    return top200[199];
  }

  bool get currentUserIsTop200 {
    final rank = currentUser.rank;
    return rank != null && rank <= 200;
  }

  List<GameLeaderboardEntry> get visibleEntries {
    if (currentUserIsTop200 && top200.isNotEmpty) {
      return top200;
    }
    if (aroundUser.isNotEmpty) {
      return aroundUser;
    }
    return <GameLeaderboardEntry>[currentUser];
  }

  static List<GameLeaderboardEntry> _parseEntries(dynamic raw) {
    if (raw is! List) return const <GameLeaderboardEntry>[];

    return raw
        .whereType<Map>()
        .map(
          (item) =>
              GameLeaderboardEntry.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }
}
