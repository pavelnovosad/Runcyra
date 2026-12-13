import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/training/session_heart_rate_backfill_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = SessionHeartRateBackfillService();
  final start = DateTime(2026, 3, 1, 7);

  TrainingSession recorded({
    Duration duration = const Duration(minutes: 40),
    List<double>? heartRateBySecond,
    double? averageHeartRate,
  }) {
    return TrainingSession(
      id: 'recorded',
      dateTime: start,
      distance: 8,
      duration: duration,
      heartRateZone: 2,
      paceZone: 3,
      perceivedExertion: 5,
      activityType: ActivityType.running,
      heartRateBySecond: heartRateBySecond,
      averageHeartRate: averageHeartRate,
    );
  }

  List<HeartRateSample> samplesEvery(
    int seconds, {
    required int total,
    required double bpm,
  }) {
    return <HeartRateSample>[
      for (var i = 0; i < total; i++)
        HeartRateSample(
          timestamp: start.add(Duration(seconds: i * seconds)),
          bpm: bpm,
        ),
    ];
  }

  group('applySamples', () {
    test('attaches a per-second series covering the whole session', () {
      final session = recorded();

      final enriched = service.applySamples(
        session,
        samplesEvery(30, total: 81, bpm: 150),
      );

      expect(enriched.heartRateBySecond, hasLength(2401));
      expect(enriched.averageHeartRate, closeTo(150, 1));
      expect(enriched.maxHeartRate, closeTo(150, 1));
    });

    test('interpolates between samples rather than stepping', () {
      final session = recorded();
      final ramping = <HeartRateSample>[
        for (var i = 0; i <= 40; i++)
          HeartRateSample(
            timestamp: start.add(Duration(seconds: i * 60)),
            bpm: 130 + i.toDouble(),
          ),
      ];

      final enriched = service.applySamples(session, ramping);
      final series = enriched.heartRateBySecond!;

      expect(series.first, closeTo(130, 0.5));
      expect(series[30], closeTo(130.5, 0.5));
      expect(series[60], closeTo(131, 0.5));
    });

    test('recomputes the training zone from the athlete\'s own zones', () {
      final session = recorded();

      final enriched = service.applySamples(
        session,
        samplesEvery(30, total: 81, bpm: 160),
        zoneConfig: UserZoneConfig.withDefaults(maxHR: 190),
      );

      // 160 bpm falls inside the default zone 4 (152-171).
      expect(enriched.heartRateZone, 4);
    });

    test('never overwrites heart-rate data the session already has', () {
      final session = recorded(
        heartRateBySecond: <double>[120, 121, 122],
        averageHeartRate: 121,
      );

      final enriched = service.applySamples(
        session,
        samplesEvery(30, total: 81, bpm: 170),
      );

      expect(enriched.heartRateBySecond, hasLength(3));
      expect(enriched.averageHeartRate, 121);
    });

    test('ignores samples that only cover a fraction of the session', () {
      final session = recorded();

      // Ten samples inside the first two minutes of a 40-minute run.
      final enriched = service.applySamples(
        session,
        samplesEvery(12, total: 10, bpm: 150),
      );

      expect(enriched.heartRateBySecond, isNull);
    });

    test('drops implausible sensor values', () {
      final session = recorded();
      final broken = <HeartRateSample>[
        for (var i = 0; i < 81; i++)
          HeartRateSample(
            timestamp: start.add(Duration(seconds: i * 30)),
            bpm: 400,
          ),
      ];

      expect(service.applySamples(session, broken).heartRateBySecond, isNull);
    });

    test('ignores samples recorded outside the session window', () {
      final session = recorded();
      final wrongDay = <HeartRateSample>[
        for (var i = 0; i < 81; i++)
          HeartRateSample(
            timestamp: start.subtract(Duration(days: 1, seconds: i * 30)),
            bpm: 150,
          ),
      ];

      expect(service.applySamples(session, wrongDay).heartRateBySecond, isNull);
    });

    test('leaves very short sessions alone', () {
      final session = recorded(duration: const Duration(seconds: 30));

      expect(
        service
            .applySamples(session, samplesEvery(5, total: 7, bpm: 150))
            .heartRateBySecond,
        isNull,
      );
    });
  });
}
