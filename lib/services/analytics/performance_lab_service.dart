import 'dart:math' as math;
import '../../models/user_profile.dart';

class RacePrediction {
  final String distanceLabel;
  final Duration predictedTime;
  final Duration averagePace;

  const RacePrediction({
    required this.distanceLabel,
    required this.predictedTime,
    required this.averagePace,
  });
}

class PerformanceLabService {
  PerformanceLabService._();
  static final PerformanceLabService instance = PerformanceLabService._();

  /// Estimates VDOT from a known race result using Jack Daniels formulas
  /// Distance is in meters, time in duration
  double calculateVDOT(double distanceMeters, Duration time) {
    final double minutes = time.inSeconds / 60.0;
    final double velocity = distanceMeters / minutes; // meters per minute

    // Daniels VO2 formula: VO2 = -4.60 + 0.182258 * v + 0.000104 * v^2
    final double vo2 =
        -4.60 + 0.182258 * velocity + 0.000104 * math.pow(velocity, 2);

    // Percent max VDOT for duration: %max = 0.8 + 0.298956 * e^(-0.1932605 * t) + 0.1894393 * e^(-0.012778 * t)
    final double percentMax =
        0.8 +
        0.298956 * math.exp(-0.1932605 * minutes) +
        0.1894393 * math.exp(-0.012778 * minutes);

    final double vdot = vo2 / percentMax;
    return double.parse(vdot.toStringAsFixed(2));
  }

  /// Predicts a race time for a new distance using Riegel's formula: T2 = T1 * (D2 / D1)^1.06
  Duration predictTimeRiegel({
    required double knownDistanceMeters,
    required Duration knownTime,
    required double targetDistanceMeters,
  }) {
    final double t1Seconds = knownTime.inSeconds.toDouble();
    final double t2Seconds =
        t1Seconds * math.pow(targetDistanceMeters / knownDistanceMeters, 1.06);
    return Duration(seconds: t2Seconds.round());
  }

  Duration? parsePerformance(String performance) {
    try {
      final normalized = performance
          .trim()
          .replaceAll(',', '.')
          .toLowerCase()
          .replaceAll('watts', '')
          .replaceAll('w', '')
          .trim();
      final parts = normalized.split(':');
      if (parts.length == 3) {
        final double seconds =
            double.parse(parts[0]) * 3600 +
            double.parse(parts[1]) * 60 +
            double.parse(parts[2]);
        return Duration(seconds: seconds.round());
      }
      if (parts.length == 2) {
        final double seconds =
            double.parse(parts[0]) * 60 + double.parse(parts[1]);
        return Duration(seconds: seconds.round());
      }
      final double? parsed = double.tryParse(normalized);
      if (parsed != null) {
        return Duration(seconds: parsed.round());
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Returns full suite of predicted times from the user profile records
  List<RacePrediction> getProjections(UserProfile profile) {
    // Locate the best personal record to use as baseline
    double baselineDistance = 5000.0;
    Duration baselineTime = const Duration(
      minutes: 22,
      seconds: 30,
    ); // Default placeholder

    final rec5k = profile.getRecordFor('5000m') ?? profile.getRecordFor('5K');
    final rec10k =
        profile.getRecordFor('10000m') ?? profile.getRecordFor('10K');
    final rec1500m = profile.getRecordFor('1500m');

    if (rec5k != null && rec5k.current != null) {
      final parsed = parsePerformance(rec5k.current!.performance);
      if (parsed != null) {
        baselineDistance = 5000.0;
        baselineTime = parsed;
      }
    } else if (rec10k != null && rec10k.current != null) {
      final parsed = parsePerformance(rec10k.current!.performance);
      if (parsed != null) {
        baselineDistance = 10000.0;
        baselineTime = parsed;
      }
    } else if (rec1500m != null && rec1500m.current != null) {
      final parsed = parsePerformance(rec1500m.current!.performance);
      if (parsed != null) {
        baselineDistance = 1500.0;
        baselineTime = parsed;
      }
    }

    final targets = [
      {'label': '1500m', 'meters': 1500.0},
      {'label': '3000m', 'meters': 3000.0},
      {'label': '5000m', 'meters': 5000.0},
      {'label': '10000m', 'meters': 10000.0},
      {'label': 'Half Marathon', 'meters': 21097.5},
      {'label': 'Marathon', 'meters': 42195.0},
    ];

    return targets.map((target) {
      final targetMeters = target['meters'] as double;
      final predicted = predictTimeRiegel(
        knownDistanceMeters: baselineDistance,
        knownTime: baselineTime,
        targetDistanceMeters: targetMeters,
      );
      final double pacePerKm = predicted.inSeconds / (targetMeters / 1000.0);
      return RacePrediction(
        distanceLabel: target['label'] as String,
        predictedTime: predicted,
        averagePace: Duration(seconds: pacePerKm.round()),
      );
    }).toList();
  }

  /// Calculates running power estimate in Watts.
  /// Standard GO-Power estimate: Power = Mass(kg) * Gravity(9.81) * Velocity(m/s) * (Effort + GradePct)
  double calculateRunningPower({
    required double weightKg,
    required double speedMps,
    double gradePct = 0.0,
    double runningEfficiency = 0.98,
  }) {
    if (speedMps <= 0) return 0.0;
    // Energetic cost of running on flat terrain is approx 0.98 J/kg/m
    final double flatCost = 0.98 * weightKg * speedMps;
    final double gradeIncline = gradePct > 0
        ? (gradePct / 100.0) * weightKg * 9.81 * speedMps
        : 0.0;
    final double rawPower = (flatCost + gradeIncline) / runningEfficiency;
    return double.parse(rawPower.toStringAsFixed(1));
  }
}
