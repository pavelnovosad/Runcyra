import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;

enum SegmentCategory {
  sprint,
  climb,
  flat,
  endurance,
  track;

  String get labelCzech {
    switch (this) {
      case SegmentCategory.sprint:
        return 'Výbušný sprint';
      case SegmentCategory.climb:
        return 'Stoupání (Climb)';
      case SegmentCategory.flat:
        return 'Rovinatý úsek';
      case SegmentCategory.endurance:
        return 'Vytrvalostní segment';
      case SegmentCategory.track:
        return 'Atletický ovál 400m';
    }
  }

  IconData get icon {
    switch (this) {
      case SegmentCategory.sprint:
        return Icons.bolt_rounded;
      case SegmentCategory.climb:
        return Icons.trending_up_rounded;
      case SegmentCategory.flat:
        return Icons.straighten_rounded;
      case SegmentCategory.endurance:
        return Icons.timer_outlined;
      case SegmentCategory.track:
        return Icons.stadium_rounded;
    }
  }

  Color get color {
    switch (this) {
      case SegmentCategory.sprint:
        return const Color(0xFFFF9E00); // Amber
      case SegmentCategory.climb:
        return const Color(0xFFEF4444); // Red
      case SegmentCategory.flat:
        return const Color(0xFF5AC8FA); // Cyan
      case SegmentCategory.endurance:
        return const Color(0xFF38BDF8); // Sky blue
      case SegmentCategory.track:
        return const Color(0xFFBD00FF); // Purple
    }
  }
}

enum GhostPacerType {
  personalRecordPR,
  komLeader,
  customTargetPace,
  virtualRival;

  String get labelCzech {
    switch (this) {
      case GhostPacerType.personalRecordPR:
        return 'Vlastní osobní rekord (PR)';
      case GhostPacerType.komLeader:
        return 'Lídr segmentu (KOM / Rekord trati)';
      case GhostPacerType.customTargetPace:
        return 'Cílové tempo (Pacer)';
      case GhostPacerType.virtualRival:
        return 'Virtuální rival';
    }
  }

  Color get color {
    switch (this) {
      case GhostPacerType.personalRecordPR:
        return const Color(0xFF5AC8FA); // Neon Cyan
      case GhostPacerType.komLeader:
        return const Color(0xFFFFD700); // Gold
      case GhostPacerType.customTargetPace:
        return const Color(0xFF38BDF8); // Blue
      case GhostPacerType.virtualRival:
        return const Color(0xFFFF2A85); // Pink
    }
  }
}

enum SegmentRaceStatus { approaching, racing, completed, abandoned }

class GhostPacerTarget {
  final GhostPacerType type;
  final String displayName;
  final Duration targetTime;
  final double averagePaceMinKm;
  final String athleteName;

  const GhostPacerTarget({
    required this.type,
    required this.displayName,
    required this.targetTime,
    required this.averagePaceMinKm,
    this.athleteName = 'You (PR)',
  });

  double get targetPaceSecondsPerKm => averagePaceMinKm * 60.0;
}

class LiveSegment {
  final String id;
  final String name;
  final String cityDistrict;
  final double distanceMeters;
  final double elevationGainMeters;
  final double averageGradientPercent;
  final SegmentCategory category;
  final ll.LatLng startPoint;
  final ll.LatLng endPoint;
  final List<ll.LatLng> polyline;
  final Duration prTime;
  final Duration komTime;
  final String komAthleteName;
  final bool isStarred;
  final int totalEffortsCount;

  const LiveSegment({
    required this.id,
    required this.name,
    required this.cityDistrict,
    required this.distanceMeters,
    required this.elevationGainMeters,
    required this.averageGradientPercent,
    required this.category,
    required this.startPoint,
    required this.endPoint,
    required this.polyline,
    required this.prTime,
    required this.komTime,
    this.komAthleteName = 'Filip Sasínek',
    this.isStarred = false,
    this.totalEffortsCount = 1420,
  });

  double get prPaceMinKm =>
      (prTime.inSeconds / 60.0) / (distanceMeters / 1000.0);
  double get komPaceMinKm =>
      (komTime.inSeconds / 60.0) / (distanceMeters / 1000.0);

  LiveSegment copyWith({bool? isStarred, Duration? prTime}) {
    return LiveSegment(
      id: id,
      name: name,
      cityDistrict: cityDistrict,
      distanceMeters: distanceMeters,
      elevationGainMeters: elevationGainMeters,
      averageGradientPercent: averageGradientPercent,
      category: category,
      startPoint: startPoint,
      endPoint: endPoint,
      polyline: polyline,
      prTime: prTime ?? this.prTime,
      komTime: komTime,
      komAthleteName: komAthleteName,
      isStarred: isStarred ?? this.isStarred,
      totalEffortsCount: totalEffortsCount,
    );
  }
}

class LiveSegmentDuelState {
  final LiveSegment segment;
  final GhostPacerTarget ghostTarget;
  final SegmentRaceStatus status;
  final double userDistanceCoveredM;
  final double ghostDistanceCoveredM;
  final Duration timeElapsed;
  final double
  leadDeltaSeconds; // Positive = user ahead; Negative = user behind
  final double leadDeltaMeters; // Positive = user ahead; Negative = user behind
  final double currentPaceMinKm;
  final Duration estimatedFinishTime;
  final bool isNewPr;
  final ll.LatLng? currentUserPoint;
  final ll.LatLng? currentGhostPoint;

  const LiveSegmentDuelState({
    required this.segment,
    required this.ghostTarget,
    required this.status,
    required this.userDistanceCoveredM,
    required this.ghostDistanceCoveredM,
    required this.timeElapsed,
    required this.leadDeltaSeconds,
    required this.leadDeltaMeters,
    required this.currentPaceMinKm,
    required this.estimatedFinishTime,
    required this.isNewPr,
    this.currentUserPoint,
    this.currentGhostPoint,
  });

  double get progressRatio =>
      (userDistanceCoveredM / segment.distanceMeters).clamp(0.0, 1.0);

  double get userProgressFraction => progressRatio;

  double get ghostProgressRatio =>
      (ghostDistanceCoveredM / segment.distanceMeters).clamp(0.0, 1.0);

  double get remainingDistanceM =>
      (segment.distanceMeters - userDistanceCoveredM).clamp(
        0.0,
        segment.distanceMeters,
      );

  bool get isUserAhead => leadDeltaSeconds > 0.0;

  bool get isFinished => status == SegmentRaceStatus.completed;
}
