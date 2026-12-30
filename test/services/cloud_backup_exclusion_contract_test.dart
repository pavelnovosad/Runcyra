import 'dart:io';

import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Contract guard for P2 c84c64af: keeps AwsBackupService exclusions,
/// SecureStorageService device-only keys, and user-facing cloud disclosures
/// strictly aligned.
void main() {
  Set<String> extractStringSet(String src, String declaration) {
    final match = RegExp(
      '$declaration\\s*=\\s*\\{([^}]*)\\}',
      dotAll: true,
    ).firstMatch(src);
    expect(match, isNotNull, reason: 'Could not locate $declaration');
    return RegExp(
      r"'([^']+)'",
    ).allMatches(match!.group(1)!).map((m) => m.group(1)!).toSet();
  }

  test(
    'AwsBackupService._meaningfulKeys and _excludedKeys have zero overlap',
    () {
      final src = File(
        'lib/services/aws/aws_backup_service.dart',
      ).readAsStringSync();
      final meaningful = extractStringSet(
        src,
        r'static const Set<String> _meaningfulKeys',
      );
      final excluded = extractStringSet(
        src,
        r'static const Set<String> _excludedKeys',
      );
      final overlap = meaningful.intersection(excluded);
      expect(
        overlap,
        isEmpty,
        reason:
            'Keys listed in both _meaningfulKeys and _excludedKeys: $overlap',
      );
    },
  );

  test(
    'every app-data key in SecureStorageService.deviceOnlySecretKeys is excluded in AwsBackupService',
    () {
      final backupSrc = File(
        'lib/services/aws/aws_backup_service.dart',
      ).readAsStringSync();
      final excluded = extractStringSet(
        backupSrc,
        r'static const Set<String> _excludedKeys',
      );

      // Pure auth/credential placeholders that are never stored in SharedPreferences.
      const logicalOnlyBuckets = <String>{
        'strava_tokens',
        'garmin_tokens',
        'auth_credentials',
        'biometric_profile',
        'medical_notes',
        'emergency_contacts',
      };

      final missing = SecureStorageService.deviceOnlySecretKeys
          .difference(logicalOnlyBuckets)
          .difference(excluded);
      expect(
        missing,
        isEmpty,
        reason:
            'Device-only keys missing from AwsBackupService._excludedKeys: $missing',
      );

      // Document all 4 lazy Hive domains as intentionally device-only.
      expect(
        SecureStorageDomain.values.map((d) => d.name).toSet(),
        equals({
          'trainingHistory',
          'mapRoutes',
          'nutritionHistory',
          'glucoseHistory',
        }),
      );
    },
  );

  test(
    'UI disclosures do not claim workouts, GPS routes, or recovery sync to AWS cloud',
    () {
      final settings = File(
        'lib/screens/profile/settings_screen.dart',
      ).readAsStringSync();
      expect(
        settings,
        isNot(
          contains(
            'Synchronizes your workouts, recovery, and backups securely with cloud services.',
          ),
        ),
      );

      final help = File(
        'lib/screens/profile/help_center_screen.dart',
      ).readAsStringSync();
      expect(
        help,
        isNot(
          contains(
            'Your workouts and settings are encrypted and backed up to AWS',
          ),
        ),
      );

      final offline = File(
        'lib/services/offline/offline_mode_service.dart',
      ).readAsStringSync();
      expect(
        offline,
        isNot(
          contains(
            'The app syncs your workouts and backups with cloud services.',
          ),
        ),
      );
    },
  );
}
