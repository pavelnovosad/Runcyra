import '../models/training_session.dart';

class CalorieCalculator {
  /// Estimates calorie burn (kcal) for a training session based on activity METs,
  /// duration, heart rate zone, and rating of perceived exertion (RPE).
  static double estimate(TrainingSession session, {double weightKg = 75.0}) {
    double met = 5.5; // Default MET for "other" or basic workouts

    switch (session.activityType) {
      case ActivityType.running:
        met = 10.0;
        break;
      case ActivityType.trailRunning:
        met = 11.5;
        break;
      case ActivityType.treadmill:
        met = 9.8;
        break;
      case ActivityType.cycling:
        met = 8.0;
        break;
      case ActivityType.mountainBiking:
        met = 9.5;
        break;
      case ActivityType.walking:
        met = 4.0;
        break;
      case ActivityType.hiking:
        met = 6.0;
        break;
      case ActivityType.swimming:
        met = 8.0;
        break;
      case ActivityType.rowing:
        met = 7.0;
        break;
      case ActivityType.elliptical:
        met = 5.0;
        break;
      case ActivityType.strengthTraining:
        met = 4.5;
        break;
      case ActivityType.yoga:
        met = 2.5;
        break;
      case ActivityType.workout:
        met = 7.5;
        break;
      default:
        met = 5.5;
    }

    final durationHours = session.duration.inSeconds / 3600.0;

    // Heart rate zone scaling: Z1 = 0.85x, Z2 = 1.0x, Z3 = 1.15x, Z4 = 1.3x, Z5 = 1.45x
    final hrZone = session.heartRateZone.clamp(1, 5);
    final hrMultiplier = 1.0 + (hrZone - 2) * 0.15;

    // RPE (Rating of Perceived Exertion) scaling (1-10): 1/10 = 0.92x, 10/10 = 1.1x
    final rpe = session.perceivedExertion.clamp(1, 10);
    final rpeFactor = 0.9 + (rpe / 50.0);

    final kcal = durationHours * met * weightKg * hrMultiplier * rpeFactor;
    return double.parse(kcal.toStringAsFixed(1));
  }
}
