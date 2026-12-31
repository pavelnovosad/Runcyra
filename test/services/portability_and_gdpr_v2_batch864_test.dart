import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/export/bulk_activity_export_service.dart';
import 'package:athletics_app/services/privacy/local_backup_restore_service.dart';
import 'package:athletics_app/services/training/activity_import_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BulkActivityExportService builds safe CSV and valid GPX ZIP', () {
    final session = TrainingSession(
      id: 'run_1',
      dateTime: DateTime.utc(2026, 4, 15, 7, 30),
      distance: 10.5,
      duration: const Duration(minutes: 50),
      movingTime: const Duration(minutes: 49),
      activityType: ActivityType.running,
      activityTypeLabel: '=SUM(1,2) Morning Run',
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
      notes: 'Felt "great", windy',
      route: [
        LatLng(latitude: 50.08, longitude: 14.43),
        LatLng(latitude: 50.09, longitude: 14.44),
      ],
    );

    final csv = BulkActivityExportService.instance.buildCsv([session]);
    expect(csv, contains('id,date_utc,title'));
    expect(csv, contains("'=SUM(1,2) Morning Run"));
    expect(csv, contains('"Felt ""great"", windy"'));

    final zipBytes = BulkActivityExportService.instance.buildGpxZipBytes([
      session,
    ], applyPrivacyMask: false);
    final archive = ZipDecoder().decodeBytes(zipBytes);
    expect(archive.files.length, 1);
    final gpxText = utf8.decode(archive.files.first.content as List<int>);
    expect(gpxText, contains('<gpx'));
    expect(gpxText, contains('50.08'));
  });

  test(
    'ActivityImportService safely extracts ZIP and .gz, rejecting traversal',
    () {
      const gpx = '''<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1"><trk><name>Park</name><trkseg>
<trkpt lat="50.0" lon="14.4"><time>2026-04-01T08:00:00Z</time></trkpt>
<trkpt lat="50.01" lon="14.4"><time>2026-04-01T08:06:00Z</time></trkpt>
</trkseg></trk></gpx>''';
      final gpxBytes = utf8.encode(gpx);
      final gzBytes = GZipEncoder().encode(gpxBytes);

      final archive = Archive()
        ..addFile(ArchiveFile('activities/run1.gpx', gpxBytes.length, gpxBytes))
        ..addFile(
          ArchiveFile('activities/run2.gpx.gz', gzBytes.length, gzBytes),
        )
        ..addFile(ArchiveFile('../evil.gpx', gpxBytes.length, gpxBytes))
        ..addFile(ArchiveFile('/abs/evil2.gpx', gpxBytes.length, gpxBytes))
        ..addFile(ArchiveFile('notes.txt', 2, [65, 66]));

      final zipBytes = ZipEncoder().encode(archive);
      final extracted = ActivityImportService.extractSupportedArchiveEntries(
        zipBytes,
      );
      expect(extracted.map((e) => e.fileName).toList(), [
        'run1.gpx',
        'run2.gpx',
      ]);
      expect(extracted.every((e) => e.extension == 'gpx'), isTrue);
    },
  );

  test('ActivityImportService rejects oversized ZIP entries gracefully', () {
    final huge = List<int>.filled(64, 65);
    final archive = Archive()
      ..addFile(ArchiveFile('big.gpx', huge.length, huge));
    final zipBytes = ZipEncoder().encode(archive);
    expect(
      () => ActivityImportService.extractSupportedArchiveEntries(
        zipBytes,
        maxEntryBytes: 32,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('LocalBackupRestoreService parses both v1 and v2 GDPR JSON exports', () {
    final service = LocalBackupRestoreService();
    final v1 = jsonEncode({
      'exportDate': '2026-04-01T12:00:00Z',
      'consents': {'analytics': false},
      'trainingSessions': [],
      'nutritionMeals': [],
      'nutritionGoals': [],
    });
    final v2 = jsonEncode({
      'schemaVersion': 2,
      'exportDate': '2026-04-15T12:00:00Z',
      'consents': {'analytics': true},
      'trainingSessions': [],
      'trainingPlans': [],
      'nutritionMeals': [],
      'nutritionHydration': [],
      'nutritionSupplements': [],
      'nutritionGoals': [],
      'habits': [],
      'recoveryCheckIns': [],
      'savedRoutes': [],
      'territories': [],
      'healthRecords': [],
    });
    expect(service.parseAndPreview(v1).exportDate, isNotNull);
    expect(service.parseAndPreview(v2).exportDate, isNotNull);
  });
}
