import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 200 backup restore batching (f476147c)', () {
    test(
      'restoreLocalStateForTesting removes stale allowlisted keys and restores permitted keys while blocking secrets',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'game_mode_athlete_v2': '{"name":"Old"}',
          'game_mode_leaderboard_cache_v2': '{"entries":[]}',
          'strava_access_token': 'keep-device-secret',
          'auth_token': 'keep-auth-token',
          'isPerformanceMode': true,
        });

        await AwsBackupService.instance
            .restoreLocalStateForTesting(<String, dynamic>{
              'game_mode_athlete_v2': '{"name":"Restored"}',
              'free_xp_history_json': '[{"xp":100}]',
              'strava_access_token': 'injected-bad-token',
              'auth_token': 'injected-bad-auth',
            });

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('game_mode_athlete_v2'), '{"name":"Restored"}');
        expect(prefs.getString('free_xp_history_json'), '[{"xp":100}]');
        // Stale allowlisted keys not in payload are removed
        expect(prefs.getString('game_mode_leaderboard_cache_v2'), isNull);
        expect(prefs.getBool('isPerformanceMode'), isNull);
        // Device-only / excluded keys cannot be overwritten or wiped
        expect(prefs.getString('strava_access_token'), 'keep-device-secret');
        expect(prefs.getString('auth_token'), 'keep-auth-token');
      },
    );

    test(
      'reconcileAfterSignIn returns unavailable without touching local state when signed out',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'game_mode_athlete_v2': '{"name":"Local"}',
        });

        final result = await AwsBackupService.instance.reconcileAfterSignIn();
        expect(result.action, 'unavailable');
        expect(result.restored, isFalse);
        expect(result.synced, isFalse);
        expect(result.cloud.exists, isFalse);
        expect(result.local.meaningfulKeys, greaterThan(0));
      },
    );
  });
}
