import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/screens/profile/data_privacy_screen.dart';
import 'package:athletics_app/services/aws/aws_auth_service.dart';
import 'package:athletics_app/services/privacy/local_backup_restore_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocaleController.instance.load();
    await AppLocaleController.instance.setLocaleCode('en');
  });

  test(
    'LocalBackupRestoreService parses exported volumeGoals alongside profile and sessions',
    () {
      final profile = UserProfile(
        name: 'Pavel',
        createdAt: DateTime(2026, 1, 1),
        zoneConfig: UserZoneConfig.withDefaults(maxHR: 190),
      );
      final payload = jsonEncode({
        'exportDate': '2026-12-16T12:00:00Z',
        'consents': {DataCategory.activityTracking.name: true},
        'profile': profile.toJson(),
        'trainingSessions': <dynamic>[],
        'nutritionMeals': <dynamic>[],
        'nutritionGoals': <dynamic>[],
        'volumeGoals': {'weeklyGoalKm': 65.5, 'monthlyGoalKm': 260.0},
      });

      final preview = const LocalBackupRestoreService().parseAndPreview(
        payload,
      );
      expect(preview.profileName, 'Pavel');
      expect(preview.weeklyGoalKm, 65.5);
      expect(preview.monthlyGoalKm, 260.0);
      expect(preview.consents[DataCategory.activityTracking], isTrue);
    },
  );

  testWidgets(
    'DataPrivacyScreen adapts to light and dark themes with localized copy',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(brightness),
            theme: ThemeData(brightness: brightness),
            home: const DataPrivacyScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Privacy & Data'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Export my data'), 200);
        expect(find.text('Export my data'), findsOneWidget);
        expect(find.text('Smazat účet a všechna data'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  test(
    'Sign-out safety, GDPR fail-closed deletion, .json export, and l10n keys are enforced',
    () {
      expect(AwsAuthService.instance.lastSignOutBackupFailed, isFalse);

      final authSrc = File(
        'lib/services/aws/aws_auth_service.dart',
      ).readAsStringSync();
      final signInCardSrc = File(
        'lib/widgets/auth/apple_google_sign_in_card.dart',
      ).readAsStringSync();
      final privacySrc = File(
        'lib/screens/profile/data_privacy_screen.dart',
      ).readAsStringSync();

      expect(
        authSrc.contains(
          'Future<bool> signOut({bool forceWipeWithoutBackup = false})',
        ),
        isTrue,
      );
      expect(
        authSrc.contains(
          '_isSignedIn && !backupResult.success && !forceWipeWithoutBackup',
        ),
        isTrue,
      );

      final deleteSection = authSrc.slice(
        authSrc.indexOf('Future<bool> deleteAccount()'),
        authSrc.indexOf('// 3. Sign out of Google Client'),
      );
      expect(deleteSection.contains('allowOfflineOverride: true'), isTrue);
      expect(deleteSection.contains('!ApiConfig.isOfflineMode'), isFalse);
      expect(
        deleteSection.contains(
          'Missing HS256 JWT during backend GDPR deletion',
        ),
        isTrue,
      );

      expect(signInCardSrc.contains('forceWipeWithoutBackup: true'), isTrue);
      expect(signInCardSrc.contains("'Sign out & erase local data'"), isTrue);
      expect(
        signInCardSrc.contains(
          'Your data remains safely stored in the cloud and on your device.',
        ),
        isFalse,
      );

      expect(privacySrc.contains("'volumeGoals':"), isTrue);
      expect(privacySrc.contains('SharePlus.instance.share('), isTrue);
      expect(privacySrc.contains("mimeType: 'application/json'"), isTrue);
      expect(privacySrc.contains('Color(0xFF0C0C0E)'), isFalse);
      expect(privacySrc.contains('Smazat účet'), isFalse);
      expect(privacySrc.contains('Exportovat moje data'), isFalse);

      for (final lang in ['cs', 'de', 'es']) {
        final keys = AppStrings.debugTranslatedSources(lang).toSet();
        expect(keys.contains('Privacy & Data'), isTrue);
        expect(keys.contains('Export my data'), isTrue);
        expect(keys.contains('Delete account & all data'), isTrue);
        expect(keys.contains('Cloud backup incomplete'), isTrue);
        expect(keys.contains('Sign out & erase local data'), isTrue);
      }
    },
  );
}

extension on String {
  String slice(int start, int end) => substring(start, end);
}
