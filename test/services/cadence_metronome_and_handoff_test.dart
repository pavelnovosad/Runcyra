import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/activity_recording_screen.dart';
import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AiPaceAudioCoachService.instance.stopCadenceMetronome();
  });

  tearDown(() {
    AiPaceAudioCoachService.instance.stopCadenceMetronome();
  });

  group('Cadence metronome & handoff', () {
    test('clamps SPM bounds to 140..220 and cleans up cleanly on stop', () {
      final coach = AiPaceAudioCoachService.instance;
      coach.startCadenceMetronome(targetSpm: 180);
      expect(coach.isMetronomeRunning, isTrue);
      expect(coach.currentBpm, 180);

      coach.startCadenceMetronome(targetSpm: 260);
      expect(coach.currentBpm, 220);

      coach.startCadenceMetronome(targetSpm: 90);
      expect(coach.currentBpm, 140);

      coach.stopCadenceMetronome();
      expect(coach.isMetronomeRunning, isFalse);
    });

    testWidgets(
      'ActivityRecordingScreen starts metronome from handoff and stops on dispose',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(1.35),
              ),
              child: ActivityRecordingScreen(
                initialActivityType: ActivityType.running,
                initialEquipmentId: 'shoe_1',
                initialCadenceSpm: 185,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(AiPaceAudioCoachService.instance.isMetronomeRunning, isTrue);
        expect(AiPaceAudioCoachService.instance.currentBpm, 185);
        expect(find.text('185 SPM'), findsOneWidget);
        expect(find.text('Vybrat trasu / GPX'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Disposing screen must stop metronome timer automatically
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pump();
        expect(AiPaceAudioCoachService.instance.isMetronomeRunning, isFalse);
      },
    );
  });
}
