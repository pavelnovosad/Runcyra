import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/activity/activity_storytelling_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivityStorytellingService', () {
    test('builds race pacing readout from kilometer-based distance series', () {
      final service = ActivityStorytellingService();

      final summary = service.build(
        _session(
          distance: 5,
          duration: const Duration(minutes: 19, seconds: 55),
          movingTime: const Duration(minutes: 19, seconds: 55),
          perceivedExertion: 9,
          heartRateZone: 4,
          race: true,
          notes: '5k race',
          distanceBySecond: _distanceSeriesFromKmSplits(const <int>[
            220,
            235,
            240,
            245,
            255,
          ]),
        ),
      );

      expect(summary.label, 'Race readout');
      expect(summary.carryoverLabel, '5 km');
      expect(summary.recoveryLabel, 'Protect after race');
      expect(summary.meaningHeadline, contains('pacing leaked'));
      expect(summary.tomorrowHeadline, contains('Tomorrow needs recovery'));
      expect(summary.raceAnalysis, isNotNull);
      expect(summary.raceAnalysis!.startedTooFast, isTrue);
      expect(summary.raceAnalysis!.fadedLate, isTrue);
    });

    test('marks long aerobic work as an endurance deposit', () {
      final service = ActivityStorytellingService();

      final summary = service.build(
        _session(
          distance: 18.4,
          duration: const Duration(hours: 1, minutes: 38),
          movingTime: const Duration(hours: 1, minutes: 35),
          perceivedExertion: 6,
          heartRateZone: 3,
        ),
      );

      expect(summary.label, 'Aerobic deposit');
      expect(summary.recoveryLabel, 'Protect freshness');
      expect(summary.meaningBody, contains('durability'));
      expect(summary.tomorrowBody, contains('actually lands'));
    });

    test('keeps high-intent non-race sessions focused on reset', () {
      final service = ActivityStorytellingService();

      final summary = service.build(
        _session(
          distance: 7.5,
          duration: const Duration(minutes: 42),
          movingTime: const Duration(minutes: 41),
          perceivedExertion: 8,
          heartRateZone: 4,
          tag: 'Tempo progression',
        ),
      );

      expect(summary.label, 'Quality signal');
      expect(summary.recoveryLabel, 'Protect quality');
      expect(summary.meaningHeadline, contains('high-intent'));
      expect(summary.tomorrowBody, contains('protect quality'));
    });
  });
}

TrainingSession _session({
  required double distance,
  required Duration duration,
  required Duration movingTime,
  required int perceivedExertion,
  required int heartRateZone,
  bool race = false,
  String? notes,
  String? tag,
  List<double>? distanceBySecond,
}) {
  return TrainingSession(
    id: 'session-$distance-$perceivedExertion-${race ? 1 : 0}',
    dateTime: DateTime(2026, 5, 22),
    distance: distance,
    duration: duration,
    movingTime: movingTime,
    heartRateZone: heartRateZone,
    paceZone: 3,
    perceivedExertion: perceivedExertion,
    notes: notes,
    trainingTag: tag,
    activityType: ActivityType.running,
    isRace: race,
    distanceBySecond: distanceBySecond,
  );
}

List<double> _distanceSeriesFromKmSplits(List<int> splitSeconds) {
  final series = <double>[0];
  var cumulativeKm = 0.0;

  for (final splitSecondsValue in splitSeconds) {
    for (var second = 1; second <= splitSecondsValue; second++) {
      series.add(cumulativeKm + (second / splitSecondsValue));
    }
    cumulativeKm += 1.0;
  }

  return series;
}
