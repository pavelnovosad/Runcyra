import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:athletics_app/services/nutrition/glucose_command_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/activity_import_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    GlucoseCommandService.clearCache();
    CommandDeckService.clearCache();
  });

  tearDown(() {
    GlucoseCommandService.clearCache();
    CommandDeckService.clearCache();
  });

  group('Batch 901 security regressions (06075b1d, e9e0cddc)', () {
    test(
      'CommandDeckService.clearCache clears GlucoseCommandService cache',
      () async {
        final service = GlucoseCommandService();
        await service.addCustomCheckpoint(
          mgDl: 118,
          contextLabel: 'User A',
          note: 'private reading',
        );
        expect(await service.loadCheckpoints(), isNotEmpty);

        // Clearing via CommandDeckService (used by AwsBackupService sign-out
        // path) must invalidate GlucoseCommandService's static checkpoint cache.
        CommandDeckService.clearCache();
        await SecureStorageService.instance.domainClear(
          SecureStorageDomain.glucoseHistory,
        );
        final after = await service.loadCheckpoints();
        expect(after, isEmpty);
      },
    );

    test(
      'loadCheckpoints invalidates cache when SecureStorageService.clearEpoch advances',
      () async {
        final service = GlucoseCommandService();
        await service.addCustomCheckpoint(
          mgDl: 124,
          contextLabel: 'User A',
          note: 'private reading',
        );
        expect(await service.loadCheckpoints(), isNotEmpty);

        // Simulate storage wipe advancing clearEpoch without calling
        // GlucoseCommandService.clearCache() directly.
        await SecureStorageService.instance.clear();
        final after = await service.loadCheckpoints();
        expect(after, isEmpty);
      },
    );

    test(
      'extractSupportedArchiveEntries rejects archives exceeding entry cap',
      () {
        final archive = Archive();
        final gpx = '<gpx version="1.1"></gpx>'.codeUnits;
        for (var i = 0; i < 6; i++) {
          archive.addFile(ArchiveFile('run_$i.gpx', gpx.length, gpx));
        }
        final zipBytes = ZipEncoder().encode(archive);

        expect(
          () => ActivityImportService.extractSupportedArchiveEntries(
            zipBytes,
            maxEntries: 5,
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'extractSupportedArchiveEntries enforces streaming budget on nested gzip bomb',
      () {
        final payload = List<int>.filled(4 * 1024 * 1024, 65);
        final gzBytes = GZipEncoder().encode(payload);
        final archive = Archive()
          ..addFile(ArchiveFile('bomb.gpx.gz', gzBytes.length, gzBytes));
        final zipBytes = ZipEncoder().encode(archive);

        expect(gzBytes.length, lessThan(16 * 1024));
        expect(
          () => ActivityImportService.extractSupportedArchiveEntries(
            zipBytes,
            maxEntryBytes: 16 * 1024,
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'extractSupportedArchiveEntries aborts spoofed deflate ZIP header bomb',
      () {
        final payload = List<int>.filled(2 * 1024 * 1024, 66);
        final archive = Archive()
          ..addFile(ArchiveFile('spoof.gpx', payload.length, payload));
        final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
        final bd = ByteData.sublistView(zipBytes);

        // Patch uncompressedSize in local file header (offset 22) and central
        // directory header (signature 0x02014b50, offset +24) to spoof 10 bytes.
        var patchedLocal = false;
        var patchedCentral = false;
        for (var i = 0; i + 28 < zipBytes.length; i++) {
          final sig = bd.getUint32(i, Endian.little);
          if (!patchedLocal && sig == 0x04034b50) {
            bd.setUint32(i + 22, 10, Endian.little);
            patchedLocal = true;
          } else if (!patchedCentral && sig == 0x02014b50) {
            bd.setUint32(i + 24, 10, Endian.little);
            patchedCentral = true;
          }
        }
        expect(patchedLocal, isTrue);
        expect(patchedCentral, isTrue);

        expect(
          () => ActivityImportService.extractSupportedArchiveEntries(
            zipBytes,
            maxEntryBytes: 4096,
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'extractSupportedArchiveEntries extracts valid deflate and .gz GPX entries',
      () {
        const gpx = '<gpx version="1.1"><trk><name>Run</name></trk></gpx>';
        final gpxBytes = gpx.codeUnits;
        final gzBytes = GZipEncoder().encode(gpxBytes);
        final archive = Archive()
          ..addFile(ArchiveFile('a.gpx', gpxBytes.length, gpxBytes))
          ..addFile(ArchiveFile('b.gpx.gz', gzBytes.length, gzBytes));
        final zipBytes = ZipEncoder().encode(archive);

        final entries = ActivityImportService.extractSupportedArchiveEntries(
          zipBytes,
          maxEntryBytes: 4096,
          maxTotalBytes: 8192,
        );
        expect(entries, hasLength(2));
        expect(String.fromCharCodes(entries[0].bytes), gpx);
        expect(String.fromCharCodes(entries[1].bytes), gpx);
      },
    );
  });
}
