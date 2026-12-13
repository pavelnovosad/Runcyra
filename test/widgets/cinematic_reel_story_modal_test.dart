import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/social/cinematic_reel_story_modal.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CinematicReelStoryModal Tests', () {
    setUp(() async {
      await HapticService.init();
    });

    testWidgets('renders story frame, telemetry metrics, and color palette', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2160);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CinematicReelStoryModal(
              athleteName: 'Pavel',
              activityTitle: 'Morning 10K Tempo',
              distanceKm: 10.25,
              paceFormatted: "4'15\" /km",
              durationFormatted: '43:30',
              powerWatts: 310,
              bpm: 168,
              accentColor: const Color(0xFF00D1FA),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('PAVEL'), findsOneWidget);
      expect(find.text('Morning 10K Tempo'), findsOneWidget);
      expect(find.text('10.25'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      expect(find.text("4'15\" /km"), findsOneWidget);
      expect(find.text('43:30'), findsOneWidget);
      expect(find.text('310 W'), findsOneWidget);
      expect(find.text('168 BPM'), findsOneWidget);
      expect(find.text('EXPORT TO REELS / STORIES'), findsOneWidget);
    });
  });
}
