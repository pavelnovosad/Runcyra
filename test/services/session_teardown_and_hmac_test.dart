import 'dart:io';

import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/health/health_records_service.dart';
import 'package:athletics_app/services/native_surface_export_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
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
    'AwsBackupService.clearUnityLocalSaves removes Unity world and ghost files cleanly',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('unity_wipe_test_');
      try {
        final worldSave = File('${tempDir.path}/world_game_state.json')
          ..writeAsStringSync('{"xp":100}');
        final backupSave = File('${tempDir.path}/world_game_state.json.bak')
          ..writeAsStringSync('{"xp":90}');
        final ghostSave = File('${tempDir.path}/runcyra_ghost_run1.json')
          ..writeAsStringSync('[]');
        final unrelatedFile = File('${tempDir.path}/keep_me.txt')
          ..writeAsStringSync('ok');

        await AwsBackupService.instance.clearUnityLocalSaves(
          directoryOverride: tempDir,
        );

        expect(worldSave.existsSync(), isFalse);
        expect(backupSave.existsSync(), isFalse);
        expect(ghostSave.existsSync(), isFalse);
        expect(unrelatedFile.existsSync(), isTrue);
      } finally {
        await tempDir.delete(recursive: true);
      }
    },
  );

  test(
    'PrivacyConsentService.eraseAllLocalData and AwsBackupService.clearLocalData wipe all teardown targets',
    () async {
      const storage = FlutterSecureStorage();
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
