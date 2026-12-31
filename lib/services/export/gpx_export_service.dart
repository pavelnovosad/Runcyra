import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:share_plus/share_plus.dart';

import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../privacy/privacy_geofence_service.dart';

/// Clean, robust GPX 1.1 exporter for running and athletics activities.
///
/// Features:
/// - Standard Topografix GPX 1.1 format with Garmin TrackPointExtension v1 (`gpxtpx:hr`)
/// - Elevation interpolation and RFC 3339 / ISO 8601 UTC timestamps
/// - Native iOS/Android sharing (AirDrop, Garmin Connect, Strava, Files)
/// - Automatic clipboard fallback for desktop / offline environments
class GpxExportService {
  static const GpxExportService instance = GpxExportService();

  const GpxExportService();

  static const int _isolateRoutePointThreshold = 200;

  /// Generates valid GPX 1.1 XML string from a [TrainingSession].
  /// Applies [PrivacyGeofenceService.maskPolylineForExport] by default.
  String generateGpx(TrainingSession session, {bool applyPrivacyMask = true}) {
    final rawRoute = session.route ?? const <LatLng>[];
    final route = (applyPrivacyMask && rawRoute.isNotEmpty)
        ? PrivacyGeofenceService.instance
              .maskPolylineForExport(
                rawRoute
                    .map((p) => ll.LatLng(p.latitude, p.longitude))
                    .toList(),
              )
              .map((p) => LatLng(latitude: p.latitude, longitude: p.longitude))
              .toList()
        : rawRoute;
    final preserveSegments = route.length == rawRoute.length;
    return _buildGpxXml(
      label: session.resolvedActivityLabel,
      activityTypeName: session.activityType.name,
      startTimeUtc: session.dateTime.toUtc(),
      movingTimeSeconds: session.movingTime.inSeconds,
      durationSecondsRaw: session.duration.inSeconds,
      routeLatLons: [for (final p in route) (p.latitude, p.longitude)],
      elevations: session.elevationBySecond ?? const <double>[],
      heartRates: session.heartRateBySecond ?? const <double>[],
      averageHeartRate: session.averageHeartRate,
      powers: session.powerBySecond ?? const <num>[],
      avgPower: session.avgPower,
      splitCadences: [
        for (final s in session.splitsData?.splits ?? const []) s.cadence,
      ],
      routePointOffsetsSeconds: preserveSegments
          ? (session.routePointOffsetsSeconds ?? const <int>[])
          : const <int>[],
      routeSegmentBreakIndices: preserveSegments
          ? (session.routeSegmentBreakIndices ?? const <int>[])
          : const <int>[],
    );
  }

  Future<({String gpx, Uint8List bytes})> _generateGpxPayloadAsync(
    TrainingSession session, {
    bool applyPrivacyMask = true,
  }) async {
    final rawRoute = session.route ?? const <LatLng>[];
    final activeZones = applyPrivacyMask
        ? [
            for (final z in PrivacyGeofenceService.instance.zones)
              if (z.isEnabled)
                (
                  lat: z.latitude,
                  lon: z.longitude,
                  radiusMeters: z.radiusMeters,
                ),
          ]
        : const <({double lat, double lon, double radiusMeters})>[];

    final args = _GpxBuildArgs(
      label: session.resolvedActivityLabel,
      activityTypeName: session.activityType.name,
      startTimeUtcMillis: session.dateTime.toUtc().millisecondsSinceEpoch,
      movingTimeSeconds: session.movingTime.inSeconds,
      durationSecondsRaw: session.duration.inSeconds,
      lats: [for (final p in rawRoute) p.latitude],
      lons: [for (final p in rawRoute) p.longitude],
      applyPrivacyMask: applyPrivacyMask,
      privacyZones: activeZones,
      elevations: List<double>.from(session.elevationBySecond ?? const []),
      heartRates: List<double>.from(session.heartRateBySecond ?? const []),
      averageHeartRate: session.averageHeartRate,
      powers: List<num>.from(session.powerBySecond ?? const []),
      avgPower: session.avgPower,
      splitCadences: [
        for (final s in session.splitsData?.splits ?? const []) s.cadence,
      ],
      routePointOffsetsSeconds: List<int>.from(
        session.routePointOffsetsSeconds ?? const [],
      ),
      routeSegmentBreakIndices: List<int>.from(
        session.routeSegmentBreakIndices ?? const [],
      ),
    );

    if (rawRoute.length >= _isolateRoutePointThreshold) {
      return compute(_buildGpxPayloadIsolate, args);
    }
    return _buildGpxPayloadIsolate(args);
  }

  static String _buildGpxXml({
    required String label,
    required String activityTypeName,
    required DateTime startTimeUtc,
    required int movingTimeSeconds,
    required int durationSecondsRaw,
    required List<(double, double)> routeLatLons,
    required List<double> elevations,
    required List<double> heartRates,
    required double? averageHeartRate,
    required List<num> powers,
    required int? avgPower,
    required List<double?> splitCadences,
    List<int> routePointOffsetsSeconds = const <int>[],
    List<int> routeSegmentBreakIndices = const <int>[],
  }) {
    final activeDurationSeconds =
        movingTimeSeconds > 0 && movingTimeSeconds <= durationSecondsRaw
        ? movingTimeSeconds
        : durationSecondsRaw;
    final durationSeconds = activeDurationSeconds > 0
        ? activeDurationSeconds
        : (routeLatLons.length * 2);

    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<gpx version="1.1" creator="Cyra Athletics App" '
      'xmlns="http://www.topografix.com/GPX/1/1" '
      'xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
      'xsi:schemaLocation="http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd '
      'http://www.garmin.com/xmlschemas/TrackPointExtension/v1 http://www.garmin.com/xmlschemas/TrackPointExtensionv1.xsd">',
    );

    // Metadata
    buffer.writeln('  <metadata>');
    buffer.writeln('    <name>${_escapeXml(label)}</name>');
    buffer.writeln('    <time>${startTimeUtc.toIso8601String()}</time>');
    buffer.writeln('  </metadata>');

    // Track
    buffer.writeln('  <trk>');
    buffer.writeln('    <name>${_escapeXml(label)}</name>');
    buffer.writeln('    <type>$activityTypeName</type>');
    buffer.writeln('    <trkseg>');

    final pointCount = routeLatLons.length;
    final hasRecordedOffsets =
        routePointOffsetsSeconds.length == pointCount && pointCount > 0;
    final validBreaks = <int>{
      for (final idx in routeSegmentBreakIndices)
        if (idx > 0 && idx < pointCount) idx,
    };

    for (int i = 0; i < pointCount; i++) {
      if (validBreaks.contains(i)) {
        buffer.writeln('    </trkseg>');
        buffer.writeln('    <trkseg>');
      }
      final pt = routeLatLons[i];

      // Use recorded elapsed offset when available; fall back to linear interpolation.
      final pointOffsetSeconds = hasRecordedOffsets
          ? routePointOffsetsSeconds[i]
          : (pointCount > 1
                ? ((i / (pointCount - 1)) * durationSeconds).round()
                : 0);
      final ptTime = startTimeUtc.add(Duration(seconds: pointOffsetSeconds));

      // Elevation
      double? ele;
      if (elevations.isNotEmpty) {
        final eleIdx = ((i / pointCount) * elevations.length).floor().clamp(
          0,
          elevations.length - 1,
        );
        ele = elevations[eleIdx];
      }

      // Heart Rate
      int? hr;
      if (heartRates.isNotEmpty) {
        final hrIdx = ((i / pointCount) * heartRates.length).floor().clamp(
          0,
          heartRates.length - 1,
        );
        hr = heartRates[hrIdx].round();
      } else if (averageHeartRate != null) {
        hr = averageHeartRate.round();
      }

      // Power (watts)
      int? power;
      if (powers.isNotEmpty) {
        final powerIdx = ((i / pointCount) * powers.length).floor().clamp(
          0,
          powers.length - 1,
        );
        power = powers[powerIdx].round();
      } else if (avgPower != null && avgPower > 0) {
        power = avgPower;
      }

      // Cadence (from splits when available)
      int? cadence;
      if (splitCadences.isNotEmpty) {
        final splitIdx = ((i / pointCount) * splitCadences.length)
            .floor()
            .clamp(0, splitCadences.length - 1);
        final splitCad = splitCadences[splitIdx];
        if (splitCad != null && splitCad > 0) {
          cadence = splitCad.round();
        }
      }

      buffer.writeln(
        '      <trkpt lat="${pt.$1.toStringAsFixed(6)}" lon="${pt.$2.toStringAsFixed(6)}">',
      );
      if (ele != null) {
        buffer.writeln('        <ele>${ele.toStringAsFixed(1)}</ele>');
      }
      buffer.writeln('        <time>${ptTime.toIso8601String()}</time>');

      final hasHr = hr != null && hr > 0;
      final hasCad = cadence != null && cadence > 0;
      final hasPower = power != null && power > 0;
      if (hasHr || hasCad || hasPower) {
        buffer.writeln('        <extensions>');
        if (hasPower) {
          buffer.writeln('          <power>$power</power>');
        }
        if (hasHr || hasCad) {
          buffer.writeln('          <gpxtpx:TrackPointExtension>');
          if (hasHr) {
            buffer.writeln('            <gpxtpx:hr>$hr</gpxtpx:hr>');
          }
          if (hasCad) {
            buffer.writeln('            <gpxtpx:cad>$cadence</gpxtpx:cad>');
          }
          buffer.writeln('          </gpxtpx:TrackPointExtension>');
        }
        buffer.writeln('        </extensions>');
      }
      buffer.writeln('      </trkpt>');
    }

    buffer.writeln('    </trkseg>');
    buffer.writeln('  </trk>');
    buffer.writeln('</gpx>');

    return buffer.toString();
  }

  /// Exports and shares the GPX file natively, with a clipboard fallback.
  Future<void> shareGpx(BuildContext context, TrainingSession session) async {
    HapticService.selection();

    if (session.route == null || session.route!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF1E1E22),
            content: Text(
              'Tento trénink neobsahuje GPS trasu (manuální nebo halový běh).',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      }
      return;
    }

    String? generatedGpx;
    try {
      await PrivacyGeofenceService.instance.init();
      final payload = await _generateGpxPayloadAsync(session);
      generatedGpx = payload.gpx;

      final dateStr =
          '${session.dateTime.year}${session.dateTime.month.toString().padLeft(2, '0')}${session.dateTime.day.toString().padLeft(2, '0')}';
      final distStr = '${session.distance.toStringAsFixed(1)}km';
      final filename =
          'cyra_${session.activityType.name}_${dateStr}_$distStr.gpx';

      final xFile = XFile.fromData(
        payload.bytes,
        name: filename,
        mimeType: 'application/gpx+xml',
      );

      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: '${session.resolvedActivityLabel} ($distStr)',
          text:
              'Běžecká GPS trasa z aplikace Cyra (${session.distance.toStringAsFixed(1)} km)',
        ),
      );
    } catch (_) {
      // Fallback: Reuse already-generated GPX XML instead of regenerating it.
      final gpx = generatedGpx ?? generateGpx(session);
      await Clipboard.setData(ClipboardData(text: gpx));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF1E1E22),
            content: Text(
              'GPX soubor byl zkopírován do schránky (připraveno pro Garmin / Strava).',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
    }
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}

class _GpxBuildArgs {
  const _GpxBuildArgs({
    required this.label,
    required this.activityTypeName,
    required this.startTimeUtcMillis,
    required this.movingTimeSeconds,
    required this.durationSecondsRaw,
    required this.lats,
    required this.lons,
    required this.applyPrivacyMask,
    required this.privacyZones,
    required this.elevations,
    required this.heartRates,
    required this.averageHeartRate,
    required this.powers,
    required this.avgPower,
    required this.splitCadences,
    this.routePointOffsetsSeconds = const <int>[],
    this.routeSegmentBreakIndices = const <int>[],
  });

  final String label;
  final String activityTypeName;
  final int startTimeUtcMillis;
  final int movingTimeSeconds;
  final int durationSecondsRaw;
  final List<double> lats;
  final List<double> lons;
  final bool applyPrivacyMask;
  final List<({double lat, double lon, double radiusMeters})> privacyZones;
  final List<double> elevations;
  final List<double> heartRates;
  final double? averageHeartRate;
  final List<num> powers;
  final int? avgPower;
  final List<double?> splitCadences;
  final List<int> routePointOffsetsSeconds;
  final List<int> routeSegmentBreakIndices;
}

({String gpx, Uint8List bytes}) _buildGpxPayloadIsolate(_GpxBuildArgs args) {
  final routeLatLons = (args.applyPrivacyMask && args.lats.isNotEmpty)
      ? PrivacyGeofenceService.maskLatLonsWithZones(
          lats: args.lats,
          lons: args.lons,
          zones: args.privacyZones,
        )
      : [
          for (var i = 0; i < args.lats.length; i++)
            (args.lats[i], args.lons[i]),
        ];
  final preserveSegments = routeLatLons.length == args.lats.length;
  final gpx = GpxExportService._buildGpxXml(
    label: args.label,
    activityTypeName: args.activityTypeName,
    startTimeUtc: DateTime.fromMillisecondsSinceEpoch(
      args.startTimeUtcMillis,
      isUtc: true,
    ),
    movingTimeSeconds: args.movingTimeSeconds,
    durationSecondsRaw: args.durationSecondsRaw,
    routeLatLons: routeLatLons,
    elevations: args.elevations,
    heartRates: args.heartRates,
    averageHeartRate: args.averageHeartRate,
    powers: args.powers,
    avgPower: args.avgPower,
    splitCadences: args.splitCadences,
    routePointOffsetsSeconds: preserveSegments
        ? args.routePointOffsetsSeconds
        : const <int>[],
    routeSegmentBreakIndices: preserveSegments
        ? args.routeSegmentBreakIndices
        : const <int>[],
  );
  return (gpx: gpx, bytes: Uint8List.fromList(utf8.encode(gpx)));
}
