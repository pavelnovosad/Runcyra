import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/garmin_race_time_predictor_service.dart';

void main() {
  group('GarminRaceTimePredictorService Tests', () {
    test(
      'Empty sessions yield valid physiological predictions based on default baseline',
      () {
        final summary = GarminRaceTimePredictorService.instance.predict(
          allSessions: [],
        );

        expect(summary.effectiveVo2max, closeTo(47.5, 1.0));
        expect(summary.predictions.length, 4);

        // 5K prediction should be around 20-23 minutes for VO2max ~47.5
        expect(
          summary.fiveKm.predictedDuration.inMinutes,
          inInclusiveRange(18, 26),
        );

        // 10K prediction should be around 40-52 minutes
        expect(
          summary.tenKm.predictedDuration.inMinutes,
          inInclusiveRange(38, 55),
        );

        // Half marathon around 1h 28m - 1h 55m
        expect(summary.halfMarathon.predictedDuration.inHours, 1);

        // Marathon around 3h 10m - 4h 15m
        expect(
          summary.marathon.predictedDuration.inHours,
          inInclusiveRange(3, 4),
        );
      },
    );

    test(
      'Higher mileage runner benefits from lower fatigue exponent in marathon',
      () {
        final now = DateTime.now();
        // High volume runner: 4 runs of 15km each week for 4 weeks (60 km/week)
        final highVolumeSessions = <TrainingSession>[];
        for (int i = 0; i < 16; i++) {
          highVolumeSessions.add(
            TrainingSession(
              id: 's_$i',
              dateTime: now.subtract(Duration(days: i * 2)),
              distance: 15.0,
              duration: const Duration(minutes: 75),
              heartRateZone: 3,
              paceZone: 3,
              perceivedExertion: 6,
              averageHeartRate: 150,
              activityType: ActivityType.running,
            ),
          );
        }

        final summaryHigh = GarminRaceTimePredictorService.instance.predict(
          allSessions: highVolumeSessions,
          referenceDate: now,
        );

        expect(summaryHigh.recentWeeklyMileageKm, greaterThanOrEqualTo(50.0));
        expect(summaryHigh.marathon.predictedDuration.inMinutes, lessThan(240));
      },
    );

    test('Predicted time formatting produces clean readable clock strings', () {
      final summary = GarminRaceTimePredictorService.instance.predict(
        allSessions: [],
      );

      expect(summary.fiveKm.formattedTime, contains(':'));
      expect(summary.halfMarathon.formattedTime, contains(':'));
      expect(summary.fiveKm.formattedPace, contains('/km'));
    });
  });
}
