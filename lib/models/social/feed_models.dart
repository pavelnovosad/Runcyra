class FeedActivityEntry {
  final String id;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final String title;
  final String activityType;
  final double distanceKm;
  final Duration duration;
  final int kudosCount;
  final List<String> comments;
  final List<String> likedByUsers; // List of userIds who liked it
  final DateTime timestamp;
  final String? highlightBadge;
  final double? tonnageKg;
  final String? averagePaceLabel;
  final bool isSyncedRemote;

  const FeedActivityEntry({
    required this.id,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    required this.title,
    required this.activityType,
    required this.distanceKm,
    required this.duration,
    required this.kudosCount,
    required this.comments,
    required this.likedByUsers,
    required this.timestamp,
    this.highlightBadge,
    this.tonnageKg,
    this.averagePaceLabel,
    this.isSyncedRemote = false,
  });

  static final RegExp _ipv4HostRegex = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

  static String? sanitizeAvatarUrl(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > 512) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return null;
    if (uri.userInfo.isNotEmpty) return null;
    final host = uri.host.toLowerCase();
    if (host.isEmpty || !host.contains('.')) return null;
    if (host == 'localhost' ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host.endsWith('.localhost') ||
        host.contains(':') ||
        _ipv4HostRegex.hasMatch(host)) {
      return null;
    }
    return uri.toString();
  }

  factory FeedActivityEntry.fromJson(Map<String, dynamic> json) {
    return FeedActivityEntry(
      id: json['id'] as String? ?? '',
      userId: (json['userRef'] ?? json['userId']) as String? ?? '',
      userName: json['userName'] as String? ?? '',
      userAvatarUrl: sanitizeAvatarUrl(json['userAvatarUrl'] as String?),
      title: json['title'] as String? ?? '',
      activityType: json['activityType'] as String? ?? 'running',
      distanceKm: (json['distanceKm'] as num? ?? 0).toDouble(),
      duration: Duration(seconds: json['durationSeconds'] as int? ?? 0),
      kudosCount: json['kudosCount'] as int? ?? 0,
      comments: List<String>.from(json['comments'] as List? ?? []),
      likedByUsers: List<String>.from(json['likedByUsers'] as List? ?? []),
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      highlightBadge: json['highlightBadge'] as String?,
      tonnageKg: (json['tonnageKg'] as num?)?.toDouble(),
      averagePaceLabel: json['averagePaceLabel'] as String?,
      isSyncedRemote: json['isSyncedRemote'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userAvatarUrl': userAvatarUrl,
      'title': title,
      'activityType': activityType,
      'distanceKm': distanceKm,
      'durationSeconds': duration.inSeconds,
      'kudosCount': kudosCount,
      'comments': comments,
      'likedByUsers': likedByUsers,
      'timestamp': timestamp.toIso8601String(),
      if (highlightBadge != null) 'highlightBadge': highlightBadge,
      if (tonnageKg != null) 'tonnageKg': tonnageKg,
      if (averagePaceLabel != null) 'averagePaceLabel': averagePaceLabel,
      'isSyncedRemote': isSyncedRemote,
    };
  }

  FeedActivityEntry copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userAvatarUrl,
    String? title,
    String? activityType,
    double? distanceKm,
    Duration? duration,
    int? kudosCount,
    List<String>? comments,
    List<String>? likedByUsers,
    DateTime? timestamp,
    String? highlightBadge,
    double? tonnageKg,
    String? averagePaceLabel,
    bool? isSyncedRemote,
  }) {
    return FeedActivityEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatarUrl: userAvatarUrl ?? this.userAvatarUrl,
      title: title ?? this.title,
      activityType: activityType ?? this.activityType,
      distanceKm: distanceKm ?? this.distanceKm,
      duration: duration ?? this.duration,
      kudosCount: kudosCount ?? this.kudosCount,
      comments: comments ?? this.comments,
      likedByUsers: likedByUsers ?? this.likedByUsers,
      timestamp: timestamp ?? this.timestamp,
      highlightBadge: highlightBadge ?? this.highlightBadge,
      tonnageKg: tonnageKg ?? this.tonnageKg,
      averagePaceLabel: averagePaceLabel ?? this.averagePaceLabel,
      isSyncedRemote: isSyncedRemote ?? this.isSyncedRemote,
    );
  }
}
