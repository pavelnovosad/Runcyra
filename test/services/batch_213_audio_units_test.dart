import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UnitPreferencesService.instance.clearCache();
  });

  group('Batch 213 formatKmSplitCue unit preference (b3105dc6)', () {
    test('uses kilometer cues and raw pace in metric mode', () async {
      await UnitPreferencesService.instance.setImperial(false);
      AiPaceAudioCoachService.instance.setLanguage('en');

      final cue = AiPaceAudioCoachService.instance.formatKmSplitCue(
        splitNumber: 3,
        splitDurationSeconds: 270, // 4:30/km
        targetPaceSecondsPerKm: 270,
      );
      expect(cue, contains('Kilometer 3'));
      expect(cue, contains('4:30'));
    });

    test('converts pace and unit label to miles in imperial mode', () async {
      await UnitPreferencesService.instance.setImperial(true);
      AiPaceAudioCoachService.instance.setLanguage('en');

      final cue = AiPaceAudioCoachService.instance.formatKmSplitCue(
        splitNumber: 2,
        splitDurationSeconds: 300, // 5:00/km -> ~8:03/mi
        targetPaceSecondsPerKm: 300,
      );
      expect(cue, contains('Mile 2'));
      expect(cue, contains('8:03'));
    });
  });
}
