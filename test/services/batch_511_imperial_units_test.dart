import 'package:athletics_app/models/live/live_runner_state.dart';
import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:athletics_app/widgets/activity/elevation_chart.dart';
import 'package:athletics_app/widgets/live/live_telemetry_hud.dart';
import 'package:athletics_app/widgets/training/live_split_hud_banner.dart';
import 'package:athletics_app/widgets/whoop/weekly_mileage_whoop_ring.dart';
import 'package:flutter/material.dart' hide Split;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final units = UnitPreferencesService.instance;

  setUp(() {
    units.isImperialNotifier.value = false;
  });

  tearDown(() {
    units.isImperialNotifier.value = false;
  });

  testWidgets('LiveSplitHudBanner switches between metric and imperial', (
    tester,
  ) async {
    const split = Split(
      number: 1,
      time: Duration(seconds: 240),
      distance: 1000,
      paceSecondsPerKm: 240,
    );

    final metricData = LiveSplitBannerData.fromSplit(split);
    expect(metricData.splitPaceText, '4:00 /km');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LiveSplitHudBanner(data: metricData)),
      ),
    );
    expect(find.text('KM 1'), findsOneWidget);
    expect(find.text('4:00 /km'), findsOneWidget);

    units.isImperialNotifier.value = true;
    final imperialData = LiveSplitBannerData.fromSplit(split);
    expect(imperialData.splitPaceText, contains('/mi'));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LiveSplitHudBanner(data: imperialData)),
      ),
    );
    expect(find.text('MI 1'), findsOneWidget);
    expect(find.textContaining('/mi'), findsOneWidget);
  });

  testWidgets('LiveTelemetryHud updates pace and distance for imperial mode', (
    tester,
  ) async {
    final state = LiveRunnerState(
      userId: 'u1',
      userName: 'Tester',
      latitude: 50.0,
      longitude: 14.0,
      paceSecondsPerKm: 300,
      currentStepName: 'Easy',
      totalDistanceMeters: 1609.344,
      elapsedSeconds: 483,
      timestamp: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LiveTelemetryHud(state: state)),
      ),
    );
    expect(find.text('/km'), findsOneWidget);
    expect(find.text('km'), findsOneWidget);
    expect(find.text('1.61'), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);

    units.isImperialNotifier.value = true;
    await tester.pump();

    expect(find.text('/mi'), findsOneWidget);
    expect(find.text('mi'), findsOneWidget);
    expect(find.text('1.00'), findsOneWidget);
    expect(find.text('8:03'), findsOneWidget);
  });

  testWidgets('WeeklyMileageWhoopRing converts km to mi in imperial mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WeeklyMileageWhoopRing(currentKm: 16.1, targetKm: 50.0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('km'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);

    units.isImperialNotifier.value = true;
    await tester.pumpAndSettle();

    expect(find.text('mi'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
  });

  testWidgets('ElevationChart formats distance and elevation in imperial', (
    tester,
  ) async {
    units.isImperialNotifier.value = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ElevationChart(elevationGain: 100, distance: 10)),
      ),
    );
    expect(find.text('328 ft'), findsOneWidget);
    expect(find.text('6.2 mi'), findsOneWidget);
  });
}
