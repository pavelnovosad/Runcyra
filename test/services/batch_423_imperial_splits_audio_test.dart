import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UnitPreferencesService.instance.setImperial(false);
  });

  tearDown(() async {
    await UnitPreferencesService.instance.setImperial(false);
  });

  test('PaceZone.paceRange honors imperial preference', () async {
    const zone = PaceZone(2, 'Easy', 300, 360, Colors.blue);
    expect(zone.paceRange, '5:00-6:00');
    expect(PaceZoneConfig.fromUnitPreference().unit, 1.0);

    await UnitPreferencesService.instance.setImperial(true);
    expect(zone.paceRange, '8:03-9:39');
    expect(PaceZoneConfig.fromUnitPreference().unit, 1.60934);
  });

  test(
    'AiPaceAudioCoachService interval cues honor imperial preference',
    () async {
      final coach = AiPaceAudioCoachService.instance;
      coach.setLanguage('en');

      await UnitPreferencesService.instance.setImperial(true);
      final startCue = coach.formatIntervalStartCountdown(
        repIndex: 1,
        totalReps: 4,
        distanceMeters: 1609.34,
        targetPaceSecondsPerKm: 300, // 5:00/km => 8:03/mi
      );
      expect(startCue, contains('1.0 mi'));
      expect(startCue, contains('8:03'));

      final midCue = coach.formatMidIntervalCue(
        completedDistanceMeters: 804.67,
        currentPaceSecondsPerKm: 310,
        targetPaceSecondsPerKm: 300,
      );
      expect(midCue, contains('seconds per mile'));

      final endCue = coach.formatIntervalEndCue(
        recoveryDurationSeconds: 60,
        recoveryDistanceMeters: 200,
      );
      expect(endCue, contains('ft'));
    },
  );
}
