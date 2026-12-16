import 'dart:io';

import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/health/health_records_service.dart';
import 'package:athletics_app/services/native_surface_export_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<String> nativeChannelCalls = <String>[];

  setUp(() {
    nativeChannelCalls.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'health_records_vault_v1': '{"stale":true}',
      'native_surface_export_payload_v1': '{"surfaceCount":2}',
    });
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'health_records_vault_v1': '[{"biomarker":"Ferritin"}]',
      'strava_custom_client_secret': 'custom-secret-123',
    });
    SecureStorageService.instance.setMockInitialized();

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('runcyra/native_surfaces'),
      (call) async {
        nativeChannelCalls.add(call.method);
        return null;
      },
    );
  });

  test(
    'HealthRecordsService and NativeSurfaceExportService clearAll wipe vaults and invoke native widget clear',
    () async {
      const storage = FlutterSecureStorage();
      expect(await storage.read(key: 'health_records_vault_v1'), isNotNull);

      await HealthRecordsService.clearAll();
      expect(await storage.read(key: 'health_records_vault_v1'), isNull);

      await NativeSurfaceExportService().clearAll();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('native_surface_export_payload_v1'), isFalse);
      expect(nativeChannelCalls, contains('clearSurfacePayload'));
    },
  );

  test(
    'AwsBackupService.clearUnityLocalSaves and clearTemporaryExportFiles remove saves, replays, and temp exports',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('unity_wipe_test_');
      try {
        final worldSave = File('${tempDir.path}/world_state.json')
          ..writeAsStringSync('{"xp":100}');
        final backupSave = File('${tempDir.path}/world_state.bak.json')
          ..writeAsStringSync('{"xp":90}');
        final ghostPb = File('${tempDir.path}/ghost_pb_5k.json')
          ..writeAsStringSync('[]');
        final ghostLast = File('${tempDir.path}/ghost_last_10k.json')
          ..writeAsStringSync('[]');
        final pbRun = File('${tempDir.path}/pb_run_marathon.json')
          ..writeAsStringSync('[]');
        final photofinish = File('${tempDir.path}/photofinish_1.png')
          ..writeAsStringSync('png');
        final photo = File('${tempDir.path}/RunCyra_Photo_1.png')
          ..writeAsStringSync('png');
        final replaysDir = Directory('${tempDir.path}/replays')..createSync();
        final replayFile = File('${replaysDir.path}/run1.json')
          ..writeAsStringSync('[]');
        final unrelatedFile = File('${tempDir.path}/keep_me.txt')
          ..writeAsStringSync('ok');

        await AwsBackupService.instance.clearUnityLocalSaves(
          directoryOverride: tempDir,
        );

        expect(worldSave.existsSync(), isFalse);
        expect(backupSave.existsSync(), isFalse);
        expect(ghostPb.existsSync(), isFalse);
        expect(ghostLast.existsSync(), isFalse);
        expect(pbRun.existsSync(), isFalse);
        expect(photofinish.existsSync(), isFalse);
        expect(photo.existsSync(), isFalse);
        expect(replaysDir.existsSync(), isFalse);
        expect(replayFile.existsSync(), isFalse);
        expect(unrelatedFile.existsSync(), isTrue);
      } finally {
        await tempDir.delete(recursive: true);
      }

      final exportDir = await Directory.systemTemp.createTemp(
        'export_wipe_test_',
      );
      try {
        final gdprJson = File('${exportDir.path}/RUNCYRA_Data_Export_123.json')
          ..writeAsStringSync('{"pii":true}');
        final gpxFile = File('${exportDir.path}/morning_route.gpx')
          ..writeAsStringSync('<gpx/>');
        final tcxFile = File('${exportDir.path}/workout.tcx')
          ..writeAsStringSync('<tcx/>');
        final fitFile = File('${exportDir.path}/workout.fit')
          ..writeAsStringSync('fit');
        final keepCache = File('${exportDir.path}/shader_cache.bin')
          ..writeAsStringSync('ok');

        await AwsBackupService.instance.clearTemporaryExportFiles(
          directoryOverride: exportDir,
        );

        expect(gdprJson.existsSync(), isFalse);
        expect(gpxFile.existsSync(), isFalse);
        expect(tcxFile.existsSync(), isFalse);
        expect(fitFile.existsSync(), isFalse);
        expect(keepCache.existsSync(), isTrue);
      } finally {
        await exportDir.delete(recursive: true);
      }
    },
  );

  test(
    'PrivacyConsentService.eraseAllLocalData, StravaAuthService.clearAll, and AwsBackupService.clearLocalData wipe all teardown targets',
    () async {
      const storage = FlutterSecureStorage();
      await StravaAuthService.instance.clearAll();
      expect(await storage.read(key: 'strava_custom_client_secret'), isNull);

      await PrivacyConsentService.instance.eraseAllLocalData();
      expect(await storage.read(key: 'health_records_vault_v1'), isNull);
      expect(nativeChannelCalls, contains('clearSurfacePayload'));

      nativeChannelCalls.clear();
      await storage.write(key: 'health_records_vault_v1', value: '[{}]');
      await AwsBackupService.instance.clearLocalData();
      expect(await storage.read(key: 'health_records_vault_v1'), isNull);
      expect(nativeChannelCalls, contains('clearSurfacePayload'));

      final backupSrc = File(
        'lib/services/aws/aws_backup_service.dart',
      ).readAsStringSync();
      expect(backupSrc.contains('HealthRecordsService.clearAll()'), isTrue);
      expect(
        backupSrc.contains('GarminAuthService.instance.clearAll()'),
        isTrue,
      );
      expect(
        backupSrc.contains('StravaAuthService.instance.clearAll()'),
        isTrue,
      );
      expect(
        backupSrc.contains('NativeSurfaceExportService().clearAll()'),
        isTrue,
      );
      expect(backupSrc.contains('clearUnityLocalSaves()'), isTrue);
      expect(backupSrc.contains('clearTemporaryExportFiles()'), isTrue);

      final mainSrc = File('lib/main.dart').readAsStringSync();
      expect(
        RegExp(
          r'signOut\(\s*forceWipeWithoutBackup:\s*true',
        ).allMatches(mainSrc).length,
        greaterThanOrEqualTo(2),
      );

      final privacyScreenSrc = File(
        'lib/screens/profile/data_privacy_screen.dart',
      ).readAsStringSync();
      expect(privacyScreenSrc.contains('await exportFile.delete()'), isTrue);

      final authSrc = File(
        'lib/services/aws/aws_auth_service.dart',
      ).readAsStringSync();
      expect(
        authSrc.contains('POST:/login:\$requestBody:\$timestamp:\$nonce'),
        isTrue,
      );
      expect(authSrc.contains("'X-Nonce': nonce"), isTrue);
    },
  );
}
