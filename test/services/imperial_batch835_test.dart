import 'dart:io';

import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => UnitPreferencesService.instance.clearCache());

  group('Batch 835 imperial unit sweep (38e9feee)', () {
    test(
      'UnitPreferencesService formats trophy, shareable card, and watch distances',
      () {
        final prefs = UnitPreferencesService.instance;
        prefs.isImperialNotifier.value = false;
        expect(prefs.formatPaceSecondsPerKm(241), '4:01 min/km');
        expect(prefs.formatPaceSecondsPerKm(258), '4:18 min/km');
        expect(prefs.formatShortDistanceMeters(400), '400 m');
        expect(prefs.formatDistance(1.5, decimals: 2), '1.50 km');

        prefs.isImperialNotifier.value = true;
        expect(prefs.formatPaceSecondsPerKm(241), contains('min/mi'));
        expect(prefs.formatPaceSecondsPerKm(258), contains('min/mi'));
        expect(prefs.formatDistance(0.4, decimals: 2), contains('mi'));
        expect(prefs.formatDistance(21.0975, decimals: 2), contains('mi'));
      },
    );

    test(
      'all 12 Batch 835 files delegate user-facing units to UnitPreferencesService',
      () {
        final recording = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          recording,
          contains(
            "final splitPrefix = UnitPreferencesService.instance.isImperial\n"
            "        ? 'MI'\n"
            "        : 'KM';",
          ),
        );
        expect(recording, isNot(contains("'KM \${data.kilometerNumber}:")));
        expect(recording, isNot(contains(": 'KM \${s.number}',")));

        final settings = File(
          'lib/screens/profile/settings_screen.dart',
        ).readAsStringSync();
        expect(settings, contains("'Mile Split Cues'.tr(context)"));
        expect(
          settings,
          contains(
            "'Announce split time and pace delta each mile'.tr(context)",
          ),
        );
        expect(settings, isNot(contains(".replaceAll('Kilometer', 'Mile')")));

        final plan = File(
          'lib/screens/training/training_plan_screen.dart',
        ).readAsStringSync();
        expect(plan, contains('distanceInPreferredUnit(dayKm)'));
        expect(
          plan,
          isNot(
            contains("hasWorkout ? '\${dayKm.toStringAsFixed(0)}k' : '—',"),
          ),
        );

        final review = File(
          'lib/screens/training/training_plan_review_screen.dart',
        ).readAsStringSync();
        expect(
          review,
          contains('UnitPreferencesService.instance.formatDistance('),
        );

        final calibration = File(
          'lib/screens/training/zone_calibration_screen.dart',
        ).readAsStringSync();
        expect(
          calibration,
          contains(
            "3x \${UnitPreferencesService.instance.formatDistance(2, decimals: 1)}",
          ),
        );

        final paceModal = File(
          'lib/widgets/training/pace_and_split_calculator_modal.dart',
        ).readAsStringSync();
        expect(
          paceModal,
          contains("_distanceKm * UnitPreferencesService.kmToMiles"),
        );
        expect(paceModal, contains("'\${isImp ? 'Mi' : 'Km'} \${index + 1}'"));

        final reel = File(
          'lib/widgets/social/cinematic_reel_story_modal.dart',
        ).readAsStringSync();
        expect(reel, contains('distanceInPreferredUnit('));
        expect(reel, contains("? 'MI'"));

        final watch = File(
          'lib/widgets/training/send_workout_to_watch_sheet.dart',
        ).readAsStringSync();
        expect(watch, contains('formatShortDistanceMeters('));
        expect(
          watch,
          isNot(contains("return '\${step.distanceMeters!.round()} m';")),
        );

        final trophy = File(
          'lib/screens/profile/athlete_holographic_trophy_screen.dart',
        ).readAsStringSync();
        expect(trophy, contains('formatPaceSecondsPerKm('));
        expect(trophy, isNot(contains("4'01\\\" /km")));

        final cards = File(
          'lib/screens/shareable_athlete_cards_screen.dart',
        ).readAsStringSync();
        expect(cards, contains('formatPaceSecondsPerKm(258)'));
        expect(cards, isNot(contains("4'18\\\" /km")));

        final anatomy = File(
          'lib/screens/wellness/gym_anatomy_atlas_screen.dart',
        ).readAsStringSync();
        expect(anatomy, contains("fmtKg('Deep Squats (4×10 • 50 kg)'.tr())"));

        final gymShare = File(
          'lib/widgets/social/gym_workout_story_share_modal.dart',
        ).readAsStringSync();
        expect(gymShare, contains('_formatExerciseWeights('));
      },
    );
  });
}
