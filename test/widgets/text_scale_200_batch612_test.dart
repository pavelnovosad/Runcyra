import 'dart:io';

import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';
import 'package:athletics_app/widgets/today/whoop_strain_recovery_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'WhoopStrainRecoveryCard scales cleanly at 200% text scale on 360px width',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final snapshot = WhoopBiometricsSnapshot(
        recoveryScore: 78,
        recoveryZone: WhoopRecoveryZone.green,
        hrvZScore: 0.6,
        rhrZScore: 0.3,
        todayHrv: 72,
        baselineHrvMean: 65,
        baselineHrvStd: 8,
        todayRhr: 51,
        baselineRhrMean: 53,
        baselineRhrStd: 2.5,
        todayRespiratoryRate: 14.2,
        baselineRespiratoryRateMean: 14.0,
        isSicknessWarning: false,
        sicknessWarningMessage: '',
        dayStrain: 14.6,
        strainTargetMin: 12.0,
        strainTargetMax: 16.0,
        sleepNeedMinutes: 480,
        actualSleepMinutes: 465,
        sleepPerformancePercent: 92,
        sleepDebtMinutes: 10,
        napMinutes: 0,
        calculatedAt: DateTime(2026, 12, 27),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: WhoopStrainRecoveryCard(biometrics: snapshot),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Batch 612 removes fixed text-clipping heights and FittedBox on Today/Map',
    () {
      final today = File(
        'lib/screens/today/apple_today_screen.dart',
      ).readAsStringSync();
      expect(today, isNot(contains('fit: BoxFit.scaleDown')));
      expect(
        today,
        isNot(contains('width: double.infinity,\n              height: 48,')),
      );
      expect(
        today,
        isNot(contains('height: 48,\n                    decoration:')),
      );
      expect(
        today,
        isNot(contains('height: 44,\n                    decoration:')),
      );

      final whoop = File(
        'lib/widgets/today/whoop_strain_recovery_card.dart',
      ).readAsStringSync();
      expect(whoop, contains('dialSize = 108.0 * textScale.clamp(1.0, 1.45)'));
      expect(whoop, contains('if (textScale > 1.3)'));

      final map = File('lib/screens/map/map_screen.dart').readAsStringSync();
      expect(map, isNot(contains('height: 46,')));
      expect(map, isNot(contains('_searchResults.length * 56.0')));
      expect(map, isNot(contains('fit: BoxFit.scaleDown')));
      expect(map, isNot(contains("tooltip: 'Vymazat'")));
    },
  );
}
