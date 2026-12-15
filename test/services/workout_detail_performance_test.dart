import 'dart:math' as math;

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/training_session_detail_screen.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/training/best_efforts_calculator.dart';
import 'package:athletics_app/services/training/route_fingerprint_matcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

TrainingSession _buildSampleWorkout({bool includeRoute = true}) {
  final route = includeRoute
      ? List<LatLng>.generate(
          40,
          (i) => LatLng(
            latitude: 50.0755 + i * 0.0005,
            longitude: 14.4378 + math.sin(i * 0.2) * 0.0002,
          ),
        )
      : null;
  final distances = List<double>.generate(600, (i) => i * 3.5);
  final heartRates = List<double>.generate(600, (i) => 142.0 + (i % 20));
  final paces = List<double>.generate(600, (i) => 4.6);

  return TrainingSession(
    id: 'perf-detail-workout-1',
    dateTime: DateTime(2026, 12, 10, 7, 15),
    distance: 2.1,
    duration: const Duration(minutes: 10),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
    averageHeartRate: 152,
    maxHeartRate: 170,
    averagePace: 4.76,
    elevationGain: 24,
    route: route,
    distanceBySecond: distances,
    heartRateBySecond: heartRates,
    paceBySecond: paces,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MapService.clearCache();
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
  });

  test(
    'BestEffortsCalculator with persist=false computes without writing SharedPreferences',
    () async {
      final session = _buildSampleWorkout();
      final efforts = await BestEffortsCalculator.calculateEffortsForSession(
        session,
        persist: false,
      );

      expect(efforts, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('runcyra_all_time_best_efforts_v1'), isNull);
    },
  );

  test(
    'RouteFingerprintMatcher with persist=false matches without writing SharedPreferences',
    () async {
      final session = _buildSampleWorkout();
      final cluster = await RouteFingerprintMatcher.matchOrClusterSession(
        session,
        persist: false,
      );

      expect(cluster.effortsList, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('runcyra_matched_route_clusters_v1'), isNull);
    },
  );

  testWidgets(
    'Opening TrainingSessionDetailScreen performs zero SharedPreferences route/effort/cluster writes',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = _buildSampleWorkout(includeRoute: false);
      await tester.pumpWidget(
        MaterialApp(home: TrainingSessionDetailScreen(session: session)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('gps_routes'), isNull);
      expect(prefs.getString('runcyra_all_time_best_efforts_v1'), isNull);
      expect(prefs.getString('runcyra_matched_route_clusters_v1'), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
