import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/aws/aws_auth_service.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/privacy/local_backup_restore_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/activity_import_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = true;
    await AppLocaleController.instance.setLocaleCode('en');
  });

  tearDown(() async {
    AwsBackupService.instance.cancelTimers();
    await AppLocaleController.instance.setLocaleCode('en');
  });

  ParsedActivity makeActivity(
    int index, {
    DateTime? date,
    double distanceKm = 10.0,
  }) {
    return ParsedActivity(
      name: 'Morning Run #$index',
      date: date ?? DateTime.utc(2026, 12, 1, 7, 0, index % 60),
      distanceKm: distanceKm + (index * 0.01),
      duration: const Duration(minutes: 50),
      activityType: ActivityType.running,
    );
  }

  group('ActivityImportService collision-free IDs (Batch 822)', () {
    test('buildImportedSessionId is deterministic and disambiguated', () {
      final activity = makeActivity(1);
      final a = ActivityImportService.buildImportedSessionId(
        activity,
        disambiguator: 7,
      );
      final b = ActivityImportService.buildImportedSessionId(
        activity,
        disambiguator: 7,
      );
      final c = ActivityImportService.buildImportedSessionId(
        activity,
        disambiguator: 8,
      );
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
      expect(a, startsWith('imported_'));
    });

    test(
      'importing 60 activities synchronously produces 60 distinct records in TrainingService',
      () async {
        final importService = ActivityImportService();
        final trainingService = TrainingService();
        final fixedDate = DateTime.utc(2026, 12, 1, 7, 0, 0);

        // Even with identical timestamps and distances, every session ID must be unique.
        final sessions = List<TrainingSession>.generate(60, (i) {
          final activity = ParsedActivity(
            name: 'Identical Run',
            date: fixedDate,
            distanceKm: 10.0,
            duration: const Duration(minutes: 50),
            activityType: ActivityType.running,
          );
          return importService.parsedToSession(
            activity,
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 6,
          );
        });

        final uniqueIds = sessions.map((s) => s.id).toSet();
        expect(uniqueIds.length, 60);

        await trainingService.saveTrainingSessionsBatchWithCoachSync(
          sessions,
          reason: 'Batch 822 collision test',
        );
        final loaded = await trainingService.getAllTrainingSessions();
        expect(loaded.length, 60);
        expect(loaded.map((s) => s.id).toSet().length, 60);
      },
    );
  });

  group('GDPR export & LocalBackupRestoreService (Batch 822)', () {
    const restoreService = LocalBackupRestoreService();

    test(
      'parseAndPreview preserves compatibility when serverData and serverDataUnavailableReason are present',
      () {
        final session = TrainingSession(
          id: 's_gdpr_1',
          dateTime: DateTime.utc(2026, 11, 20, 8, 0),
          activityType: ActivityType.running,
          distance: 10.0,
          duration: const Duration(minutes: 50),
          averagePace: 300,
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
        );
        final jsonStr = jsonEncode(<String, dynamic>{
          'exportDate': '2026-12-30T22:00:00Z',
          'consents': <String, dynamic>{'activityTracking': true},
          'trainingSessions': <dynamic>[session.toJson()],
          'serverData': <String, dynamic>{'profile': <String, dynamic>{}},
          'serverDataUnavailableReason': null,
        });

        final preview = restoreService.parseAndPreview(jsonStr);
        expect(preview.sessions.length, 1);
        expect(preview.sessions.first.id, 's_gdpr_1');
        expect(preview.exportDate, DateTime.utc(2026, 12, 30, 22, 0, 0));
      },
    );

    test(
      'parseAndPreview throws localized FormatException messages in EN and CS',
      () async {
        expect(
          () => restoreService.parseAndPreview('{bad json'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Backup file does not contain valid JSON.',
            ),
          ),
        );
        expect(
          () => restoreService.parseAndPreview('[1,2,3]'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Backup file must be a valid JSON object.',
            ),
          ),
        );
        expect(
          () => restoreService.parseAndPreview('{"foo":"bar"}'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'File does not contain RUNCYRA backup data.',
            ),
          ),
        );

        await AppLocaleController.instance.setLocaleCode('cs');
        expect(
          () => restoreService.parseAndPreview('{bad json'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Záložní soubor neobsahuje platný JSON.',
            ),
          ),
        );
        expect(
          () => restoreService.parseAndPreview('[1,2,3]'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Záložní soubor musí být platný JSON objekt.',
            ),
          ),
        );
        expect(
          () => restoreService.parseAndPreview('{"foo":"bar"}'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              'Soubor neobsahuje data zálohy RUNCYRA.',
            ),
          ),
        );
      },
    );

    test(
      'fetchPrivacyExport never throws when signed out or unconfigured',
      () async {
        final result = await AwsAuthService.instance.fetchPrivacyExport();
        expect(result.data, isNull);
        expect(
          result.unavailableReason,
          anyOf('not_signed_in', 'server_not_configured'),
        );
      },
    );
  });
}
