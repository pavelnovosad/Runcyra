import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_import_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a GPX track covering [distanceMetres] in [seconds], optionally
/// declaring a sport in `<type>`.
String _gpx({
  required double distanceMetres,
  required int seconds,
  String? declaredType,
  String name = 'Activity',
}) {
  // ~0.000009 degrees of latitude is roughly one metre.
  const metresPerDegree = 111320.0;
  const samples = 60;
  final start = DateTime.utc(2026, 3, 1, 6);
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<gpx version="1.1">')
    ..writeln('<trk>')
    ..writeln('<name>$name</name>');
  if (declaredType != null) {
    buffer.writeln('<type>$declaredType</type>');
  }
  buffer.writeln('<trkseg>');

  for (var i = 0; i <= samples; i++) {
    final metres = distanceMetres * (i / samples);
    final lat = 50.0 + metres / metresPerDegree;
    final time = start.add(Duration(seconds: (seconds * i / samples).round()));
    buffer
      ..writeln('<trkpt lat="${lat.toStringAsFixed(8)}" lon="14.0">')
      ..writeln('<ele>200</ele>')
      ..writeln('<time>${time.toIso8601String()}</time>')
      ..writeln('</trkpt>');
  }

  buffer
    ..writeln('</trkseg>')
    ..writeln('</trk>')
    ..writeln('</gpx>');
  return buffer.toString();
}

String _tcx({required String sport}) {
  final start = DateTime.utc(2026, 3, 1, 6);
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<TrainingCenterDatabase>')
    ..writeln('<Activities>')
    ..writeln('<Activity Sport="$sport">')
    ..writeln('<Id>${start.toIso8601String()}</Id>')
    ..writeln('<Lap StartTime="${start.toIso8601String()}">')
    ..writeln('<Track>');

  for (var i = 0; i <= 60; i++) {
    // 10 km in 30 minutes = 20 km/h, fast enough to trip the old heuristic.
    final metres = 10000 * (i / 60);
    final lat = 50.0 + metres / 111320.0;
    final time = start.add(Duration(seconds: (1800 * i / 60).round()));
    buffer
      ..writeln('<Trackpoint>')
      ..writeln('<Time>${time.toIso8601String()}</Time>')
      ..writeln('<Position>')
      ..writeln('<LatitudeDegrees>${lat.toStringAsFixed(8)}</LatitudeDegrees>')
      ..writeln('<LongitudeDegrees>14.0</LongitudeDegrees>')
      ..writeln('</Position>')
      ..writeln('</Trackpoint>');
  }

  buffer
    ..writeln('</Track>')
    ..writeln('</Lap>')
    ..writeln('</Activity>')
    ..writeln('</Activities>')
    ..writeln('</TrainingCenterDatabase>');
  return buffer.toString();
}

void main() {
  final service = ActivityImportService();

  group('imported activity type', () {
    test('a 12 km/h run is imported as a run, not a ride', () {
      // 10 km in 50 minutes — an ordinary tempo run that the old 8 km/h gate
      // classified as cycling, which sent it down the bike-power PB path.
      final parsed = service.parseGpxContent(
        _gpx(distanceMetres: 10000, seconds: 3000, name: 'Morning session'),
        'session.gpx',
      );

      expect(parsed, isNotNull);
      expect(parsed!.activityType, ActivityType.running);
    });

    test('a 30 km/h effort with no declared sport is still a ride', () {
      final parsed = service.parseGpxContent(
        _gpx(distanceMetres: 30000, seconds: 3600, name: 'Morning session'),
        'session.gpx',
      );

      expect(parsed!.activityType, ActivityType.cycling);
    });

    test('the sport declared in the file wins over the speed heuristic', () {
      // 30 km/h but the file says it is a run (e.g. a downhill or bad GPS).
      final parsed = service.parseGpxContent(
        _gpx(
          distanceMetres: 30000,
          seconds: 3600,
          declaredType: 'running',
          name: 'Session',
        ),
        'session.gpx',
      );

      expect(parsed!.activityType, ActivityType.running);
    });

    test('a declared ride stays a ride even at running speed', () {
      final parsed = service.parseGpxContent(
        _gpx(
          distanceMetres: 8000,
          seconds: 2400,
          declaredType: 'cycling',
          name: 'Session',
        ),
        'session.gpx',
      );

      expect(parsed!.activityType, ActivityType.cycling);
    });

    test('a generic declared sport falls through to the heuristics', () {
      final parsed = service.parseGpxContent(
        _gpx(
          distanceMetres: 10000,
          seconds: 3000,
          declaredType: 'generic',
          name: 'Session',
        ),
        'session.gpx',
      );

      expect(parsed!.activityType, ActivityType.running);
    });

    test('"stride" in the name is not read as "ride"', () {
      final parsed = service.parseGpxContent(
        _gpx(distanceMetres: 10000, seconds: 3000, name: 'Long stride work'),
        'long-stride-work.gpx',
      );

      expect(parsed!.activityType, ActivityType.running);
    });

    test(
      'a real cycling keyword in the filename still classifies as a ride',
      () {
        final parsed = service.parseGpxContent(
          _gpx(distanceMetres: 10000, seconds: 3000, name: 'Easy bike commute'),
          'easy-bike-commute.gpx',
        );

        expect(parsed!.activityType, ActivityType.cycling);
      },
    );

    test('TCX Sport attribute is honoured', () {
      final parsed = service.parseTcxContent(_tcx(sport: 'Running'), 'run.tcx');

      expect(parsed, isNotNull);
      expect(parsed!.activityType, ActivityType.running);
    });

    test('a TCX declared as Biking is a ride', () {
      final parsed = service.parseTcxContent(_tcx(sport: 'Biking'), 'act.tcx');

      expect(parsed!.activityType, ActivityType.cycling);
    });
  });
}
