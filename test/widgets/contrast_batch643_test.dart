import 'dart:io';

import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';
import 'package:athletics_app/theme/app_theme.dart';
import 'package:athletics_app/widgets/cyra/cyra_metric_pill.dart';
import 'package:athletics_app/widgets/cyra/cyra_progress.dart';
import 'package:athletics_app/widgets/cyra/cyra_switch.dart';
import 'package:athletics_app/widgets/today/whoop_strain_recovery_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppTheme.accessibleGreen meets WCAG 2.2 AA on light surfaces', () {
    expect(
      AppTheme.contrastRatio(AppTheme.accessibleGreen, Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      AppTheme.contrastRatio(
        AppTheme.accessibleGreen,
        AppTheme.shellBackground,
      ),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('SettingsScreen has zero #34C759 CyraSwitch overrides or SnackBars', () {
    final src = File(
      'lib/screens/profile/settings_screen.dart',
    ).readAsStringSync();
    expect(src, isNot(contains('activeColor: const Color(0xFF34C759)')));
    expect(src, isNot(contains('backgroundColor: const Color(0xFF34C759)')));
  });

  testWidgets('CyraSwitch guards low-contrast activeColor overrides', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CyraSwitch(
            value: true,
            activeColor: Color(0xFF34C759),
            onChanged: _noop,
          ),
        ),
      ),
    );
    final sw = tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch));
    expect(sw.activeTrackColor, isNotNull);
    expect(
      AppTheme.contrastRatio(sw.activeTrackColor!, Colors.white),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      AppTheme.contrastRatio(sw.activeTrackColor!, AppTheme.shellBackground),
      greaterThanOrEqualTo(3.0),
    );
  });

  testWidgets(
    'CyraProgressBar guards custom accents and renders bordered light track',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: CyraProgressBar(
                progress: 0.6,
                accent: Color(0xFFFFD60A),
                label: 'Load',
                trailingLabel: '60%',
                animate: false,
              ),
            ),
          ),
        ),
      );
      final labelText = tester.widget<Text>(find.text('60%'));
      expect(
        AppTheme.contrastRatio(labelText.style!.color!, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        AppTheme.contrastRatio(
          labelText.style!.color!,
          AppTheme.shellBackground,
        ),
        greaterThanOrEqualTo(4.5),
      );

      final track = tester
          .widgetList<Container>(find.byType(Container))
          .firstWhere((c) {
            final d = c.decoration;
            return d is BoxDecoration && d.color == const Color(0xFFE5E5EA);
          });
      final trackDec = track.decoration! as BoxDecoration;
      final trackBorder = trackDec.border! as Border;
      expect(
        AppTheme.contrastRatio(trackBorder.top.color, Colors.white),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        AppTheme.contrastRatio(trackBorder.top.color, AppTheme.shellBackground),
        greaterThanOrEqualTo(3.0),
      );

      final fill = tester
          .widgetList<Container>(find.byType(Container))
          .firstWhere((c) {
            final d = c.decoration;
            return d is BoxDecoration && d.gradient is LinearGradient;
          });
      final grad =
          (fill.decoration! as BoxDecoration).gradient! as LinearGradient;
      for (final color in grad.colors) {
        expect(
          AppTheme.contrastRatio(color, const Color(0xFFE5E5EA)),
          greaterThanOrEqualTo(3.0),
        );
      }
    },
  );

  testWidgets(
    'CyraMetricPill guards custom accent and uses accessible interactive border',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraMetricPill(
              value: '172',
              unit: 'spm',
              icon: Icons.speed,
              accent: const Color(0xFFFFD60A),
              onTap: () {},
            ),
          ),
        ),
      );
      final unitText = tester.widget<Text>(find.text('spm'));
      expect(
        AppTheme.contrastRatio(unitText.style!.color!, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.speed));
      final iconBg = Color.alphaBlend(
        const Color(0xFFFFD60A).withValues(alpha: 0.16),
        Colors.white,
      );
      expect(
        AppTheme.contrastRatio(icon.color!, iconBg),
        greaterThanOrEqualTo(3.0),
      );

      final pill = tester
          .widgetList<Container>(find.byType(Container))
          .firstWhere((c) {
            final d = c.decoration;
            return d is BoxDecoration && d.color == Colors.white;
          });
      final pillBorder = (pill.decoration! as BoxDecoration).border! as Border;
      expect(
        AppTheme.contrastRatio(pillBorder.top.color, Colors.white),
        greaterThanOrEqualTo(3.0),
      );
    },
  );

  testWidgets(
    'WhoopStrainRecoveryCard recovery pills pass WCAG 4.5:1 for all zones',
    (tester) async {
      for (final zone in WhoopRecoveryZone.values) {
        final bio = WhoopBiometricsSnapshot(
          recoveryScore: zone == WhoopRecoveryZone.green
              ? 88
              : (zone == WhoopRecoveryZone.yellow ? 55 : 22),
          recoveryZone: zone,
          hrvZScore: 0.5,
          rhrZScore: 0.2,
          todayHrv: 65,
          baselineHrvMean: 60,
          baselineHrvStd: 8,
          todayRhr: 52,
          baselineRhrMean: 54,
          baselineRhrStd: 3,
          todayRespiratoryRate: 14.5,
          baselineRespiratoryRateMean: 14.2,
          isSicknessWarning: false,
          sicknessWarningMessage: null,
          dayStrain: 10.5,
          strainTargetMin: 8,
          strainTargetMax: 14,
          sleepNeedMinutes: 480,
          actualSleepMinutes: 420,
          sleepPerformancePercent: 82,
          sleepDebtMinutes: 30,
          napMinutes: 0,
          calculatedAt: DateTime(2026, 1, 1),
          hasSufficientData: true,
        );
        final zoneBaseColor = switch (zone) {
          WhoopRecoveryZone.green => const Color(0xFF15803D),
          WhoopRecoveryZone.yellow => const Color(0xFFB45309),
          WhoopRecoveryZone.red => const Color(0xFFB91C1C),
        };
        final pillBg = Color.alphaBlend(
          zoneBaseColor.withValues(alpha: 0.12),
          Colors.white,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: WhoopStrainRecoveryCard(biometrics: bio),
              ),
            ),
          ),
        );
        final text = tester.widget<Text>(
          find.text('${bio.recoveryScore}% REC'),
        );
        expect(
          AppTheme.contrastRatio(text.style!.color!, pillBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Zone $zone pill text contrast failed against $pillBg',
        );
      }
    },
  );
}

void _noop(bool _) {}
