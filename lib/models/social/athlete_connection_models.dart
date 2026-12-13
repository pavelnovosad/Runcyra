import 'package:flutter/foundation.dart';

/// Connection status between two athletes.
enum AthleteConnectionStatus {
  pending('Čeká na schválení'),
  accepted('Sleduji ✓'),
  blocked('Blokováno');

  final String label;
  const AthleteConnectionStatus(this.label);

  static AthleteConnectionStatus fromString(String? value) {
    if (value == null) return AthleteConnectionStatus.accepted;
    return AthleteConnectionStatus.values.firstWhere(
      (e) => e.name == value || e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => AthleteConnectionStatus.accepted,
    );
  }
}

/// A connection record between requester and target athlete.
@immutable
class AthleteConnection {
  final String id;
  final String requesterId;
  final String targetId;
  final AthleteConnectionStatus status;
  final bool canViewLiveTraining;
  final DateTime createdAt;

  const AthleteConnection({
    required this.id,
    required this.requesterId,
    required this.targetId,
    this.status = AthleteConnectionStatus.accepted,
    this.canViewLiveTraining = true,
    required this.createdAt,
  });

  AthleteConnection copyWith({
    String? id,
    String? requesterId,
    String? targetId,
    AthleteConnectionStatus? status,
    bool? canViewLiveTraining,
    DateTime? createdAt,
  }) {
    return AthleteConnection(
      id: id ?? this.id,
      requesterId: requesterId ?? this.requesterId,
      targetId: targetId ?? this.targetId,
      status: status ?? this.status,
      canViewLiveTraining: canViewLiveTraining ?? this.canViewLiveTraining,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'requester_id': requesterId,
    'target_id': targetId,
    'status': status.name,
    'can_view_live_training': canViewLiveTraining,
    'created_at': createdAt.toIso8601String(),
  };

  factory AthleteConnection.fromJson(Map<String, dynamic> json) {
    return AthleteConnection(
      id: json['id'] as String? ?? '',
      requesterId: json['requester_id'] as String? ?? '',
      targetId: json['target_id'] as String? ?? '',
      status: AthleteConnectionStatus.fromString(json['status'] as String?),
      canViewLiveTraining: json['can_view_live_training'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Lightweight profile representation for athlete discovery, search and connection management.
@immutable
class AthleteProfileSummary {
  final String userId;
  final String name;
  final String handle;
  final String? club;
  final String? avatarUrl;
  final bool isPrivate;
  final AthleteConnectionStatus? connectionStatus;
  final bool canViewLiveTraining;
  final String? connectionId;
  final bool isFollower;

  const AthleteProfileSummary({
    required this.userId,
    required this.name,
    required this.handle,
    this.club,
    this.avatarUrl,
    this.isPrivate = false,
    this.connectionStatus,
    this.canViewLiveTraining = true,
    this.connectionId,
    this.isFollower = false,
  });

  bool get isFollowing => connectionStatus == AthleteConnectionStatus.accepted;
  bool get isPending => connectionStatus == AthleteConnectionStatus.pending;

  AthleteProfileSummary copyWith({
    String? userId,
    String? name,
    String? handle,
    String? club,
    String? avatarUrl,
    bool? isPrivate,
    AthleteConnectionStatus? connectionStatus,
    bool resetConnectionStatus = false,
    bool? canViewLiveTraining,
    String? connectionId,
    bool resetConnectionId = false,
    bool? isFollower,
  }) {
    return AthleteProfileSummary(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      handle: handle ?? this.handle,
      club: club ?? this.club,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isPrivate: isPrivate ?? this.isPrivate,
      connectionStatus: resetConnectionStatus
          ? null
          : (connectionStatus ?? this.connectionStatus),
      canViewLiveTraining: canViewLiveTraining ?? this.canViewLiveTraining,
      connectionId: resetConnectionId
          ? null
          : (connectionId ?? this.connectionId),
      isFollower: isFollower ?? this.isFollower,
    );
  }

  AthleteProfileSummary withoutConnection() {
    return copyWith(
      resetConnectionStatus: true,
      resetConnectionId: true,
      canViewLiveTraining: true,
      isFollower: false,
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'handle': handle,
    'club': club,
    'avatarUrl': avatarUrl,
    'isPrivate': isPrivate,
    'connectionStatus': connectionStatus?.name,
    'canViewLiveTraining': canViewLiveTraining,
    'connectionId': connectionId,
    'isFollower': isFollower,
  };

  factory AthleteProfileSummary.fromJson(Map<String, dynamic> json) {
    return AthleteProfileSummary(
      userId: json['userId'] as String? ?? '',
      name: json['name'] as String? ?? 'Běžec',
      handle: json['handle'] as String? ?? '@bezec',
      club: json['club'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      isPrivate: json['isPrivate'] as bool? ?? false,
      connectionStatus: json['connectionStatus'] != null
          ? AthleteConnectionStatus.fromString(
              json['connectionStatus'] as String,
            )
          : null,
      canViewLiveTraining: json['canViewLiveTraining'] as bool? ?? true,
      connectionId: json['connectionId'] as String?,
      isFollower: json['isFollower'] as bool? ?? false,
    );
  }
}
