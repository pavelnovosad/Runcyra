import 'dart:convert';
import 'dart:io';

import 'package:athletics_app/services/nutrition/glucose_command_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'check_error_handling_hygiene.py passes on lib/ and rejects empty catch (_) {}',
    () {
      final passResult = Process.runSync('python3', [
        'scripts/check_error_handling_hygiene.py',
      ]);
      expect(
        passResult.exitCode,
        0,
        reason: '${passResult.stdout}\n${passResult.stderr}',
      );

      final failResult = Process.runSync('python3', [
        '-c',
        'import sys; sys.path.insert(0, "scripts"); '
            'import check_error_handling_hygiene as h; '
            'assert h.scan_source("x.dart", "try { a(); } catch (_) {}"); '
            'assert not h.scan_source("x.dart", "try { a(); } catch (_) { /* intentional */ }")',
      ]);
      expect(failResult.exitCode, 0, reason: '${failResult.stderr}');
    },
  );

  test(
    'GlucoseCommandService.loadCheckpoints skips corrupt entries without throwing',
    () async {
      SharedPreferences.setMockInitialValues({});
      GlucoseCommandService.clearCache();
      final storage = SecureStorageService.instance;
      await storage.init();
      await storage.domainPut(
        SecureStorageDomain.glucoseHistory,
        'checkpoint_corrupt',
        '{not valid json',
      );
      await storage.domainPut(
        SecureStorageDomain.glucoseHistory,
        'checkpoint_valid',
        jsonEncode({
          'id': 'cp_valid',
          'timestamp': DateTime(2026, 12, 30, 8, 0).toIso8601String(),
          'mgDl': 96,
          'contextLabel': 'Fasting',
          'note': 'Morning check',
        }),
      );

      final loaded = await GlucoseCommandService().loadCheckpoints();
      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'cp_valid');
      GlucoseCommandService.clearCache();
    },
  );
}
