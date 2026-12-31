import 'dart:io';

import 'package:athletics_app/screens/nutrition/barcode_scanner_screen.dart';
import 'package:athletics_app/screens/training/activity_recording_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RacePredictorScreen passes seconds/km directly without / 60.0 bug', () {
    final src = File(
      'lib/screens/training/race_predictor_screen.dart',
    ).readAsStringSync();
    expect(src, isNot(contains('plan.averagePaceSecondsPerKm / 60.0')));
    expect(
      src,
      contains(
        'initialTargetPace:\n                                      plan.averagePaceSecondsPerKm',
      ),
    );
  });

  test('ActivityRecordingScreen supports autoStart flag', () {
    const screen = ActivityRecordingScreen(autoStart: true);
    expect(screen.autoStart, isTrue);
    const defaultScreen = ActivityRecordingScreen();
    expect(defaultScreen.autoStart, isFalse);
  });

  test('BarcodeScannerScreen supports enableInlineLog flag', () {
    const screen = BarcodeScannerScreen(enableInlineLog: true);
    expect(screen.enableInlineLog, isTrue);
    const defaultScreen = BarcodeScannerScreen();
    expect(defaultScreen.enableInlineLog, isFalse);
  });

  test(
    'AppleTodayScreen wires direct Start Run, Run Setup, and persistent Undo snackbar',
    () {
      final src = File(
        'lib/screens/today/apple_today_screen.dart',
      ).readAsStringSync();
      expect(src, contains('autoStart: true,'));
      expect(src, contains('_TodayQuickFuelCard('));
      expect(src, contains("title: 'Run Setup'.tr(context),"));
      expect(src, contains('duration: const Duration(days: 1),'));
    },
  );
}
