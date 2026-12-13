import 'dart:math';

class AudioArPacingService {
  AudioArPacingService._();
  static final AudioArPacingService instance = AudioArPacingService._();

  /// Calculates the 3D spatial coordinates (X, Y, Z) of the virtual Co-Runner.
  /// This is used to drive spatial audio engines in real-time.
  ///
  /// [currentPaceMinKm] - actual runner pace
  /// [targetPaceMinKm] - target runner pace
  /// [distanceDeltaMeters] - distance difference (positive = co-runner is ahead, negative = behind)
  Map<String, double> calculateSpatialCoordinates({
    required double currentPaceMinKm,
    required double targetPaceMinKm,
    required double distanceDeltaMeters,
  }) {
    // Z-axis: Front/back distance (meters) relative to the athlete
    double z = distanceDeltaMeters;

    // Clamp Z for realistic spatial audio rendering (max 30 meters acoustic range)
    z = z.clamp(-30.0, 30.0);

    // X-axis: Side offset (positive = right, negative = left)
    // The co-runner runs mírně vpravo (1.2m) when ahead, or vlevo (-1.2m) when catching up
    double x = z >= 0 ? 1.2 : -1.2;

    // Y-axis: Height offset, simulating vertical oscillation (slight bounce of running)
    double y = 0.1 * sin(DateTime.now().millisecondsSinceEpoch / 200.0);

    return {'x': x, 'y': y, 'z': z};
  }

  /// Generates the Czech speech command for the Co-Runner based on physical gaps.
  String generateCoRunnerAudioFeedback(double distanceDeltaMeters) {
    if (distanceDeltaMeters > 15) {
      return 'Skvělá práce! Utekli jsme mu. Jen tak dál, drž toto tempo!';
    } else if (distanceDeltaMeters > 2 && distanceDeltaMeters <= 15) {
      return 'Slyším jeho kroky těsně za námi na pravé straně. Zrychli o 5 vteřin na kilometr, ať si udržíš náskok!';
    } else if (distanceDeltaMeters < -15) {
      return 'Ztrácíme kontakt! Tvůj parťák je už patnáct metrů před tebou. Zvedni boky a přidej do kroku!';
    } else if (distanceDeltaMeters >= -15 && distanceDeltaMeters < -2) {
      return 'Běží kousek před námi vlevo. Dotáhni se na něj, neztrácej kontakt!';
    } else {
      return 'Běžíte bok po boku. Skvělý rytmus, drž se ho!';
    }
  }
}
