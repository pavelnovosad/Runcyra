import 'dart:math' as math;
import 'sovereign_master_sports_science_engine_service.dart';

/// Single metabolic data point across a graded workout or ramp test stage.
class MetabolicDataPoint {
  final double speedKmh;
  final double heartRateBpm;
  final double minuteVentilationLmin; // VE (L/min)
  final double breathingRateBpm; // BR (breaths/min)
  final double tidalVolumeLiters; // Vt (L)
  final double vo2MlKgMin; // Oxygen consumption (ml/kg/min)
  final double rer; // Respiratory Exchange Ratio (VCO2 / VO2)
  final double fatOxidationGramsPerHour; // g/h
  final double choOxidationGramsPerHour; // g/h
  final double fatPercent; // % of caloric expenditure from fat
  final double choPercent; // % of caloric expenditure from CHO
  final double secondDerivativeVe; // d^2(VE) / dv^2
  final double? lactateMmolL; // Estimated or sampled blood lactate

  const MetabolicDataPoint({
    required this.speedKmh,
    required this.heartRateBpm,
    required this.minuteVentilationLmin,
    required this.breathingRateBpm,
    required this.tidalVolumeLiters,
    required this.vo2MlKgMin,
    required this.rer,
    required this.fatOxidationGramsPerHour,
    required this.choOxidationGramsPerHour,
    required this.fatPercent,
    required this.choPercent,
    this.secondDerivativeVe = 0.0,
    this.lactateMmolL,
  });

  String get paceMinPerKm {
    if (speedKmh <= 0.1) return '--:--';
    final secPerKm = (3600.0 / speedKmh).round();
    final m = secPerKm ~/ 60;
    final s = secPerKm % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
    'speedKmh': (speedKmh * 100).round() / 100,
    'paceMinPerKm': paceMinPerKm,
    'heartRateBpm': heartRateBpm.round(),
    'minuteVentilationLmin': (minuteVentilationLmin * 10).round() / 10,
    'breathingRateBpm': (breathingRateBpm * 10).round() / 10,
    'tidalVolumeLiters': (tidalVolumeLiters * 100).round() / 100,
    'vo2MlKgMin': (vo2MlKgMin * 10).round() / 10,
    'rer': (rer * 1000).round() / 1000,
    'fatOxidationGramsPerHour': (fatOxidationGramsPerHour * 10).round() / 10,
    'choOxidationGramsPerHour': (choOxidationGramsPerHour * 10).round() / 10,
    'fatPercent': (fatPercent * 10).round() / 10,
    'choPercent': (choPercent * 10).round() / 10,
    'secondDerivativeVe': (secondDerivativeVe * 100).round() / 100,
    if (lactateMmolL != null) 'lactateMmolL': (lactateMmolL! * 10).round() / 10,
  };
}

/// Specific detected ventilatory threshold landmark (VT1 or VT2).
class ThresholdPoint {
  final String label; // "VT1" or "VT2"
  final String title; // e.g. "Aerobní strop (VT1)" or "Anaerobní práh (VT2)"
  final double speedKmh;
  final String paceMinPerKm;
  final double heartRateBpm;
  final double minuteVentilationLmin;
  final double vo2MlKgMin;
  final double rer;
  final double fatOxidationGramsPerHour;
  final double choOxidationGramsPerHour;
  final double fatPercent;
  final double choPercent;
  final double curvaturePeak; // Peak 2nd derivative value

  const ThresholdPoint({
    required this.label,
    required this.title,
    required this.speedKmh,
    required this.paceMinPerKm,
    required this.heartRateBpm,
    required this.minuteVentilationLmin,
    required this.vo2MlKgMin,
    required this.rer,
    required this.fatOxidationGramsPerHour,
    required this.choOxidationGramsPerHour,
    required this.fatPercent,
    required this.choPercent,
    required this.curvaturePeak,
  });

  Map<String, dynamic> toJson() => {
    'label': label,
    'title': title,
    'speedKmh': (speedKmh * 100).round() / 100,
    'paceMinPerKm': paceMinPerKm,
    'heartRateBpm': heartRateBpm.round(),
    'minuteVentilationLmin': (minuteVentilationLmin * 10).round() / 10,
    'vo2MlKgMin': (vo2MlKgMin * 10).round() / 10,
    'rer': (rer * 1000).round() / 1000,
    'fatOxidationGramsPerHour': (fatOxidationGramsPerHour * 10).round() / 10,
    'choOxidationGramsPerHour': (choOxidationGramsPerHour * 10).round() / 10,
    'fatPercent': (fatPercent * 10).round() / 10,
    'choPercent': (choPercent * 10).round() / 10,
    'curvaturePeak': (curvaturePeak * 100).round() / 100,
  };
}

/// Comprehensive Athlete Metabolic & Ventilatory Profile Certificate
class VentilatoryThresholdProfile {
  final ThresholdPoint vt1;
  final ThresholdPoint vt2;
  final MetabolicDataPoint fatMax;
  final double vitalCapacityLiters;
  final double maxMinuteVentilationLmin;
  final double vo2MaxMlKgMin;
  final String recommendation;
  final List<MetabolicDataPoint> fittedCurve;
  final Map<String, dynamic> rawAuditPayload;

  const VentilatoryThresholdProfile({
    required this.vt1,
    required this.vt2,
    required this.fatMax,
    required this.vitalCapacityLiters,
    required this.maxMinuteVentilationLmin,
    required this.vo2MaxMlKgMin,
    required this.recommendation,
    required this.fittedCurve,
    required this.rawAuditPayload,
  });

  Map<String, dynamic> toJson() => {
    'vt1': vt1.toJson(),
    'vt2': vt2.toJson(),
    'fatMax': fatMax.toJson(),
    'vitalCapacityLiters': (vitalCapacityLiters * 100).round() / 100,
    'maxMinuteVentilationLmin': (maxMinuteVentilationLmin * 10).round() / 10,
    'vo2MaxMlKgMin': (vo2MaxMlKgMin * 10).round() / 10,
    'recommendation': recommendation,
    'curveCount': fittedCurve.length,
    'audit': rawAuditPayload,
  };
}

/// Natural Cubic Spline interpolator for continuous curvature & derivatives.
class NaturalCubicSpline {
  final List<double> x;
  final List<double> y;
  final List<double> a;
  final List<double> b;
  final List<double> c;
  final List<double> d;

  NaturalCubicSpline._({
    required this.x,
    required this.y,
    required this.a,
    required this.b,
    required this.c,
    required this.d,
  });

  /// Fits a natural cubic spline through points (x, y) with x strictly increasing.
  factory NaturalCubicSpline.fit(List<double> xVals, List<double> yVals) {
    if (xVals.length != yVals.length || xVals.length < 3) {
      throw ArgumentError(
        'At least 3 strictly increasing points required for cubic spline.',
      );
    }

    final n = xVals.length;
    final h = List<double>.filled(n - 1, 0.0);
    for (int i = 0; i < n - 1; i++) {
      h[i] = xVals[i + 1] - xVals[i];
      if (h[i] <= 0) {
        throw ArgumentError(
          'x coordinates must be strictly increasing: ${xVals[i]} >= ${xVals[i + 1]}',
        );
      }
    }

    final alpha = List<double>.filled(n - 1, 0.0);
    for (int i = 1; i < n - 1; i++) {
      alpha[i] =
          (3.0 / h[i]) * (yVals[i + 1] - yVals[i]) -
          (3.0 / h[i - 1]) * (yVals[i] - yVals[i - 1]);
    }

    final l = List<double>.filled(n, 1.0);
    final mu = List<double>.filled(n, 0.0);
    final z = List<double>.filled(n, 0.0);

    for (int i = 1; i < n - 1; i++) {
      l[i] = 2.0 * (xVals[i + 1] - xVals[i - 1]) - (h[i - 1] * mu[i - 1]);
      mu[i] = h[i] / l[i];
      z[i] = (alpha[i] - (h[i - 1] * z[i - 1])) / l[i];
    }

    final cCoeff = List<double>.filled(n, 0.0);
    final bCoeff = List<double>.filled(n - 1, 0.0);
    final dCoeff = List<double>.filled(n - 1, 0.0);
    final aCoeff = List<double>.from(yVals);

    for (int j = n - 2; j >= 0; j--) {
      cCoeff[j] = z[j] - (mu[j] * cCoeff[j + 1]);
      bCoeff[j] =
          ((yVals[j + 1] - yVals[j]) / h[j]) -
          (h[j] * (cCoeff[j + 1] + 2.0 * cCoeff[j]) / 3.0);
      dCoeff[j] = (cCoeff[j + 1] - cCoeff[j]) / (3.0 * h[j]);
    }

    return NaturalCubicSpline._(
      x: List<double>.from(xVals),
      y: List<double>.from(yVals),
      a: aCoeff,
      b: bCoeff,
      c: cCoeff,
      d: dCoeff,
    );
  }

  int _findSegment(double xVal) {
    if (xVal <= x.first) return 0;
    if (xVal >= x.last) return x.length - 2;
    int low = 0;
    int high = x.length - 2;
    while (low <= high) {
      final mid = (low + high) ~/ 2;
      if (xVal < x[mid]) {
        high = mid - 1;
      } else if (xVal > x[mid + 1]) {
        low = mid + 1;
      } else {
        return mid;
      }
    }
    return low.clamp(0, x.length - 2);
  }

  /// Evaluates S(x)
  double evaluate(double xVal) {
    final i = _findSegment(xVal);
    final dx = xVal - x[i];
    return a[i] + (b[i] * dx) + (c[i] * dx * dx) + (d[i] * dx * dx * dx);
  }

  /// Evaluates 1st derivative: S'(x) = b_i + 2 c_i dx + 3 d_i dx^2
  double evaluateFirstDerivative(double xVal) {
    final i = _findSegment(xVal);
    final dx = xVal - x[i];
    return b[i] + (2.0 * c[i] * dx) + (3.0 * d[i] * dx * dx);
  }

  /// Evaluates 2nd derivative: S''(x) = 2 c_i + 6 d_i dx
  double evaluateSecondDerivative(double xVal) {
    final i = _findSegment(xVal);
    final dx = xVal - x[i];
    return (2.0 * c[i]) + (6.0 * d[i] * dx);
  }
}

/// Sovereign Virtual Ventilatory & Metabolic Threshold Engine
///
/// High-precision athletic physiological computation inspired by TYMEWEAR & Wasserman spiroergometry:
/// 1. ECG-Derived Respiration (EDR): Reconstructs breath frequency (BR) from R-R interval RSA modulation.
/// 2. Virtual Minute Ventilation (VE = BR * Vt) scaled via biometric Vital Capacity.
/// 3. Spline second-derivative non-linear inflection detection for VT1 (Aerobic Ceiling) & VT2 (Anaerobic Threshold).
/// 4. Frayn & Mader stoichiometric substrate oxidation (Fat vs Carbohydrates in g/hour).
/// 5. Post-Quantum / HMAC-SHA256 payload signing for data authenticity.
class VentilatoryThresholdEngineService {
  static const String engineSecret =
      'PQC_SOVEREIGN_VENTILATORY_THRESHOLD_KEY_2026_SECRET';

  /// Reconstructs respiration parameters from R-R intervals using ECG-Derived Respiration (EDR).
  ///
  /// [rrIntervalsMs]: Consecutive heart beat durations in milliseconds.
  /// [runnerHeightCm]: Athlete height in cm (e.g. 180.0 cm).
  /// [runnerAgeYears]: Athlete age in years (e.g. 28).
  /// [runnerGender]: 'MALE' or 'FEMALE'.
  /// [currentHeartRateBpm]: Instantaneous or average heart rate.
  /// [restingHeartRateBpm]: Athlete resting heart rate (default 45).
  /// [maxHeartRateBpm]: Athlete maximal heart rate (default 190).
  static Map<String, double> estimateEdrVentilation({
    required List<double> rrIntervalsMs,
    required double runnerHeightCm,
    required int runnerAgeYears,
    String runnerGender = 'MALE',
    required double currentHeartRateBpm,
    double restingHeartRateBpm = 45.0,
    double maxHeartRateBpm = 190.0,
  }) {
    // 1. Vital Capacity (VC) estimation from height, age, and sex (Baldwin / Quanjer spirometry reference)
    final isMale = runnerGender.toUpperCase() == 'MALE';
    double vitalCapacityL;
    if (isMale) {
      vitalCapacityL =
          (0.052 * runnerHeightCm) - (0.022 * runnerAgeYears) - 3.60;
    } else {
      vitalCapacityL =
          (0.041 * runnerHeightCm) - (0.018 * runnerAgeYears) - 2.69;
    }
    vitalCapacityL = vitalCapacityL.clamp(2.5, 7.5);

    // 2. Relative exertion intensity (%HRR)
    final hrReserve = math.max(1.0, maxHeartRateBpm - restingHeartRateBpm);
    final intensityHrr =
        ((currentHeartRateBpm - restingHeartRateBpm) / hrReserve).clamp(
          0.05,
          1.0,
        );

    // 3. EDR Breathing Rate (BR in breaths/min) from RSA modulation
    double breathingRateBpm = 14.0; // Baseline rest default

    if (rrIntervalsMs.length >= 6) {
      // Find peak-to-trough respiratory sinus arrhythmia cycles in RR tachogram
      final smoothed = <double>[];
      for (int i = 0; i < rrIntervalsMs.length; i++) {
        double sum = 0.0;
        int count = 0;
        for (
          int k = math.max(0, i - 1);
          k <= math.min(rrIntervalsMs.length - 1, i + 1);
          k++
        ) {
          sum += rrIntervalsMs[k];
          count++;
        }
        smoothed.add(sum / count);
      }

      int directionChanges = 0;
      double totalWindowDurationMs = 0.0;
      for (int i = 1; i < smoothed.length - 1; i++) {
        final isLocalMin =
            smoothed[i] < smoothed[i - 1] && smoothed[i] <= smoothed[i + 1];
        final isLocalMax =
            smoothed[i] > smoothed[i - 1] && smoothed[i] >= smoothed[i + 1];
        if (isLocalMin || isLocalMax) {
          directionChanges++;
        }
        totalWindowDurationMs += rrIntervalsMs[i];
      }

      final estimatedCycles = directionChanges / 2.0;
      if (totalWindowDurationMs > 2000.0 && estimatedCycles >= 1.0) {
        final durationMinutes = totalWindowDurationMs / 60000.0;
        final rawRate = estimatedCycles / durationMinutes;
        // Clamp exercise breathing rate between 12 breaths/min (rest) and 70 breaths/min (sprint hyperventilation)
        breathingRateBpm = rawRate.clamp(12.0, 70.0);
      } else {
        // Biomechanical fallback coupling: breathing rate naturally scales with %HRR
        breathingRateBpm = 14.0 + (intensityHrr * 44.0);
      }
    } else {
      // Fallback if RR array too small
      breathingRateBpm = 14.0 + (intensityHrr * 44.0);
    }

    // 4. Dynamic Tidal Volume (Vt): expands from baseline 0.8 L up to 0.50 * VC
    final maxTidalVolumeL = 0.50 * vitalCapacityL;
    const baseTidalVolumeL = 0.80;
    // Sigmoidal expansion with intensity
    final expansionFactor = (1.0 - math.exp(-2.8 * intensityHrr));
    final tidalVolumeL =
        baseTidalVolumeL +
        ((maxTidalVolumeL - baseTidalVolumeL) * expansionFactor);

    // 5. Minute Ventilation: VE = BR * Vt (L/min)
    final minuteVentilationLmin = breathingRateBpm * tidalVolumeL;

    return {
      'breathingRateBpm': (breathingRateBpm * 10).round() / 10,
      'tidalVolumeLiters': (tidalVolumeL * 100).round() / 100,
      'minuteVentilationLmin': (minuteVentilationLmin * 10).round() / 10,
      'vitalCapacityLiters': (vitalCapacityL * 100).round() / 100,
      'intensityHrr': (intensityHrr * 1000).round() / 1000,
    };
  }

  /// Calculates real-time substrate oxidation (Fat vs Carbohydrates in g/hour)
  /// using the Frayn stoichiometric equations and Mader bioenergetic model:
  ///
  /// Fat [g/h] = 60 * (VO2 * (1.0 - RER)) / 0.293
  /// CHO [g/h] = 60 * (VO2 * (RER - 0.707)) / 0.293
  static Map<String, double> computeSubstrateOxidation({
    required double vo2MlKgMin,
    required double bodyMassKg,
    required double rer,
  }) {
    final vo2LPerMin = (vo2MlKgMin * bodyMassKg) / 1000.0;
    const double denominator =
        0.293; // Stoichiometric denominator (1.0 - 0.707)

    double fatGramsPerHour = 0.0;
    double choGramsPerHour = 0.0;

    if (rer <= 0.707) {
      // Pure fat oxidation
      fatGramsPerHour =
          60.0 * (vo2LPerMin * (1.0 - 0.707)) / denominator; // = 60 * VO2
      choGramsPerHour = 0.0;
    } else if (rer >= 1.0) {
      // 100% carbohydrates + glycolytic excess
      fatGramsPerHour = 0.0;
      choGramsPerHour = 60.0 * (vo2LPerMin * (rer - 0.707)) / denominator;
    } else {
      // Mixed aerobic oxidation
      fatGramsPerHour = 60.0 * (vo2LPerMin * (1.0 - rer)) / denominator;
      choGramsPerHour = 60.0 * (vo2LPerMin * (rer - 0.707)) / denominator;
    }

    fatGramsPerHour = math.max(0.0, fatGramsPerHour);
    choGramsPerHour = math.max(0.0, choGramsPerHour);

    // Energy equivalence: Fat 9.3 kcal/g, Carbohydrate 4.1 kcal/g
    final fatKcal = fatGramsPerHour * 9.3;
    final choKcal = choGramsPerHour * 4.1;
    final totalKcal = fatKcal + choKcal;

    final fatPercent = totalKcal > 0.1 ? (fatKcal / totalKcal) * 100.0 : 50.0;
    final choPercent = totalKcal > 0.1 ? (choKcal / totalKcal) * 100.0 : 50.0;

    return {
      'fatOxidationGramsPerHour': (fatGramsPerHour * 10).round() / 10,
      'choOxidationGramsPerHour': (choGramsPerHour * 10).round() / 10,
      'fatPercent': (fatPercent.clamp(0.0, 100.0) * 10).round() / 10,
      'choPercent': (choPercent.clamp(0.0, 100.0) * 10).round() / 10,
      'totalKcalPerHour': (totalKcal * 10).round() / 10,
      'vo2LPerMin': (vo2LPerMin * 100).round() / 100,
    };
  }

  /// Converts speed in km/h to standard pace string "M:SS /km".
  static String formatSpeedToPace(double speedKmh) {
    if (speedKmh <= 0.5) return '--:-- /km';
    final totalSec = (3600.0 / speedKmh).round();
    final minutes = totalSec ~/ 60;
    final seconds = totalSec % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
  }

  /// Full mathematical detection of VT1 and VT2 from graded ramp test data.
  ///
  /// Fits a natural cubic spline through discrete stage points (speed vs minute ventilation),
  /// calculates continuous second derivative d^2(VE)/dv^2, locates curvature peaks for:
  /// - VT1: First ventilatory threshold / Aerobic ceiling (bicarbonate buffering onset)
  /// - VT2: Second ventilatory threshold / Anaerobic threshold (respiratory compensation point, RCP)
  /// - FatMax: Pace of maximal fat oxidation
  static VentilatoryThresholdProfile detectThresholdsFromRampTest({
    required List<Map<String, dynamic>> stageSamples,
    required double runnerHeightCm,
    required int runnerAgeYears,
    required double runnerWeightKg,
    String runnerGender = 'MALE',
    double restingHeartRateBpm = 45.0,
    double maxHeartRateBpm = 190.0,
    double? knownVo2MaxMlKgMin,
  }) {
    if (stageSamples.length < 4) {
      throw ArgumentError(
        'At least 4 incremental ramp stages required for ventilatory threshold detection.',
      );
    }

    // Sort stages by speed ascending
    final sorted = List<Map<String, dynamic>>.from(stageSamples)
      ..sort((a, b) => (a['speedKmh'] as num).compareTo(b['speedKmh'] as num));

    final speeds = <double>[];
    final ventilations = <double>[];
    final heartRates = <double>[];

    for (final s in sorted) {
      final v = (s['speedKmh'] as num).toDouble();
      final hr = (s['heartRateBpm'] as num).toDouble();
      double ve;
      if (s.containsKey('minuteVentilationLmin')) {
        ve = (s['minuteVentilationLmin'] as num).toDouble();
      } else if (s.containsKey('rrIntervalsMs')) {
        final rrList = (s['rrIntervalsMs'] as List)
            .map((e) => (e as num).toDouble())
            .toList();
        final est = estimateEdrVentilation(
          rrIntervalsMs: rrList,
          runnerHeightCm: runnerHeightCm,
          runnerAgeYears: runnerAgeYears,
          runnerGender: runnerGender,
          currentHeartRateBpm: hr,
          restingHeartRateBpm: restingHeartRateBpm,
          maxHeartRateBpm: maxHeartRateBpm,
        );
        ve = est['minuteVentilationLmin']!;
      } else {
        // Fallback ventilation model if raw RR not supplied
        final est = estimateEdrVentilation(
          rrIntervalsMs: const [],
          runnerHeightCm: runnerHeightCm,
          runnerAgeYears: runnerAgeYears,
          runnerGender: runnerGender,
          currentHeartRateBpm: hr,
          restingHeartRateBpm: restingHeartRateBpm,
          maxHeartRateBpm: maxHeartRateBpm,
        );
        ve = est['minuteVentilationLmin']!;
      }

      speeds.add(v);
      ventilations.add(ve);
      heartRates.add(hr);
    }

    // Compute vital capacity
    final isMale = runnerGender.toUpperCase() == 'MALE';
    final vitalCapacityL = isMale
        ? ((0.052 * runnerHeightCm) - (0.022 * runnerAgeYears) - 3.60).clamp(
            2.5,
            7.5,
          )
        : ((0.041 * runnerHeightCm) - (0.018 * runnerAgeYears) - 2.69).clamp(
            2.0,
            6.0,
          );

    // Fit cubic spline through (speed, ventilation)
    final veSpline = NaturalCubicSpline.fit(speeds, ventilations);

    // Also fit HR spline for smooth interpolation
    final hrSpline = NaturalCubicSpline.fit(speeds, heartRates);

    // Estimate athlete VO2max if not explicitly provided
    final estimatedVo2Max =
        knownVo2MaxMlKgMin ??
        SovereignMasterSportsScienceEngineService.computeUltraPreciseVo2MaxConsensus(
              durationSeconds: 1200.0,
              distanceMeters: 5000.0,
              averageHeartRateBpm: heartRates.last,
              restingHeartRateBpm: restingHeartRateBpm,
              maxHeartRateBpm: maxHeartRateBpm,
              gender: runnerGender,
              ageYears: runnerAgeYears,
            )['consensusVo2MaxMlKgMin']
            as double;

    // High-resolution sampling along curve (every 0.05 km/h)
    final minSpeed = speeds.first;
    final maxSpeed = speeds.last;
    final curvePoints = <MetabolicDataPoint>[];

    const double step = 0.05;
    for (double v = minSpeed; v <= maxSpeed + 0.001; v += step) {
      final ve = math.max(6.0, veSpline.evaluate(v));
      final d2Ve = veSpline.evaluateSecondDerivative(v);
      final hr = hrSpline
          .evaluate(v)
          .clamp(restingHeartRateBpm, maxHeartRateBpm + 5.0);

      // Daniels flat running oxygen demand: VO2 (ml/kg/min)
      final speedMPerMin = v * (1000.0 / 60.0);
      final vo2Demand = math.max(
        12.0,
        -4.60 +
            (0.182258 * speedMPerMin) +
            (0.000104 * speedMPerMin * speedMPerMin),
      );

      // Respiratory Exchange Ratio (RER) increases non-linearly with %VO2max demand
      final intensityFraction = (vo2Demand / estimatedVo2Max).clamp(0.20, 1.25);
      // Physiologically: RER ~0.76 at 40% VO2max, ~0.84 at VT1, ~1.00 at VT2, ~1.15 at sprint max
      final rer = 0.72 + (0.35 * math.pow(intensityFraction, 2.2));

      // Reconstruct breathing rate and tidal volume at this speed
      final hrReserve = math.max(1.0, maxHeartRateBpm - restingHeartRateBpm);
      final intensityHrr = ((hr - restingHeartRateBpm) / hrReserve).clamp(
        0.05,
        1.0,
      );
      final br = 14.0 + (intensityHrr * 44.0);
      final vt = math.min(0.50 * vitalCapacityL, ve / math.max(1.0, br));

      // Calculate substrate oxidation
      final substrates = computeSubstrateOxidation(
        vo2MlKgMin: vo2Demand,
        bodyMassKg: runnerWeightKg,
        rer: rer,
      );

      // Estimated blood lactate (mmol/L)
      double lactate = 1.0;
      if (intensityFraction < 0.65) {
        lactate = 1.0 + (intensityFraction * 0.8);
      } else if (intensityFraction < 0.85) {
        lactate =
            1.5 + (2.5 * math.pow((intensityFraction - 0.65) / 0.20, 1.5));
      } else {
        lactate =
            4.0 + (6.0 * math.pow((intensityFraction - 0.85) / 0.25, 2.0));
      }

      curvePoints.add(
        MetabolicDataPoint(
          speedKmh: v,
          heartRateBpm: hr,
          minuteVentilationLmin: ve,
          breathingRateBpm: br,
          tidalVolumeLiters: vt,
          vo2MlKgMin: vo2Demand,
          rer: rer,
          fatOxidationGramsPerHour: substrates['fatOxidationGramsPerHour']!,
          choOxidationGramsPerHour: substrates['choOxidationGramsPerHour']!,
          fatPercent: substrates['fatPercent']!,
          choPercent: substrates['choPercent']!,
          secondDerivativeVe: d2Ve,
          lactateMmolL: lactate,
        ),
      );
    }

    // Find VT1: curvature inflection in aerobic transition (typically 55% - 75% of speed range)
    final vt1SearchStart = minSpeed + (maxSpeed - minSpeed) * 0.15;
    final vt1SearchEnd = minSpeed + (maxSpeed - minSpeed) * 0.55;

    MetabolicDataPoint? vt1Candidate;
    double maxCurvatureVt1 = -double.infinity;

    for (final p in curvePoints) {
      if (p.speedKmh >= vt1SearchStart && p.speedKmh <= vt1SearchEnd) {
        if (p.secondDerivativeVe > maxCurvatureVt1) {
          maxCurvatureVt1 = p.secondDerivativeVe;
          vt1Candidate = p;
        }
      }
    }

    // Fallback if curvature is strictly flat or monotonic
    vt1Candidate ??=
        curvePoints[(curvePoints.length * 0.35).round().clamp(
          0,
          curvePoints.length - 1,
        )];

    // Find VT2: secondary sharp curvature inflection in anaerobic transition (typically 65% - 90% of speed range)
    final vt2SearchStart = math.max(
      vt1Candidate.speedKmh + 0.8,
      minSpeed + (maxSpeed - minSpeed) * 0.58,
    );
    final vt2SearchEnd = minSpeed + (maxSpeed - minSpeed) * 0.92;

    MetabolicDataPoint? vt2Candidate;
    double maxCurvatureVt2 = -double.infinity;

    for (final p in curvePoints) {
      if (p.speedKmh >= vt2SearchStart && p.speedKmh <= vt2SearchEnd) {
        if (p.secondDerivativeVe > maxCurvatureVt2) {
          maxCurvatureVt2 = p.secondDerivativeVe;
          vt2Candidate = p;
        }
      }
    }

    // Fallback for VT2 if not found
    vt2Candidate ??=
        curvePoints[(curvePoints.length * 0.78).round().clamp(
          0,
          curvePoints.length - 1,
        )];

    // Find FatMax: speed where fat oxidation in g/hour reaches absolute peak
    MetabolicDataPoint fatMaxCandidate = curvePoints.first;
    for (final p in curvePoints) {
      if (p.fatOxidationGramsPerHour >
          fatMaxCandidate.fatOxidationGramsPerHour) {
        fatMaxCandidate = p;
      }
    }

    final vt1Point = ThresholdPoint(
      label: 'VT1',
      title: 'Aerobní strop (VT1)',
      speedKmh: vt1Candidate.speedKmh,
      paceMinPerKm: vt1Candidate.paceMinPerKm,
      heartRateBpm: vt1Candidate.heartRateBpm,
      minuteVentilationLmin: vt1Candidate.minuteVentilationLmin,
      vo2MlKgMin: vt1Candidate.vo2MlKgMin,
      rer: vt1Candidate.rer,
      fatOxidationGramsPerHour: vt1Candidate.fatOxidationGramsPerHour,
      choOxidationGramsPerHour: vt1Candidate.choOxidationGramsPerHour,
      fatPercent: vt1Candidate.fatPercent,
      choPercent: vt1Candidate.choPercent,
      curvaturePeak: maxCurvatureVt1.isFinite ? maxCurvatureVt1 : 1.0,
    );

    final vt2Point = ThresholdPoint(
      label: 'VT2',
      title: 'Anaerobní práh (VT2)',
      speedKmh: vt2Candidate.speedKmh,
      paceMinPerKm: vt2Candidate.paceMinPerKm,
      heartRateBpm: vt2Candidate.heartRateBpm,
      minuteVentilationLmin: vt2Candidate.minuteVentilationLmin,
      vo2MlKgMin: vt2Candidate.vo2MlKgMin,
      rer: vt2Candidate.rer,
      fatOxidationGramsPerHour: vt2Candidate.fatOxidationGramsPerHour,
      choOxidationGramsPerHour: vt2Candidate.choOxidationGramsPerHour,
      fatPercent: vt2Candidate.fatPercent,
      choPercent: vt2Candidate.choPercent,
      curvaturePeak: maxCurvatureVt2.isFinite ? maxCurvatureVt2 : 1.0,
    );

    final recommendation =
        'Pro efektivní maratonský objem a budování mitochondriální hustoty drž regenerační a objemové běhy pod ${vt1Point.paceMinPerKm} (do ${vt1Point.heartRateBpm.round()} bpm). Nad tímto aerobním stropem začíná bikarbonátové pufrování laktátu a tělo dramaticky zvyšuje spotřebu svalového glykogenu.';

    // Cryptographic token & audit payload
    final auditPayload = SovereignMasterSportsScienceEngineService.signPayload({
      'algorithm': 'VENTILATORY_THRESHOLD_SPLINE_2ND_DERIVATIVE_V1',
      'vt1SpeedKmh': vt1Point.speedKmh,
      'vt1Pace': vt1Point.paceMinPerKm,
      'vt1HrBpm': vt1Point.heartRateBpm.round(),
      'vt2SpeedKmh': vt2Point.speedKmh,
      'vt2Pace': vt2Point.paceMinPerKm,
      'vt2HrBpm': vt2Point.heartRateBpm.round(),
      'fatMaxPace': fatMaxCandidate.paceMinPerKm,
      'fatMaxGramsPerHour': fatMaxCandidate.fatOxidationGramsPerHour,
      'vitalCapacityL': vitalCapacityL,
      'vo2MaxMlKgMin': estimatedVo2Max,
    }, secretKey: engineSecret);

    return VentilatoryThresholdProfile(
      vt1: vt1Point,
      vt2: vt2Point,
      fatMax: fatMaxCandidate,
      vitalCapacityLiters: vitalCapacityL,
      maxMinuteVentilationLmin: curvePoints.last.minuteVentilationLmin,
      vo2MaxMlKgMin: estimatedVo2Max,
      recommendation: recommendation,
      fittedCurve: curvePoints,
      rawAuditPayload: auditPayload,
    );
  }
}
