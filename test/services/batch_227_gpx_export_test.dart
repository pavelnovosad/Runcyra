import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/export/gpx_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GPX export emits hr, cadence, power, and uses movingTime span', () {
    final start = DateTime.utc(2026, 6, 1, 7, 0, 0);
    final session = TrainingSession(
      id: 'gpx_1',
      dateTime: start,
      distance: 2.0,
      duration: const Duration(minutes: 15),
      movingTime: const Duration(minutes: 10),
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      activityType: ActivityType.running,
      activityTypeLabel: 'Tempo & Hills <Morning>',
      route: [
        LatLng(latitude: 50.08, longitude: 14.43),
        LatLng(latitude: 50.09, longitude: 14.44),
      ],
      heartRateBySecond: [152, 164],
      powerBySecond: [280, 310],
      elevationBySecond: [210.5, 224.0],
      splitsData: SplitsData(
        unit: SplitUnit.km,
        totalDistance: 2.0,
        totalTime: const Duration(minutes: 15),
        totalActiveTime: const Duration(minutes: 10),
        splits: const [
          Split(
            number: 1,
            time: Duration(minutes: 5),
            distance: 1.0,
            cadence: 176,
          ),
          Split(
            number: 2,
            time: Duration(minutes: 5),
            distance: 1.0,
            cadence: 182,
          ),
        ],
      ),
    );

    final gpx = GpxExportService.instance.generateGpx(
      session,
      applyPrivacyMask: false,
    );

    expect(gpx, contains('Tempo &amp; Hills &lt;Morning&gt;'));
    expect(gpx, contains('<gpxtpx:hr>152</gpxtpx:hr>'));
    expect(gpx, contains('<gpxtpx:hr>164</gpxtpx:hr>'));
    expect(gpx, contains('<gpxtpx:cad>176</gpxtpx:cad>'));
    expect(gpx, contains('<gpxtpx:cad>182</gpxtpx:cad>'));
    expect(gpx, contains('<power>280</power>'));
    expect(gpx, contains('<power>310</power>'));
    // Second trackpoint should be at start + 10m (movingTime), not +15m.
    expect(
      gpx,
      contains(start.add(const Duration(minutes: 10)).toIso8601String()),
    );
  });
}
