import 'package:flutter/material.dart' hide Split;
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/widgets/training/live_split_hud_banner.dart';

void main() {
  group('LiveSplitBannerData & LiveSplitHudBanner', () {
    test(
      'computes negative, positive, zero, and null delta vs session avg pace',
      () {
        const split = Split(
          number: 4,
          time: Duration(minutes: 4, seconds: 42),
          distance: 1.0,
          paceSecondsPerKm: 282,
          avgHeartRate: 164,
        );

        final faster = LiveSplitBannerData.fromSplit(
          split,
          sessionAveragePaceSeconds: 288,
        );
        expect(faster.kilometerNumber, 4);
        expect(faster.splitPaceText, '4:42 /km');
        expect(faster.deltaSecondsVsAverage, -6);
        expect(faster.avgHeartRateBpm, 164);

        final slower = LiveSplitBannerData.fromSplit(
          split,
          sessionAveragePaceSeconds: 274,
        );
        expect(slower.deltaSecondsVsAverage, 8);

        final equal = LiveSplitBannerData.fromSplit(
          split,
          sessionAveragePaceSeconds: 282,
        );
        expect(equal.deltaSecondsVsAverage, 0);

        final noAvg = LiveSplitBannerData.fromSplit(split);
        expect(noAvg.deltaSecondsVsAverage, isNull);
      },
    );

    testWidgets('renders cleanly at 1.35x Dynamic Type without overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              backgroundColor: Colors.black,
              body: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: LiveSplitHudBanner(
                    data: LiveSplitBannerData(
                      kilometerNumber: 12,
                      splitPaceText: '4:42 /km',
                      deltaSecondsVsAverage: -6,
                      avgHeartRateBpm: 168,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('KM 12'), findsOneWidget);
      expect(find.text('4:42 /km'), findsOneWidget);
      expect(find.text('-6 s'), findsOneWidget);
      expect(find.text('168 bpm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
