import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/social/run_finisher_story_share_modal.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('cs', null);
  });

  TrainingSession buildSession({
    double? averageHeartRate,
    List<LatLng>? route,
    List<double>? paceBySecond,
  }) {
    return TrainingSession(
      id: 'story_test_1',
      dateTime: DateTime(2026, 11, 23, 7, 30),
      activityType: ActivityType.running,
      activityTypeLabel: 'Ranní Riegrovy sady',
      duration: const Duration(minutes: 42, seconds: 15),
      distance: 8.5,
      averagePace: 298,
      elevationGain: 95,
      averageHeartRate: averageHeartRate,
      perceivedExertion: 7,
      heartRateZone: 3,
      paceZone: 3,
      route: route,
      paceBySecond: paceBySecond,
    );
  }

  testWidgets(
    'does not fabricate shoeName or HR when null and shows real shoeName when provided',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RunFinisherStoryShareModal(session: buildSession()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Nike Alphafly 3'), findsNothing);
      expect(find.text('155 bpm'), findsNothing);
      expect(find.text('— bpm'), findsOneWidget);
      expect(find.text('Ranní Riegrovy sady'), findsOneWidget);
      expect(find.text('Uložit'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RunFinisherStoryShareModal(
              session: buildSession(averageHeartRate: 162),
              shoeName: 'Hoka Clifton 9',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Hoka Clifton 9'), findsOneWidget);
      expect(find.text('162 bpm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'supports Sticker theme, 1:1 square aspect ratio, and pace-colored route without overflow',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              body: RunFinisherStoryShareModal(
                session: buildSession(
                  averageHeartRate: 158,
                  route: <LatLng>[
                    LatLng(latitude: 50.0755, longitude: 14.4378),
                    LatLng(latitude: 50.0772, longitude: 14.4398),
                    LatLng(latitude: 50.0795, longitude: 14.4422),
                    LatLng(latitude: 50.0810, longitude: 14.4450),
                  ],
                  paceBySecond: const <double>[320, 295, 275, 250, 290, 315],
                ),
                shoeName: 'Asics Superblast 2',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Sticker'));
      await tester.pump();
      expect(find.text('Sdílet sticker'), findsOneWidget);

      await tester.tap(find.text('1:1 Čtverec'));
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );
}
