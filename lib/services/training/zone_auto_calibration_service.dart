import 'package:flutter/material.dart';
import '../../models/training_session.dart';
import '../../models/user_zones.dart';

class ZoneAutoCalibrationService {
  const ZoneAutoCalibrationService();

  /// Estimates a complete UserZoneConfig based on training session history
  UserZoneConfig estimateConfigFromHistory({
    required List<TrainingSession> sessions,
    required UserZoneConfig currentConfig,
  }) {
    if (sessions.isEmpty) {
      return currentConfig;
    }

    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 30));
    final recentSessions = sessions
        .where((s) => s.dateTime.isAfter(cutoff))
        .toList();

    if (recentSessions.isEmpty) {
      return currentConfig;
    }

    // 1. Estimate Max Heart Rate
    int estimatedMaxHR = currentConfig.maxHeartRate;
    double highestHR = 0.0;
    for (final s in recentSessions) {
      if (s.maxHeartRate != null && s.maxHeartRate! > highestHR) {
        highestHR = s.maxHeartRate!;
      }
      if (s.heartRateBySecond != null && s.heartRateBySecond!.isNotEmpty) {
        for (final val in s.heartRateBySecond!) {
          if (val > highestHR) {
            highestHR = val;
          }
        }
      }
    }
    if (highestHR > 120 && highestHR < 220) {
      estimatedMaxHR = highestHR.round();
    }

    // 2. Estimate Resting Heart Rate
    int estimatedRestingHR = currentConfig.restingHeartRate;
    // Fallback default if resting HR is out of bounds or too close to max HR
    if (estimatedRestingHR < 30 || estimatedRestingHR >= estimatedMaxHR - 30) {
      estimatedRestingHR = 60;
    }

    // 3. Estimate LTHR (Lactate Threshold Heart Rate)
    // Find the running session with the highest average heart rate that is >= 15 mins
    double highestAvgHR = 0.0;
    for (final s in recentSessions.where((s) => s.activityType.isRunningLike)) {
      if (s.duration.inMinutes >= 15 &&
          s.averageHeartRate != null &&
          s.averageHeartRate! > highestAvgHR) {
        highestAvgHR = s.averageHeartRate!;
      }
    }

    // 4. Estimate Threshold Pace (seconds per km)
    // Find the fastest average pace of a run >= 3 km
    double fastestPace = 9999.0;
    for (final s in recentSessions.where((s) => s.activityType.isRunningLike)) {
      final paceSec = s.averagePaceSecondsPerKm;
      if (s.distance >= 3.0 &&
          paceSec != null &&
          paceSec > 0 &&
          paceSec < fastestPace) {
        fastestPace = paceSec;
      }
    }
    double estimatedThresholdPace = 300.0; // 5:00/km default
    if (fastestPace < 600.0 && fastestPace > 120.0) {
      estimatedThresholdPace = fastestPace;
    }

    // 5. Estimate FTP (Functional Threshold Power)
    // Find maximum 20-minute average power from cycling sessions
    double highestAvgPower = 0.0;
    for (final s in recentSessions.where((s) => s.activityType.isCyclingLike)) {
      if (s.duration.inMinutes >= 20 &&
          s.avgPower != null &&
          s.avgPower! > highestAvgPower) {
        highestAvgPower = s.avgPower!.toDouble();
      }
    }
    int estimatedFTP = 250; // default
    if (highestAvgPower > 50) {
      estimatedFTP = (highestAvgPower * 0.95).round();
    } else {
      // Try running power CP estimate
      double highestRunningPower = 0.0;
      for (final s in recentSessions.where(
        (s) => s.activityType.isRunningLike,
      )) {
        if (s.duration.inMinutes >= 10 &&
            s.avgPower != null &&
            s.avgPower! > highestRunningPower) {
          highestRunningPower = s.avgPower!.toDouble();
        }
      }
      if (highestRunningPower > 50) {
        estimatedFTP = (highestRunningPower * 0.95).round();
      }
    }

    // 6. Generate Calibrated Zones
    // HR Zones using Karvonen formula (Heart Rate Reserve)
    final hrr = (estimatedMaxHR - estimatedRestingHR).clamp(40, 190);
    final List<HRZone> hrZones = [
      HRZone(
        1,
        'Recovery',
        (estimatedRestingHR + hrr * 0.50).round(),
        (estimatedRestingHR + hrr * 0.60).round(),
        const Color(0xFF2196F3),
      ),
      HRZone(
        2,
        'Endurance',
        (estimatedRestingHR + hrr * 0.60).round(),
        (estimatedRestingHR + hrr * 0.70).round(),
        const Color(0xFF4CAF50),
      ),
      HRZone(
        3,
        'Tempo',
        (estimatedRestingHR + hrr * 0.70).round(),
        (estimatedRestingHR + hrr * 0.80).round(),
        const Color(0xFFFF9800),
      ),
      HRZone(
        4,
        'Threshold',
        (estimatedRestingHR + hrr * 0.80).round(),
        (estimatedRestingHR + hrr * 0.90).round(),
        const Color(0xFFF44336),
      ),
      HRZone(
        5,
        'VO2 Max',
        (estimatedRestingHR + hrr * 0.90).round(),
        estimatedMaxHR,
        const Color(0xFF9C27B0),
      ),
    ];

    // Pace Zones derived from estimatedThresholdPace
    // Z1: > 1.25 * thresholdPace
    // Z2: 1.12 * thresholdPace to 1.25 * thresholdPace
    // Z3: 1.02 * thresholdPace to 1.12 * thresholdPace
    // Z4: 0.92 * thresholdPace to 1.02 * thresholdPace
    // Z5: < 0.92 * thresholdPace
    final tp = estimatedThresholdPace;
    final List<PaceZone> paceZones = [
      PaceZone(1, 'Recovery', tp * 1.50, tp * 1.25, const Color(0xFF2196F3)),
      PaceZone(2, 'Easy', tp * 1.25, tp * 1.12, const Color(0xFF4CAF50)),
      PaceZone(3, 'Tempo', tp * 1.12, tp * 1.02, const Color(0xFFFF9800)),
      PaceZone(4, 'Threshold', tp * 1.02, tp * 0.92, const Color(0xFFF44336)),
      PaceZone(5, 'VO2 Max', tp * 0.92, tp * 0.75, const Color(0xFF9C27B0)),
    ];

    // Power zones using Coggan coefficients
    final List<PowerZone> cyclingPowerZones = [
      PowerZone(
        1,
        'Active Recovery',
        0,
        (estimatedFTP * 0.55).round(),
        const Color(0xFF2196F3),
      ),
      PowerZone(
        2,
        'Endurance',
        (estimatedFTP * 0.56).round(),
        (estimatedFTP * 0.75).round(),
        const Color(0xFF4CAF50),
      ),
      PowerZone(
        3,
        'Tempo',
        (estimatedFTP * 0.76).round(),
        (estimatedFTP * 0.90).round(),
        const Color(0xFFFF9800),
      ),
      PowerZone(
        4,
        'Threshold',
        (estimatedFTP * 0.91).round(),
        (estimatedFTP * 1.05).round(),
        const Color(0xFFF44336),
      ),
      PowerZone(
        5,
        'VO2 Max+',
        (estimatedFTP * 1.06).round(),
        (estimatedFTP * 1.50).round(),
        const Color(0xFF9C27B0),
      ),
    ];

    final runningCP = (estimatedFTP * 1.1)
        .round(); // typical CP is slightly higher than FTP relative scale
    final List<PowerZone> runningPowerZones = [
      PowerZone(
        1,
        'Recovery',
        0,
        (runningCP * 0.80).round(),
        const Color(0xFF2196F3),
      ),
      PowerZone(
        2,
        'Aerobic',
        (runningCP * 0.81).round(),
        (runningCP * 0.90).round(),
        const Color(0xFF4CAF50),
      ),
      PowerZone(
        3,
        'Threshold (Easy)',
        (runningCP * 0.91).round(),
        (runningCP * 1.00).round(),
        const Color(0xFFFF9800),
      ),
      PowerZone(
        4,
        'Threshold (Hard)',
        (runningCP * 1.01).round(),
        (runningCP * 1.10).round(),
        const Color(0xFFF44336),
      ),
      PowerZone(
        5,
        'Interval / Power',
        (runningCP * 1.11).round(),
        (runningCP * 1.30).round(),
        const Color(0xFF9C27B0),
      ),
    ];

    return currentConfig.copyWith(
      maxHeartRate: estimatedMaxHR,
      restingHeartRate: estimatedRestingHR,
      hrZones: hrZones,
      paceZones: paceZones,
      cyclingPowerZones: cyclingPowerZones,
      runningPowerZones: runningPowerZones,
    );
  }
}
