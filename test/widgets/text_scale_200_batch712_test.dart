import 'dart:io';

import 'package:athletics_app/widgets/cyra/cyra_metric_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraMetricPill wraps cleanly without shrinking at 200% text scale on 320px width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: CyraMetricPill(
                  icon: Icons.directions_run_rounded,
                  label: 'Weekly Running Volume',
                  value: '142.8',
                  unit: 'km',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(FittedBox), findsNothing);
    },
  );

  test(
    'Batch 712 removes fixed-height button/input clipping and FittedBox across 11 critical files',
    () {
      final appleGoogle = File(
        'lib/widgets/auth/apple_google_sign_in_card.dart',
      ).readAsStringSync();
      expect(appleGoogle, contains('minHeight: 48'));
      expect(appleGoogle, isNot(contains('fit: BoxFit.scaleDown')));

      final onboarding = File(
        'lib/screens/setup/welcome_onboarding_screen.dart',
      ).readAsStringSync();
      expect(onboarding, contains('minHeight: 46'));

      final privacy = File(
        'lib/widgets/privacy/privacy_zone_settings_sheet.dart',
      ).readAsStringSync();
      expect(privacy, contains('minHeight: 46'));
      expect(privacy, contains('minHeight: 48'));

      final habit = File(
        'lib/widgets/whoop/habit_impact_journal_sheet.dart',
      ).readAsStringSync();
      expect(habit, contains('minHeight: 50'));

      final pace = File(
        'lib/widgets/training/pace_and_split_calculator_modal.dart',
      ).readAsStringSync();
      expect(pace, contains('minHeight: 52'));

      final rec = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(rec, contains('minHeight: 54'));

      final search = File(
        'lib/screens/social/athlete_search_screen.dart',
      ).readAsStringSync();
      expect(search, contains('minHeight: 44'));

      final paywall = File(
        'lib/widgets/premium/pro_paywall_sheet.dart',
      ).readAsStringSync();
      expect(paywall, isNot(contains('fit: BoxFit.scaleDown')));

      final profile = File(
        'lib/screens/profile_screen.dart',
      ).readAsStringSync();
      expect(profile, isNot(contains('fit: BoxFit.scaleDown')));

      final trainingLog = File(
        'lib/screens/training/training_log_screen.dart',
      ).readAsStringSync();
      expect(trainingLog, isNot(contains('fit: BoxFit.scaleDown')));

      final metricPill = File(
        'lib/widgets/cyra/cyra_metric_pill.dart',
      ).readAsStringSync();
      expect(metricPill, isNot(contains('fit: BoxFit.scaleDown')));
      expect(metricPill, contains('textScale > 1.3 ? 2 : 1'));
    },
  );
}
