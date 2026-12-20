import 'dart:convert';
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
    final startTime = session.dateTime.toUtc();
    final activeDurationSeconds =
        session.movingTime > Duration.zero &&
            session.movingTime <= session.duration
        ? session.movingTime.inSeconds
        : session.duration.inSeconds;
    final durationSeconds = activeDurationSeconds > 0
        ? activeDurationSeconds
        : (route.length * 2);

    final elevations = session.elevationBySecond ?? const [];
    final heartRates = session.heartRateBySecond ?? const [];
    final powers = session.powerBySecond ?? const [];
    final splits = session.splitsData?.splits ?? const [];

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
    buffer.writeln(
      '    <name>${_escapeXml(session.resolvedActivityLabel)}</name>',
    );
    buffer.writeln('    <time>${startTime.toIso8601String()}</time>');
    buffer.writeln('  </metadata>');

    // Track
    buffer.writeln('  <trk>');
    buffer.writeln(
      '    <name>${_escapeXml(session.resolvedActivityLabel)}</name>',
    );
    buffer.writeln('    <type>${session.activityType.name}</type>');
    buffer.writeln('    <trkseg>');

    final pointCount = route.length;
    for (int i = 0; i < pointCount; i++) {
      final pt = route[i];

      // Interpolate timestamp
      final pointOffsetSeconds = pointCount > 1
          ? ((i / (pointCount - 1)) * durationSeconds).round()
          : 0;
      final ptTime = startTime.add(Duration(seconds: pointOffsetSeconds));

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
      } else if (session.averageHeartRate != null) {
        hr = session.averageHeartRate!.round();
      }

      // Power (watts)
      int? power;
      if (powers.isNotEmpty) {
        final powerIdx = ((i / pointCount) * powers.length).floor().clamp(
          0,
          powers.length - 1,
        );
        power = powers[powerIdx].round();
      } else if (session.avgPower != null && session.avgPower! > 0) {
        power = session.avgPower;
      }

      // Cadence (from splits when available)
      int? cadence;
      if (splits.isNotEmpty) {
        final splitIdx = ((i / pointCount) * splits.length).floor().clamp(
          0,
          splits.length - 1,
        );
        final splitCad = splits[splitIdx].cadence;
        if (splitCad != null && splitCad > 0) {
          cadence = splitCad.round();
        }
      }

      buffer.writeln(
        '      <trkpt lat="${pt.latitude.toStringAsFixed(6)}" lon="${pt.longitude.toStringAsFixed(6)}">',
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

    try {
      await PrivacyGeofenceService.instance.init();
      final gpxString = generateGpx(session);
      final bytes = utf8.encode(gpxString);

      final dateStr =
          '${session.dateTime.year}${session.dateTime.month.toString().padLeft(2, '0')}${session.dateTime.day.toString().padLeft(2, '0')}';
      final distStr = '${session.distance.toStringAsFixed(1)}km';
      final filename =
          'cyra_${session.activityType.name}_${dateStr}_$distStr.gpx';

      final xFile = XFile.fromData(
        bytes,
        name: filename,
        mimeType: 'application/gpx+xml',
      );

      await Share.shareXFiles(
        [xFile],
        subject: '${session.resolvedActivityLabel} ($distStr)',
        text:
            'Běžecká GPS trasa z aplikace Cyra (${session.distance.toStringAsFixed(1)} km)',
      );
    } catch (_) {
      // Fallback: Copy GPX XML to clipboard
      final gpx = generateGpx(session);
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
