import 'dart:io';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/export/gpx_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 836 territory handoff & multi-segment GPX (fd564c47)', () {
    test(
      'TrainingSession round-trips routePointOffsetsSeconds and routeSegmentBreakIndices',
      () {
        final session = TrainingSession(
          id: 'b836-roundtrip',
          dateTime: DateTime.utc(2026, 12, 30, 8, 0, 0),
          distance: 5.0,
          duration: const Duration(minutes: 28),
          movingTime: const Duration(minutes: 25),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: [
            LatLng(latitude: 50.08, longitude: 14.43),
            LatLng(latitude: 50.081, longitude: 14.431),
            LatLng(latitude: 50.082, longitude: 14.432),
            LatLng(latitude: 50.083, longitude: 14.433),
          ],
          routePointOffsetsSeconds: const [0, 120, 300, 420],
          routeSegmentBreakIndices: const [2],
        );

        final decoded = TrainingSession.fromJson(session.toJson());
        expect(decoded.routePointOffsetsSeconds, const [0, 120, 300, 420]);
        expect(decoded.routeSegmentBreakIndices, const [2]);

        final cleared = decoded.copyWith(clearRoute: true);
        expect(cleared.route, isNull);
        expect(cleared.routePointOffsetsSeconds, isNull);
        expect(cleared.routeSegmentBreakIndices, isNull);
      },
    );

    test(
      'GpxExportService emits multiple <trkseg> blocks and recorded timestamps for paused runs',
      () {
        final start = DateTime.utc(2026, 12, 30, 8, 0, 0);
        final session = TrainingSession(
          id: 'b836-paused',
          dateTime: start,
          distance: 4.0,
          duration: const Duration(seconds: 420),
          movingTime: const Duration(seconds: 240),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: [
            LatLng(latitude: 50.080, longitude: 14.430),
            LatLng(latitude: 50.081, longitude: 14.431),
            LatLng(latitude: 50.082, longitude: 14.432),
            LatLng(latitude: 50.083, longitude: 14.433),
          ],
          routePointOffsetsSeconds: const [0, 120, 300, 420],
          routeSegmentBreakIndices: const [2],
        );

        final gpx = GpxExportService.instance.generateGpx(
          session,
          applyPrivacyMask: false,
        );
        expect('<trkseg>'.allMatches(gpx).length, 2);
        expect('</trkseg>'.allMatches(gpx).length, 2);
        expect(gpx, contains(start.toIso8601String()));
        expect(
          gpx,
          contains(start.add(const Duration(seconds: 120)).toIso8601String()),
        );
        expect(
          gpx,
          contains(start.add(const Duration(seconds: 300)).toIso8601String()),
        );
        expect(
          gpx,
          contains(start.add(const Duration(seconds: 420)).toIso8601String()),
        );
      },
    );

    test(
      'GpxExportService falls back to single <trkseg> for legacy sessions',
      () {
        final session = TrainingSession(
          id: 'b836-legacy',
          dateTime: DateTime.utc(2026, 12, 30, 8, 0, 0),
          distance: 3.0,
          duration: const Duration(minutes: 15),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 4,
          route: [
            LatLng(latitude: 50.080, longitude: 14.430),
            LatLng(latitude: 50.081, longitude: 14.431),
            LatLng(latitude: 50.082, longitude: 14.432),
          ],
        );

        final gpx = GpxExportService.instance.generateGpx(
          session,
          applyPrivacyMask: false,
        );
        expect('<trkseg>'.allMatches(gpx).length, 1);
        expect('</trkseg>'.allMatches(gpx).length, 1);
      },
    );

    test(
      'ActivityRecordingScreen hands pendingTerritoryCapture to TrainingSessionDetailScreen',
      () {
        final recording = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          recording,
          contains('pendingTerritoryCapture: pendingTerritoryCapture,'),
        );
        expect(
          recording,
          isNot(
            contains("reason: 'activity_recording_territory_capture_error'"),
          ),
        );

        final detail = File(
          'lib/screens/training/training_session_detail_screen.dart',
        ).readAsStringSync();
        expect(
          detail,
          contains(
            'final Future<TerritoryCaptureResult>? pendingTerritoryCapture;',
          ),
        );
        expect(
          detail,
          contains(
            '_attachPendingTerritoryCapture(widget.pendingTerritoryCapture);',
          ),
        );
      },
    );
  });
}
