import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AiPaceAudioCoachService.instance.resetForTesting();
  });

  test(
    'Batch 500 AiPaceAudioCoachService supports volume persistence, mute, pause, and stop (SC 1.4.2)',
    () async {
      final coach = AiPaceAudioCoachService.instance;
      expect(coach.volume, equals(1.0));
      expect(coach.isSpeaking, isFalse);

      await coach.setVolume(0.45);
      expect(coach.volume, closeTo(0.45, 0.001));

      await coach.loadPreferences();
      expect(coach.volume, closeTo(0.45, 0.001));

      await coach.setVolume(0.0);
      expect(coach.volume, equals(0.0));
      expect(coach.isSpeaking, isFalse);
      expect(coach.isAudioDuckingActive, isFalse);

      await coach.setVolume(0.8);
      await coach.setEnabled(false);
      expect(coach.isEnabled, isFalse);
      expect(coach.isSpeaking, isFalse);

      await coach.pauseSpeaking();
      expect(coach.isSpeaking, isFalse);
      await coach.stopSpeaking();
      expect(coach.isSpeaking, isFalse);
      expect(coach.isAudioDuckingActive, isFalse);
    },
  );
}
