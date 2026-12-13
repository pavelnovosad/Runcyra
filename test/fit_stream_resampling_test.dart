import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/activity_import_service.dart';
import 'package:fit_tool/fit_tool.dart' as fit;
import 'package:flutter_test/flutter_test.dart';

/// Builds a FIT file whose record messages are [intervalSeconds] apart.
///
/// Real watches do exactly this: Garmin's "smart recording" spaces records out
/// instead of writing one per second, so treating a stream index as an elapsed
/// second stretches every split and every analysis window.
List<int> _buildFit({
  required int durationSeconds,
  required int intervalSeconds,
  required double distanceMetres,
  required double startHeartRate,
  required double endHeartRate,
}) {
  final start = DateTime.utc(2026, 3, 1, 6);
  final builder = fit.FitFileBuilder(autoDefine: true);

  builder.add(
    fit.FileIdMessage()
      ..type = fit.FileType.activity
      ..timeCreated = start.millisecondsSinceEpoch,
  );

  for (var second = 0; second <= durationSeconds; second += intervalSeconds) {
    final progress = second / durationSeconds;
    builder.add(
      fit.RecordMessage()
        ..timestamp = start
            .add(Duration(seconds: second))
            .millisecondsSinceEpoch
        ..distance = distanceMetres * progress
        ..heartRate =
            (startHeartRate + (endHeartRate - startHeartRate) * progress)
                .round()
        ..speed = distanceMetres / durationSeconds,
    );
  }

  builder.add(
    fit.SessionMessage()
      ..startTime = start.millisecondsSinceEpoch
      ..totalDistance = distanceMetres
      ..sport = fit.Sport.running,
  );

  return builder.build().toBytes();
}

void main() {
  final service = ActivityImportService();

  group('FIT streams', () {
    test(
      'records written every 5 s are resampled to one sample per second',
      () async {
        final parsed = await service.parseFitBytes(
          _buildFit(
            durationSeconds: 600,
            intervalSeconds: 5,
            distanceMetres: 2000,
            startHeartRate: 140,
            endHeartRate: 160,
          ),
          'smart-recording.fit',
        );

        expect(parsed, isNotNull);
        // 121 records in, 601 per-second samples out.
        expect(parsed!.distanceBySecond, hasLength(601));
        expect(parsed.heartRatesBySecond, hasLength(601));
        expect(parsed.duration.inSeconds, 600);
      },
    );

    test(
      'the resampled distance stream still ends at the real distance',
      () async {
        final parsed = await service.parseFitBytes(
          _buildFit(
            durationSeconds: 600,
            intervalSeconds: 5,
            distanceMetres: 2000,
            startHeartRate: 140,
            endHeartRate: 160,
          ),
          'smart-recording.fit',
        );

        expect(parsed!.distanceBySecond!.last, closeTo(2.0, 0.01));
        expect(parsed.distanceBySecond!.first, closeTo(0.0, 0.01));
      },
    );

    test('a value between two records is interpolated, not repeated', () async {
      final parsed = await service.parseFitBytes(
        _buildFit(
          durationSeconds: 600,
          intervalSeconds: 30,
          distanceMetres: 2000,
          startHeartRate: 140,
          endHeartRate: 160,
        ),
        'sparse.fit',
      );

      final heartRates = parsed!.heartRatesBySecond!;
      // Halfway through a 140 -> 160 ramp.
      expect(heartRates[300], closeTo(150, 2));
      // Between two records 30 s apart the value must move, not step.
      expect(heartRates[15], isNot(heartRates[0]));
    });

    test('a long recording gap is not bridged with invented motion', () async {
      // A watch that auto-pauses stops emitting records; a straight line across
      // the hole would show the athlete still moving while they stood still.
      final start = DateTime.utc(2026, 3, 1, 6);
      final builder = fit.FitFileBuilder(autoDefine: true);
      builder.add(
        fit.FileIdMessage()
          ..type = fit.FileType.activity
          ..timeCreated = start.millisecondsSinceEpoch,
      );

      void record(int second, double metres, int heartRate) {
        builder.add(
          fit.RecordMessage()
            ..timestamp = start
                .add(Duration(seconds: second))
                .millisecondsSinceEpoch
            ..distance = metres
            ..heartRate = heartRate
            ..speed = 3.3,
        );
      }

      // Ten minutes of running, a five-minute stop, ten more minutes.
      for (var second = 0; second <= 600; second += 5) {
        record(second, second * 3.3, 150);
      }
      for (var second = 900; second <= 1500; second += 5) {
        record(second, 1980 + (second - 900) * 3.3, 150);
      }
      builder.add(
        fit.SessionMessage()
          ..startTime = start.millisecondsSinceEpoch
          ..totalDistance = 3960
          ..sport = fit.Sport.running,
      );

      final parsed = await service.parseFitBytes(
        builder.build().toBytes(),
        'auto-pause.fit',
      );

      final distances = parsed!.distanceBySecond!;
      final speeds = parsed.speedBySecond!;

      // Distance holds instead of climbing through the stop.
      expect(distances[750], closeTo(distances[600], 0.01));
      // Speed reads "not moving" rather than a smooth 3.3 m/s.
      expect(speeds[750], 0);
      // And the run either side of the gap is untouched.
      expect(speeds[300], greaterThan(0));
      expect(speeds[1200], greaterThan(0));
    });

    test('the declared sport survives the resampling path', () async {
      final parsed = await service.parseFitBytes(
        _buildFit(
          durationSeconds: 600,
          intervalSeconds: 5,
          distanceMetres: 2000,
          startHeartRate: 140,
          endHeartRate: 160,
        ),
        'ride-named-file.fit',
      );

      expect(parsed!.activityType, ActivityType.running);
    });
  });
}
