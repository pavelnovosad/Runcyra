// Data models for the Team Challenge system.
//
// [TeamChallenge] represents a cooperative group challenge stored in AWS DynamoDB.
// [ChallengeContribution] represents an individual user's contribution.

class TeamChallenge {
  const TeamChallenge({
    required this.id,
    required this.clubId,
    required this.title,
    this.description,
    required this.targetValue,
    required this.currentValue,
    required this.metric,
    required this.startsAt,
    required this.endsAt,
    this.createdBy,
    required this.createdAt,
    this.contributions = const [],
  });

  final String id;
  final String clubId;
  final String title;
  final String? description;
  final double targetValue;
  final double currentValue;
  final String metric; // 'km', 'sessions', 'xp', 'minutes'
  final DateTime startsAt;
  final DateTime endsAt;
  final String? createdBy;
  final DateTime createdAt;
  final List<ChallengeContribution> contributions;

  /// Progress as a fraction 0.0 – 1.0.
  double get progress =>
      targetValue > 0 ? (currentValue / targetValue).clamp(0.0, 1.0) : 0.0;

  /// Human-readable progress label, e.g. "42.5 / 100.0 km".
  String get progressLabel {
    final current = currentValue.toStringAsFixed(1);
    final target = targetValue.toStringAsFixed(1);
    return '$current / $target $metric';
  }

  /// Whether the challenge is currently active.
  bool get isActive {
    final now = DateTime.now();
    return now.isAfter(startsAt) && now.isBefore(endsAt);
  }

  /// Whether the challenge has been completed.
  bool get isCompleted => currentValue >= targetValue;

  /// Days remaining until the challenge ends.
  int get daysRemaining =>
      endsAt.difference(DateTime.now()).inDays.clamp(0, 999);

  /// Reward label based on challenge metric and target.
  String get rewardLabel {
    if (isCompleted) return '✅ Splněno!';
    return '🏆 ${targetValue.toStringAsFixed(0)} $metric';
  }

  factory TeamChallenge.fromJson(Map<String, dynamic> json) {
    return TeamChallenge(
      id: json['id'] as String,
      clubId: json['club_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      targetValue: (json['target_value'] as num).toDouble(),
      currentValue: (json['current_value'] as num).toDouble(),
      metric: json['metric'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'club_id': clubId,
    'title': title,
    'description': description,
    'target_value': targetValue,
    'current_value': currentValue,
    'metric': metric,
    'starts_at': startsAt.toIso8601String(),
    'ends_at': endsAt.toIso8601String(),
    'created_by': createdBy,
    'created_at': createdAt.toIso8601String(),
  };
}

class ChallengeContribution {
  const ChallengeContribution({
    required this.id,
    required this.challengeId,
    required this.userId,
    required this.displayName,
    required this.value,
    this.sessionId,
    required this.contributedAt,
  });

  final String id;
  final String challengeId;
  final String userId;
  final String displayName;
  final double value;
  final String? sessionId;
  final DateTime contributedAt;

  factory ChallengeContribution.fromJson(Map<String, dynamic> json) {
    return ChallengeContribution(
      id: json['id'] as String,
      challengeId: json['challenge_id'] as String,
      userId: json['user_id'] as String,
      displayName: json['display_name'] as String? ?? 'Athlete',
      value: (json['value'] as num).toDouble(),
      sessionId: json['session_id'] as String?,
      contributedAt: DateTime.parse(json['contributed_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'challenge_id': challengeId,
    'user_id': userId,
    'display_name': displayName,
    'value': value,
    'session_id': sessionId,
    'contributed_at': contributedAt.toIso8601String(),
  };
}
