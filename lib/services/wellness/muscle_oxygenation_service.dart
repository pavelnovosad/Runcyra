import 'dart:math' as math;

class MuscleOxygenSnapshot {
  final double smo2Percentage; // Muscle Oxygen Saturation (40.0% - 90.0%)
  final double totalHemoglobin; // tHb (g/dL)
  final String metabolicState; // Aerobic, Transition, Anaerobic
  final String czechAdvice; // Tailored Czech recovery advice for intervals

  MuscleOxygenSnapshot({
    required this.smo2Percentage,
    required this.totalHemoglobin,
    required this.metabolicState,
    required this.czechAdvice,
  });
}

class MuscleOxygenationService {
  MuscleOxygenationService._();
  static final MuscleOxygenationService instance = MuscleOxygenationService._();

  /// Analyzes live SmO2 and total hemoglobin levels to determine metabolic strain.
  /// Generates real-time feedback in Czech.
  MuscleOxygenSnapshot analyzeMuscleState({
    required double smo2, // Muscle Oxygen Saturation % (e.g. 55.5 for 55.5%)
    required double thb, // Total Hemoglobin (e.g. 12.4 g/dL)
    required int currentHeartRate,
    required int maxHeartRate,
  }) {
    final double hrRatio = maxHeartRate > 0
        ? (currentHeartRate / maxHeartRate)
        : 0.70;

    late final String state;
    late final String advice;

    // 1. Determine metabolic state based on SmO2 and HR profile
    if (smo2 < 48.0 && hrRatio >= 0.85) {
      state = 'Anaerobic (Svalové vyčerpání)';
      advice =
          '🚨 Kritické lokální vyčerpání svalů! Svalová saturace kyslíku (SmO2) klesla na ${smo2.toStringAsFixed(1)}% v důsledku extrémní spotřeby kyslíku. Tvoje svaly pracují čistě na dluh a hromadí se laktát. Prodluž pauzu mezi úseky o 60-90 vteřin, dokud se SmO2 nevrátí nad 65%, aby se předešlo křečím a svalovému poškození.';
    } else if (smo2 < 60.0 && hrRatio >= 0.75) {
      state = 'Transition (Anaerobní práh)';
      advice =
          '⚠️ Blížíš se k anaerobnímu prahu. Svalová saturace (${smo2.toStringAsFixed(1)}%) pomalu klesá, ale přísun hemoglobinu (${thb.toStringAsFixed(1)} g/dL) drží stabilní transport kyslíku. Udržuj aktuální intenzitu, ale neprodlužuj délku úseků. Pauzy zanech na standardní délce.';
    } else {
      state = 'Aerobic (Okysličený stav)';
      advice =
          '✅ Svaly jsou optimálně okysličené (${smo2.toStringAsFixed(1)}% SmO2). Kapacita hemoglobinu je plně saturována kyslíkem. Tvoje svaly mají dostatek energetických rezerv pro další těžký úsek. Můžeš zkrátit odpočinkový interval o 30 vteřin nebo mírně zvýšit tempo příštího úseku.';
    }

    return MuscleOxygenSnapshot(
      smo2Percentage: smo2,
      totalHemoglobin: thb,
      metabolicState: state,
      czechAdvice: advice,
    );
  }

  /// Simulates a continuous stream of SmO2 values during an interval session.
  /// [secondOfInterval] represents current elapsed time in a heavy 3-minute interval block.
  double simulateIntervalSmO2Stream(int secondOfInterval) {
    // Standard physiologic response: SmO2 starts high (~78%), drops quickly during first 90s,
    // then plateaus at anaerobic limits around 42-45% under sustained high load.
    final double baseline = 78.0;
    final double maxDrop = 35.0;

    // Sigmoid drop curve simulation
    final double drop =
        maxDrop / (1.0 + math.exp(-(secondOfInterval - 45) / 15.0));
    final double simulatedValue =
        (baseline - drop) +
        (math.sin(secondOfInterval / 2.0) * 1.5); // slight noise

    return simulatedValue.clamp(38.0, 82.0);
  }
}
