import 'dart:async';
import '../crash_reporting_service.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/segment_models.dart';

class LiveSegmentService {
  LiveSegmentService._();
  static final LiveSegmentService instance = LiveSegmentService._();

  static const String _starredSegmentsKey = 'starred_segments_catalog';
  static const String _segmentPrPrefix = 'segment_pr_time_';

  List<LiveSegment>? _segmentsCache;

  /// Clears cached starred segments and PR state on sign-out.
  void clearCache() {
    _segmentsCache = null;
  }

  /// Default athletic segments around iconic landmarks
  List<LiveSegment> get defaultSegments => [
    // 1. Stromovka Royal Mile (1609m Flat asphalt)
    const LiveSegment(
      id: 'seg_stromovka_mile',
      name: 'Královská Stromovecká Míle',
      cityDistrict: 'Praha 7 - Stromovka',
      distanceMeters: 1609.34,
      elevationGainMeters: 4.0,
      averageGradientPercent: 0.2,
      category: SegmentCategory.flat,
      startPoint: ll.LatLng(50.1065, 14.4170),
      endPoint: ll.LatLng(50.1085, 14.4360),
      polyline: [
        ll.LatLng(50.1065, 14.4170),
        ll.LatLng(50.1070, 14.4220),
        ll.LatLng(50.1076, 14.4275),
        ll.LatLng(50.1081, 14.4320),
        ll.LatLng(50.1085, 14.4360),
      ],
      prTime: Duration(minutes: 5, seconds: 24),
      komTime: Duration(minutes: 4, seconds: 18),
      komAthleteName: 'Filip Sasínek',
      isStarred: true,
      totalEffortsCount: 3820,
    ),

    // 2. Letná Hill Climb (850m steady uphill)
    const LiveSegment(
      id: 'seg_letna_hill_climb',
      name: 'Letenský Stoupák k Metronomu',
      cityDistrict: 'Praha 7 - Letná',
      distanceMeters: 850.0,
      elevationGainMeters: 48.0,
      averageGradientPercent: 5.6,
      category: SegmentCategory.climb,
      startPoint: ll.LatLng(50.0940, 14.4130),
      endPoint: ll.LatLng(50.0980, 14.4160),
      polyline: [
        ll.LatLng(50.0940, 14.4130),
        ll.LatLng(50.0952, 14.4140),
        ll.LatLng(50.0968, 14.4150),
        ll.LatLng(50.0980, 14.4160),
      ],
      prTime: Duration(minutes: 3, seconds: 12),
      komTime: Duration(minutes: 2, seconds: 38),
      komAthleteName: 'Jan Sýkora',
      isStarred: true,
      totalEffortsCount: 2190,
    ),

    // 3. Strahov Olympic Tartan 400m
    const LiveSegment(
      id: 'seg_strahov_track_400m',
      name: 'Olympijský Ovál Strahov 400m',
      cityDistrict: 'Praha 6 - Strahov',
      distanceMeters: 400.0,
      elevationGainMeters: 0.0,
      averageGradientPercent: 0.0,
      category: SegmentCategory.track,
      startPoint: ll.LatLng(50.0790, 14.3900),
      endPoint: ll.LatLng(50.0790, 14.3900),
      polyline: [
        ll.LatLng(50.0790, 14.3900),
        ll.LatLng(50.0800, 14.3910),
        ll.LatLng(50.0805, 14.3900),
        ll.LatLng(50.0795, 14.3890),
        ll.LatLng(50.0790, 14.3900),
      ],
      prTime: Duration(seconds: 58),
      komTime: Duration(seconds: 46),
      komAthleteName: 'Pavel Maslák',
      isStarred: false,
      totalEffortsCount: 5410,
    ),

    // 4. Podolí Riverside Sprint (1200m flat riverside)
    const LiveSegment(
      id: 'seg_podoli_riverside',
      name: 'Podolský Nábřežní Tah',
      cityDistrict: 'Praha 4 - Podolí',
      distanceMeters: 1200.0,
      elevationGainMeters: 2.0,
      averageGradientPercent: 0.1,
      category: SegmentCategory.flat,
      startPoint: ll.LatLng(50.0550, 14.4180),
      endPoint: ll.LatLng(50.0650, 14.4170),
      polyline: [
        ll.LatLng(50.0550, 14.4180),
        ll.LatLng(50.0580, 14.4178),
        ll.LatLng(50.0610, 14.4175),
        ll.LatLng(50.0650, 14.4170),
      ],
      prTime: Duration(minutes: 3, seconds: 55),
      komTime: Duration(minutes: 3, seconds: 08),
      komAthleteName: 'Jakub Zemaník',
      isStarred: false,
      totalEffortsCount: 4120,
    ),
  ];

  /// Loads segments, merging disk customizations (PRs and starred status)
  Future<List<LiveSegment>> getAllSegments() async {
    if (_segmentsCache != null) return _segmentsCache!;

    final prefs = await SharedPreferences.getInstance();
    final starredJson = prefs.getString(_starredSegmentsKey);
    final starredIds = <String>{};
    if (starredJson != null) {
      try {
        final decoded = jsonDecode(starredJson) as List<dynamic>;
        starredIds.addAll(decoded.map((e) => e.toString()));
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'live_segment_service_error',
          ),
        );
      }
    }

    final merged = defaultSegments.map((segment) {
      final prSeconds = prefs.getInt('$_segmentPrPrefix${segment.id}');
      final isStarred = starredIds.contains(segment.id) || segment.isStarred;
      final prTime = prSeconds != null
          ? Duration(seconds: prSeconds)
          : segment.prTime;

      return segment.copyWith(isStarred: isStarred, prTime: prTime);
    }).toList();

    _segmentsCache = merged;
    return merged;
  }

  /// Toggles star status for a segment
  Future<void> toggleStarred(String segmentId) async {
    final segments = await getAllSegments();
    final index = segments.indexWhere((s) => s.id == segmentId);
    if (index == -1) return;

    final updated = segments[index].copyWith(
      isStarred: !segments[index].isStarred,
    );
    segments[index] = updated;

    final prefs = await SharedPreferences.getInstance();
    final starredIds = segments
        .where((s) => s.isStarred)
        .map((s) => s.id)
        .toList();
    await prefs.setString(_starredSegmentsKey, jsonEncode(starredIds));
  }

  /// Saves a newly achieved PR for a segment
  Future<void> recordNewPr(String segmentId, Duration newPrTime) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_segmentPrPrefix$segmentId', newPrTime.inSeconds);

    final segments = await getAllSegments();
    final index = segments.indexWhere((s) => s.id == segmentId);
    if (index != -1) {
      segments[index] = segments[index].copyWith(prTime: newPrTime);
    }
  }

  /// Checks if the user is approaching any known segment start point
  LiveSegment? detectApproachingSegment({
    required ll.LatLng userPosition,
    required List<LiveSegment> allSegments,
    double proximityThresholdMeters = 60.0,
  }) {
    const distanceCalc = ll.Distance();

    for (final segment in allSegments) {
      final distanceToStart = distanceCalc.as(
        ll.LengthUnit.Meter,
        userPosition,
        segment.startPoint,
      );

      if (distanceToStart <= proximityThresholdMeters) {
        return segment;
      }
    }
    return null;
  }

  /// Creates a target ghost based on selected pacer type
  GhostPacerTarget createGhostTarget({
    required LiveSegment segment,
    required GhostPacerType type,
    double? customPaceMinKm,
  }) {
    switch (type) {
      case GhostPacerType.personalRecordPR:
        return GhostPacerTarget(
          type: type,
          displayName: 'PR Ghost (${_formatDuration(segment.prTime)})',
          targetTime: segment.prTime,
          averagePaceMinKm: segment.prPaceMinKm,
          athleteName: 'Vlastní PR',
        );

      case GhostPacerType.komLeader:
        return GhostPacerTarget(
          type: type,
          displayName: 'KOM Ghost (${_formatDuration(segment.komTime)})',
          targetTime: segment.komTime,
          averagePaceMinKm: segment.komPaceMinKm,
          athleteName: segment.komAthleteName,
        );

      case GhostPacerType.customTargetPace:
        final pace = customPaceMinKm ?? 4.0;
        final targetSec = (segment.distanceMeters / 1000.0) * (pace * 60.0);
        final targetDur = Duration(seconds: targetSec.round());
        return GhostPacerTarget(
          type: type,
          displayName: 'Pacer ${pace.toStringAsFixed(2)}/km',
          targetTime: targetDur,
          averagePaceMinKm: pace,
          athleteName: 'AI Pacer',
        );

      case GhostPacerType.virtualRival:
        // Slightly faster than PR (e.g. 97% of PR time)
        final rivalSec = (segment.prTime.inSeconds * 0.97).round();
        final rivalDur = Duration(seconds: rivalSec);
        final rivalPace = (rivalSec / 60.0) / (segment.distanceMeters / 1000.0);
        return GhostPacerTarget(
          type: type,
          displayName: 'Rival Ghost (${_formatDuration(rivalDur)})',
          targetTime: rivalDur,
          averagePaceMinKm: rivalPace,
          athleteName: 'Virtuální Rival',
        );
    }
  }

  /// Calculates telemetry for live duel along the segment
  LiveSegmentDuelState updateDuelTelemetry({
    required LiveSegment segment,
    required GhostPacerTarget ghostTarget,
    required double userMetersCovered,
    required Duration timeElapsed,
    required double currentSpeedMps,
    ll.LatLng? userLocation,
  }) {
    final totalSegmentMeters = segment.distanceMeters;
    final clampedUserM = userMetersCovered.clamp(0.0, totalSegmentMeters);

    // Ghost progression: linear progression based on target time
    final targetTimeSec = ghostTarget.targetTime.inSeconds.toDouble();
    final ghostSpeedMps = totalSegmentMeters / math.max(1.0, targetTimeSec);
    final ghostMetersCovered = (timeElapsed.inSeconds * ghostSpeedMps).clamp(
      0.0,
      totalSegmentMeters,
    );

    // Lead delta meters
    final leadDeltaMeters = clampedUserM - ghostMetersCovered;

    // Lead delta seconds: difference between ghost's time to reach user's current distance vs elapsed time
    final timeGhostReachesUserDistSec = clampedUserM / ghostSpeedMps;
    final leadDeltaSeconds =
        timeGhostReachesUserDistSec - timeElapsed.inSeconds;

    // Current pace min/km
    final currentPaceMinKm = currentSpeedMps > 0.2
        ? (1000.0 / currentSpeedMps) / 60.0
        : ghostTarget.averagePaceMinKm;

    // Estimated finish time
    final remainingMeters = totalSegmentMeters - clampedUserM;
    final estimatedSecondsRemaining = currentSpeedMps > 0.5
        ? remainingMeters / currentSpeedMps
        : remainingMeters / ghostSpeedMps;
    final estimatedFinishTime = Duration(
      seconds: timeElapsed.inSeconds + estimatedSecondsRemaining.round(),
    );

    // Completion check
    final isCompleted = clampedUserM >= totalSegmentMeters;
    final isNewPr = isCompleted && timeElapsed < segment.prTime;

    final status = isCompleted
        ? SegmentRaceStatus.completed
        : SegmentRaceStatus.racing;

    // Interpolate points along polyline
    final ghostPoint = _interpolatePointOnPolyline(
      segment.polyline,
      ghostMetersCovered / totalSegmentMeters,
    );

    return LiveSegmentDuelState(
      segment: segment,
      ghostTarget: ghostTarget,
      status: status,
      userDistanceCoveredM: clampedUserM,
      ghostDistanceCoveredM: ghostMetersCovered,
      timeElapsed: timeElapsed,
      leadDeltaSeconds: leadDeltaSeconds,
      leadDeltaMeters: leadDeltaMeters,
      currentPaceMinKm: currentPaceMinKm,
      estimatedFinishTime: estimatedFinishTime,
      isNewPr: isNewPr,
      currentUserPoint: userLocation ?? segment.startPoint,
      currentGhostPoint: ghostPoint,
    );
  }

  ll.LatLng _interpolatePointOnPolyline(
    List<ll.LatLng> points,
    double progressRatio,
  ) {
    if (points.isEmpty) return const ll.LatLng(50.08, 14.42);
    if (points.length == 1 || progressRatio <= 0.0) return points.first;
    if (progressRatio >= 1.0) return points.last;

    final totalSegments = points.length - 1;
    final scaled = progressRatio * totalSegments;
    final index = scaled.floor().clamp(0, totalSegments - 1);
    final fraction = scaled - index;

    final p1 = points[index];
    final p2 = points[index + 1];

    final lat = p1.latitude + (p2.latitude - p1.latitude) * fraction;
    final lng = p1.longitude + (p2.longitude - p1.longitude) * fraction;

    return ll.LatLng(lat, lng);
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes;
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
