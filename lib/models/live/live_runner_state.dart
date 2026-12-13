import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Privacy setting for real-time live run broadcasting.
enum LiveSharingPrivacy {
  off('Vypnuto', 'Živé vysílání je vypnuto. Nikdo nevidí vaši polohu.'),
  coachOnly(
    'Jen trenér',
    'Polohu a telemetrii vidí pouze váš certifikovaný trenér.',
  ),
  friends(
    'Přátelé',
    'Všichni vaši schválení přátelé v Runcyra vás mohou sledovat.',
  );

  final String label;
  final String description;
  const LiveSharingPrivacy(this.label, this.description);

  static LiveSharingPrivacy fromString(String? value) {
    if (value == null) return LiveSharingPrivacy.friends;
    return LiveSharingPrivacy.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => LiveSharingPrivacy.friends,
    );
  }
}

/// Types of live cheers sent by spectators.
enum LiveCheerType {
  clap('👏', 'Tlesknout', 'Potlesk'),
  fire('🔥', 'Plyn!', 'Plný plyn'),
  lightning('⚡', 'Finišuj!', 'Bleskový finiš');

  final String emoji;
  final String buttonLabel;
  final String title;
  const LiveCheerType(this.emoji, this.buttonLabel, this.title);

  static LiveCheerType fromString(String? value) {
    if (value == null) return LiveCheerType.clap;
    return LiveCheerType.values.firstWhere(
      (e) => e.name == value || e.emoji == value,
      orElse: () => LiveCheerType.clap,
    );
  }
}

/// A real-time cheer sent to an active runner.
class LiveCheerEvent {
  final String id;
  final LiveCheerType type;
  final String senderId;
  final String senderName;
  final String recipientId;
  final DateTime timestamp;
  final String? message;

  const LiveCheerEvent({
    required this.id,
    required this.type,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.timestamp,
    this.message,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'senderId': senderId,
    'senderName': senderName,
    'recipientId': recipientId,
    'timestamp': timestamp.toIso8601String(),
    if (message != null) 'message': message,
  };

  factory LiveCheerEvent.fromJson(Map<String, dynamic> json) {
    return LiveCheerEvent(
      id:
          json['id'] as String? ??
          'cheer_${DateTime.now().millisecondsSinceEpoch}',
      type: LiveCheerType.fromString(json['type'] as String?),
      senderId: json['senderId'] as String? ?? '',
      senderName: json['senderName'] as String? ?? 'Přítel',
      recipientId: json['recipientId'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      message: json['message'] as String?,
    );
  }
}

/// Summary of a step in a structured workout plan.
class LiveWorkoutStepSummary {
  final String id;
  final String name;
  final String shortLabel;
  final bool isWork;
  final double? targetDistanceMeters;
  final int? targetDurationSeconds;
  final String? targetPace;

  const LiveWorkoutStepSummary({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.isWork,
    this.targetDistanceMeters,
    this.targetDurationSeconds,
    this.targetPace,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'shortLabel': shortLabel,
    'isWork': isWork,
    'targetDistanceMeters': targetDistanceMeters,
    'targetDurationSeconds': targetDurationSeconds,
    'targetPace': targetPace,
  };

  factory LiveWorkoutStepSummary.fromJson(Map<String, dynamic> json) {
    return LiveWorkoutStepSummary(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Krok',
      shortLabel:
          json['shortLabel'] as String? ?? json['name'] as String? ?? 'Krok',
      isWork: json['isWork'] as bool? ?? false,
      targetDistanceMeters: (json['targetDistanceMeters'] as num?)?.toDouble(),
      targetDurationSeconds: (json['targetDurationSeconds'] as num?)?.toInt(),
      targetPace: json['targetPace'] as String?,
    );
  }
}

/// A breadcrumb coordinate on the runner's route.
class LiveRoutePoint {
  final double latitude;
  final double longitude;
  final bool isFastInterval;
  final double? paceSecondsPerKm;
  final int? heartRate;
  final DateTime timestamp;

  const LiveRoutePoint({
    required this.latitude,
    required this.longitude,
    this.isFastInterval = false,
    this.paceSecondsPerKm,
    this.heartRate,
    required this.timestamp,
  });

  LatLng get toLatLng => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'isFastInterval': isFastInterval,
    'pace': paceSecondsPerKm,
    'hr': heartRate,
    't': timestamp.toIso8601String(),
  };

  factory LiveRoutePoint.fromJson(Map<String, dynamic> json) {
    return LiveRoutePoint(
      latitude: (json['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['lng'] as num?)?.toDouble() ?? 0.0,
      isFastInterval: json['isFastInterval'] as bool? ?? false,
      paceSecondsPerKm: (json['pace'] as num?)?.toDouble(),
      heartRate: (json['hr'] as num?)?.toInt(),
      timestamp: json['t'] != null
          ? DateTime.tryParse(json['t'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Real-time state packet broadcast every 5–8 seconds by an active runner.
@immutable
class LiveRunnerState {
  final String userId;
  final String userName;
  final String? avatarUrl;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double bearing; // Degrees (0–360)
  final double speedKmh;
  final double paceSecondsPerKm; // e.g. 232 s/km = 3:52/km
  final int? heartRate;
  final int? cadence;
  final String currentStepName; // e.g. "4. úsek 6×1km"
  final int currentStepIndex; // 0-based
  final int totalSteps;
  final double? stepRemainingMeters; // e.g. 420.0
  final int? stepRemainingSeconds;
  final double totalDistanceMeters;
  final int elapsedSeconds;
  final int batteryLevel; // 0..100
  final bool isFastInterval;
  final String workoutName;
  final List<LiveWorkoutStepSummary> planSteps;
  final List<LiveRoutePoint> recentBreadcrumbs;
  final DateTime timestamp;
  final bool isInPrivacyZone;
  final String? privacyZoneMessage;

  const LiveRunnerState({
    required this.userId,
    required this.userName,
    this.avatarUrl,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.bearing = 0.0,
    this.speedKmh = 0.0,
    required this.paceSecondsPerKm,
    this.heartRate,
    this.cadence,
    required this.currentStepName,
    this.currentStepIndex = 0,
    this.totalSteps = 1,
    this.stepRemainingMeters,
    this.stepRemainingSeconds,
    this.totalDistanceMeters = 0.0,
    this.elapsedSeconds = 0,
    this.batteryLevel = 100,
    this.isFastInterval = false,
    this.workoutName = 'Volný běh',
    this.planSteps = const [],
    this.recentBreadcrumbs = const [],
    required this.timestamp,
    this.isInPrivacyZone = false,
    this.privacyZoneMessage,
  });

  LatLng get currentPosition => LatLng(latitude, longitude);

  /// Tabular formatted pace e.g. "3:52"
  String get formattedPace {
    if (paceSecondsPerKm <= 0 ||
        paceSecondsPerKm.isInfinite ||
        paceSecondsPerKm.isNaN) {
      return '--:--';
    }
    final totalSecs = paceSecondsPerKm.round();
    final mins = totalSecs ~/ 60;
    final secs = totalSecs % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  /// Formatted total distance e.g. "3.58" km
  String get formattedDistanceKm {
    final km = totalDistanceMeters / 1000.0;
    return km.toStringAsFixed(2);
  }

  /// Formatted elapsed time e.g. "24:18" or "1:04:12"
  String get formattedElapsed {
    final hours = elapsedSeconds ~/ 3600;
    final mins = (elapsedSeconds % 3600) ~/ 60;
    final secs = elapsedSeconds % 60;
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  /// Step remaining summary e.g. "zbývá 420m" or "zbývá 1:15"
  String get formattedStepRemaining {
    if (stepRemainingMeters != null && stepRemainingMeters! > 0) {
      if (stepRemainingMeters! >= 1000) {
        return 'zbývá ${(stepRemainingMeters! / 1000).toStringAsFixed(2)} km';
      }
      return 'zbývá ${stepRemainingMeters!.round()} m';
    }
    if (stepRemainingSeconds != null && stepRemainingSeconds! > 0) {
      final m = stepRemainingSeconds! ~/ 60;
      final s = stepRemainingSeconds! % 60;
      return 'zbývá $m:${s.toString().padLeft(2, '0')}';
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'userName': userName,
    'avatarUrl': avatarUrl,
    'lat': latitude,
    'lng': longitude,
    'altitude': altitude,
    'bearing': bearing,
    'speedKmh': speedKmh,
    'pace': paceSecondsPerKm,
    'hr': heartRate,
    'cadence': cadence,
    'currentStepName': currentStepName,
    'currentStepIndex': currentStepIndex,
    'totalSteps': totalSteps,
    'stepRemainingMeters': stepRemainingMeters,
    'stepRemainingSeconds': stepRemainingSeconds,
    'totalDistanceMeters': totalDistanceMeters,
    'elapsedSeconds': elapsedSeconds,
    'batteryLevel': batteryLevel,
    'isFastInterval': isFastInterval,
    'workoutName': workoutName,
    'planSteps': planSteps.map((s) => s.toJson()).toList(),
    'breadcrumbs': recentBreadcrumbs.map((b) => b.toJson()).toList(),
    'timestamp': timestamp.toIso8601String(),
    'isInPrivacyZone': isInPrivacyZone,
    if (privacyZoneMessage != null) 'privacyZoneMessage': privacyZoneMessage,
  };

  factory LiveRunnerState.fromJson(Map<String, dynamic> json) {
    return LiveRunnerState(
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? 'Běžec',
      avatarUrl: json['avatarUrl'] as String?,
      latitude: (json['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['lng'] as num?)?.toDouble() ?? 0.0,
      altitude: (json['altitude'] as num?)?.toDouble(),
      bearing: (json['bearing'] as num?)?.toDouble() ?? 0.0,
      speedKmh: (json['speedKmh'] as num?)?.toDouble() ?? 0.0,
      paceSecondsPerKm: (json['pace'] as num?)?.toDouble() ?? 0.0,
      heartRate: (json['hr'] as num?)?.toInt(),
      cadence: (json['cadence'] as num?)?.toInt(),
      currentStepName: json['currentStepName'] as String? ?? 'Běh',
      currentStepIndex: (json['currentStepIndex'] as num?)?.toInt() ?? 0,
      totalSteps: (json['totalSteps'] as num?)?.toInt() ?? 1,
      stepRemainingMeters: (json['stepRemainingMeters'] as num?)?.toDouble(),
      stepRemainingSeconds: (json['stepRemainingSeconds'] as num?)?.toInt(),
      totalDistanceMeters:
          (json['totalDistanceMeters'] as num?)?.toDouble() ?? 0.0,
      elapsedSeconds: (json['elapsedSeconds'] as num?)?.toInt() ?? 0,
      batteryLevel: (json['batteryLevel'] as num?)?.toInt() ?? 100,
      isFastInterval: json['isFastInterval'] as bool? ?? false,
      workoutName: json['workoutName'] as String? ?? 'Trénink',
      planSteps: (json['planSteps'] as List<dynamic>? ?? const [])
          .map(
            (s) => LiveWorkoutStepSummary.fromJson(s as Map<String, dynamic>),
          )
          .toList(),
      recentBreadcrumbs: (json['breadcrumbs'] as List<dynamic>? ?? const [])
          .map((b) => LiveRoutePoint.fromJson(b as Map<String, dynamic>))
          .toList(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      isInPrivacyZone: json['isInPrivacyZone'] as bool? ?? false,
      privacyZoneMessage: json['privacyZoneMessage'] as String?,
    );
  }

  LiveRunnerState copyWith({
    String? userId,
    String? userName,
    String? avatarUrl,
    double? latitude,
    double? longitude,
    double? altitude,
    double? bearing,
    double? speedKmh,
    double? paceSecondsPerKm,
    int? heartRate,
    int? cadence,
    String? currentStepName,
    int? currentStepIndex,
    int? totalSteps,
    double? stepRemainingMeters,
    int? stepRemainingSeconds,
    double? totalDistanceMeters,
    int? elapsedSeconds,
    int? batteryLevel,
    bool? isFastInterval,
    String? workoutName,
    List<LiveWorkoutStepSummary>? planSteps,
    List<LiveRoutePoint>? recentBreadcrumbs,
    DateTime? timestamp,
    bool? isInPrivacyZone,
    String? privacyZoneMessage,
  }) {
    return LiveRunnerState(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      bearing: bearing ?? this.bearing,
      speedKmh: speedKmh ?? this.speedKmh,
      paceSecondsPerKm: paceSecondsPerKm ?? this.paceSecondsPerKm,
      heartRate: heartRate ?? this.heartRate,
      cadence: cadence ?? this.cadence,
      currentStepName: currentStepName ?? this.currentStepName,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      totalSteps: totalSteps ?? this.totalSteps,
      stepRemainingMeters: stepRemainingMeters ?? this.stepRemainingMeters,
      stepRemainingSeconds: stepRemainingSeconds ?? this.stepRemainingSeconds,
      totalDistanceMeters: totalDistanceMeters ?? this.totalDistanceMeters,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isFastInterval: isFastInterval ?? this.isFastInterval,
      workoutName: workoutName ?? this.workoutName,
      planSteps: planSteps ?? this.planSteps,
      recentBreadcrumbs: recentBreadcrumbs ?? this.recentBreadcrumbs,
      timestamp: timestamp ?? this.timestamp,
      isInPrivacyZone: isInPrivacyZone ?? this.isInPrivacyZone,
      privacyZoneMessage: privacyZoneMessage ?? this.privacyZoneMessage,
    );
  }
}

/// Compact card summary of an active runner retrieved via Presence.
@immutable
class LiveRunnerSummary {
  final String userId;
  final String userName;
  final String? avatarUrl;
  final String paceFormatted;
  final String planPhase;
  final DateTime startedAt;
  final int? heartRate;
  final bool isFastInterval;
  final double latitude;
  final double longitude;

  const LiveRunnerSummary({
    required this.userId,
    required this.userName,
    this.avatarUrl,
    required this.paceFormatted,
    required this.planPhase,
    required this.startedAt,
    this.heartRate,
    this.isFastInterval = false,
    this.latitude = 0.0,
    this.longitude = 0.0,
  });

  LatLng get location => LatLng(latitude, longitude);

  bool get isDemo => userId.startsWith('demo_');

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'userName': userName,
    'avatarUrl': avatarUrl,
    'paceFormatted': paceFormatted,
    'planPhase': planPhase,
    'startedAt': startedAt.toIso8601String(),
    'heartRate': heartRate,
    'isFastInterval': isFastInterval,
    'lat': latitude,
    'lng': longitude,
  };

  factory LiveRunnerSummary.fromJson(Map<String, dynamic> json) {
    return LiveRunnerSummary(
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? 'Běžec',
      avatarUrl: json['avatarUrl'] as String?,
      paceFormatted: json['paceFormatted'] as String? ?? '4:00/km',
      planPhase: json['planPhase'] as String? ?? 'Trénink',
      startedAt: json['startedAt'] != null
          ? DateTime.tryParse(json['startedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      heartRate: (json['heartRate'] as num?)?.toInt(),
      isFastInterval: json['isFastInterval'] as bool? ?? false,
      latitude: (json['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
