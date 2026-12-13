class ChatSession {
  final String id;
  final String userId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  ChatSession({
    required this.id,
    required this.userId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    return ChatSession(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };
}

class ChatMessage {
  final String id;
  final String sessionId;
  final String sender; // 'user' or 'coach'
  final String message;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.sessionId,
    required this.sender,
    required this.message,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      sessionId: json['session_id']?.toString() ?? '',
      sender: json['sender']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'session_id': sessionId,
    'sender': sender,
    'message': message,
    'created_at': createdAt.toIso8601String(),
  };
}

class AthleteStoryResponse {
  final String story;
  final int runsCount;
  final double totalDistanceKm;
  final String totalTimeFormatted;
  final int totalTss;
  final double acwr;
  final int avgHeartRate;

  AthleteStoryResponse({
    required this.story,
    required this.runsCount,
    required this.totalDistanceKm,
    required this.totalTimeFormatted,
    required this.totalTss,
    required this.acwr,
    required this.avgHeartRate,
  });

  factory AthleteStoryResponse.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? {};
    return AthleteStoryResponse(
      story: json['story']?.toString() ?? '',
      runsCount: stats['runsCount'] is int ? stats['runsCount'] as int : 0,
      totalDistanceKm: stats['totalDistanceKm'] != null
          ? double.parse(stats['totalDistanceKm'].toString())
          : 0.0,
      totalTimeFormatted: stats['totalTimeFormatted']?.toString() ?? '',
      totalTss: stats['totalTss'] is int ? stats['totalTss'] as int : 0,
      acwr: stats['acwr'] != null
          ? double.parse(stats['acwr'].toString())
          : 0.0,
      avgHeartRate: stats['avgHeartRate'] is int
          ? stats['avgHeartRate'] as int
          : 0,
    );
  }
}
