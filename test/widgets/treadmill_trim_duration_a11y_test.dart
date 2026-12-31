import 'dart:io';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_trim_service.dart';
import 'package:athletics_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 842 trim dialog, duration wheel, and treadmill a11y (f3990800)', () {
    test(
      'ActivityTrimService throws typed ActivityTrimValidationException extending ArgumentError',
      () {
        final session = TrainingSession(
          id: 'b842-trim',
          dateTime: DateTime.utc(2026, 12, 30, 8, 0, 0),
          distance: 5.0,
          duration: const Duration(seconds: 120),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: [
            LatLng(latitude: 50.08, longitude: 14.43),
            LatLng(latitude: 50.081, longitude: 14.431),
            LatLng(latitude: 50.082, longitude: 14.432),
            LatLng(latitude: 50.083, longitude: 14.433),
          ],
        );

        expect(
          () => const ActivityTrimService().trimSession(
            session,
            trimStartSeconds: -1,
            trimEndSeconds: 0,
          ),
          throwsA(
            isA<ActivityTrimValidationException>().having(
              (e) => e.code,
              'code',
              ActivityTrimErrorCode.negativeTrim,
            ),
          ),
        );
        expect(
          () => const ActivityTrimService().trimSession(
            session,
            trimStartSeconds: 100,
            trimEndSeconds: 15,
          ),
          throwsA(
            isA<ActivityTrimValidationException>().having(
              (e) => e.code,
              'code',
              ActivityTrimErrorCode.durationTooShort,
            ),
          ),
        );
      },
    );

    test(
      'error color and shellMuted pass WCAG 2.2 AA contrast on white dialog surface',
      () {
        final errColor = AppTheme.resolveLightForeground(
          Colors.redAccent,
          AppTheme.shellSurface,
          minRatio: 4.5,
        );
        expect(
          AppTheme.contrastRatio(errColor, AppTheme.shellSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          AppTheme.contrastRatio(AppTheme.shellMuted, AppTheme.shellSurface),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test(
      'trim dialog, duration wheel, and treadmill deck wire WCAG 2.2 a11y fixes',
      () {
        final addEdit = File(
          'lib/screens/training/add_edit_training_session_screen.dart',
        ).readAsStringSync();
        expect(addEdit, contains('scrollable: true,'));
        expect(addEdit, contains('errorText: startFieldError,'));
        expect(addEdit, contains('errorText: endFieldError,'));
        expect(addEdit, contains('liveRegion: true,'));
        expect(addEdit, contains('itemExtent: wheelItemExtent,'));
        expect(addEdit, isNot(contains('itemExtent: 40,')));
        expect(addEdit, isNot(contains(': Colors.grey,')));
        expect(addEdit, contains(': AppTheme.shellMuted,'));
        expect(addEdit, contains('on ActivityTrimValidationException catch'));

        final recording = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          recording,
          contains("label: '\${'Belt speed'.tr(context)}: \$speedDisplay'"),
        );
        expect(
          recording,
          contains(
            "label:\n                          '\${'Incline'.tr(context)}: \${incline.toStringAsFixed(1)} %'",
          ),
        );
      },
    );
  });
}
