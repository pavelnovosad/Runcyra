import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AiPaceAudioCoachService.instance.resetForTesting();
  });

  test('defaults to English (en-US) rather than hardcoded Czech', () {
    final coach = AiPaceAudioCoachService.instance;
    expect(coach.currentLanguage, AudioCoachLanguage.en);
    expect(coach.ttsLocaleTag, 'en-US');
    expect(coach.isEnabled, isTrue);
  });

  test(
    'AppLocaleController load() and setLocaleCode() sync audio coach when auto',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'app_locale_code': 'de',
      });
      await AppLocaleController.instance.load();
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.de,
      );
      expect(AiPaceAudioCoachService.instance.ttsLocaleTag, 'de-DE');

      await AppLocaleController.instance.setLocaleCode('es');
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.es,
      );
      expect(AiPaceAudioCoachService.instance.ttsLocaleTag, 'es-ES');

      await AppLocaleController.instance.setLocaleCode('cs');
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.cs,
      );
      expect(AiPaceAudioCoachService.instance.ttsLocaleTag, 'cs-CZ');

      await AppLocaleController.instance.setLocaleCode('en');
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.en,
      );
      expect(AiPaceAudioCoachService.instance.ttsLocaleTag, 'en-US');
    },
  );

  test(
    'manual language override takes precedence over AppLocaleController',
    () async {
      await AppLocaleController.instance.load();
      await AiPaceAudioCoachService.instance.setLanguageOverride(
        'cs',
        appLocaleCode: AppLocaleController.instance.currentCode,
      );
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.cs,
      );

      await AppLocaleController.instance.setLocaleCode('de');
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.cs,
      );

      await AiPaceAudioCoachService.instance.setLanguageOverride(
        null,
        appLocaleCode: AppLocaleController.instance.currentCode,
      );
      expect(
        AiPaceAudioCoachService.instance.currentLanguage,
        AudioCoachLanguage.de,
      );
    },
  );

  test(
    'German and Spanish interval cues format native distance units without Czech strings',
    () {
      final coach = AiPaceAudioCoachService.instance;

      coach.setLanguage('de');
      final deMeterCue = coach.formatIntervalStartCountdown(
        repIndex: 1,
        totalReps: 4,
        distanceMeters: 400,
        targetPaceSecondsPerKm: 240,
      );
      final deKmCue = coach.formatIntervalStartCountdown(
        repIndex: 2,
        totalReps: 4,
        distanceMeters: 1000,
        targetPaceSecondsPerKm: 240,
      );
      expect(deMeterCue, contains('400 Meter'));
      expect(deKmCue, contains('1 Kilometer'));
      expect(deMeterCue, isNot(contains('metrů')));
      expect(deKmCue, isNot(contains('kilometr')));

      coach.setLanguage('es');
      final esMeterCue = coach.formatIntervalStartCountdown(
        repIndex: 1,
        totalReps: 4,
        distanceMeters: 400,
        targetPaceSecondsPerKm: 240,
      );
      final esKmCue = coach.formatIntervalStartCountdown(
        repIndex: 2,
        totalReps: 4,
        distanceMeters: 1500,
        targetPaceSecondsPerKm: 240,
      );
      expect(esMeterCue, contains('400 metros'));
      expect(esKmCue, contains('1.5 kilómetros'));
      expect(esMeterCue, isNot(contains('metrů')));
      expect(esKmCue, isNot(contains('kilometr')));
    },
  );

  test('gym rest and metabolic ramp test cues follow selected language', () {
    final coach = AiPaceAudioCoachService.instance;

    coach.setLanguage('en');
    expect(coach.formatGymRestCompleteCue(), 'Rest complete, next set!');
    expect(
      coach.formatRampTestStartCue('7:30 /km'),
      contains('Starting controlled metabolic ramp test'),
    );
    expect(
      coach.formatRampTestFinishCue(),
      contains('Test completed successfully'),
    );
    expect(coach.formatRampTestWarningCue(12.5), contains('12.5 km/h'));
    expect(
      coach.formatRampTestStageOneCue(8.5, '7:04 /km'),
      contains('Stage 1!'),
    );
    expect(
      coach.formatRampTestStageAdvanceCue(3, 9.5, '6:19 /km'),
      contains('Stage 3: 9.5 km/h'),
    );

    coach.setLanguage('cs');
    expect(coach.formatGymRestCompleteCue(), 'Pauza skončila, další série!');
    expect(
      coach.formatRampTestStartCue('7:30 /km'),
      contains('Začínáme řízený metabolický test'),
    );
  });

  test(
    'mute, split, pace correction, and override preferences persist and suppress speech when disabled',
    () async {
      final coach = AiPaceAudioCoachService.instance;
      await coach.setEnabled(false);
      await coach.setSplitAnnouncementsEnabled(false);
      await coach.setPaceCorrectionsEnabled(false);
      await coach.setLanguageOverride('de', appLocaleCode: 'en');

      coach.resetForTesting();
      expect(coach.isEnabled, isTrue);

      await coach.loadPreferences(appLocaleCode: 'en');
      expect(coach.isEnabled, isFalse);
      expect(coach.splitAnnouncementsEnabled, isFalse);
      expect(coach.paceCorrectionsEnabled, isFalse);
      expect(coach.languageOverrideCode, 'de');
      expect(coach.currentLanguage, AudioCoachLanguage.de);

      final emitted = <AudioCoachEvent>[];
      final sub = coach.events.listen(emitted.add);
      await coach.speakWithDucking('Should stay muted');
      await coach.announceKmSplit(
        splitKilometer: 1,
        splitDurationSeconds: 260,
        targetPaceSecondsPerKm: 265,
      );
      await coach.announcePaceCorrection(
        currentPaceSecondsPerKm: 290,
        targetPaceSecondsPerKm: 260,
      );
      await sub.cancel();

      expect(emitted, isEmpty);
    },
  );
}
