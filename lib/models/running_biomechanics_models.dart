/// Biomechanical foot strike archetype
enum FootStrikeType { forefoot, midfoot, heelStrike }

extension FootStrikeTypeX on FootStrikeType {
  String get title {
    switch (this) {
      case FootStrikeType.forefoot:
        return 'Dopad na špičku (Forefoot)';
      case FootStrikeType.midfoot:
        return 'Dopad na střed (Midfoot Neutral)';
      case FootStrikeType.heelStrike:
        return 'Dopad přes patu (Heel Strike)';
    }
  }

  String get shortTitle {
    switch (this) {
      case FootStrikeType.forefoot:
        return 'Špička';
      case FootStrikeType.midfoot:
        return 'Střed';
      case FootStrikeType.heelStrike:
        return 'Pata';
    }
  }

  String get description {
    switch (this) {
      case FootStrikeType.forefoot:
        return 'Vysoké zatížení achillovky a lýtek. Maximální elastická návratnost pro sprinterské a rychlé tempo.';
      case FootStrikeType.midfoot:
        return 'Biomechanicky nejefektivnější a nejšetrnější styl pro vytrvalostní běh a maraton.';
      case FootStrikeType.heelStrike:
        return 'Brzdná síla při dopadu před těžiště. Zvýšené rázy do kolenních kloubů a beder.';
    }
  }
}

/// Pressure map on the plantar surface of a single foot (0.0 to 1.0)
class PlantarPressureMap {
  final double heelLateral; // Vnější pata
  final double heelMedial; // Vnitřní pata
  final double midfootArch; // Klenba
  final double lateralForefoot; // Malíková hrana
  final double medialBall; // Záprstní kůstka palce
  final double halluxToe; // Palec (odraz)

  const PlantarPressureMap({
    required this.heelLateral,
    required this.heelMedial,
    required this.midfootArch,
    required this.lateralForefoot,
    required this.medialBall,
    required this.halluxToe,
  });

  /// Average pressure across the entire sole
  double get averagePressure =>
      (heelLateral +
          heelMedial +
          midfootArch +
          lateralForefoot +
          medialBall +
          halluxToe) /
      6.0;

  Map<String, dynamic> toJson() => {
    'heelLateral': heelLateral,
    'heelMedial': heelMedial,
    'midfootArch': midfootArch,
    'lateralForefoot': lateralForefoot,
    'medialBall': medialBall,
    'halluxToe': halluxToe,
  };

  factory PlantarPressureMap.fromJson(Map<String, dynamic> json) {
    return PlantarPressureMap(
      heelLateral: (json['heelLateral'] as num).toDouble(),
      heelMedial: (json['heelMedial'] as num).toDouble(),
      midfootArch: (json['midfootArch'] as num).toDouble(),
      lateralForefoot: (json['lateralForefoot'] as num).toDouble(),
      medialBall: (json['medialBall'] as num).toDouble(),
      halluxToe: (json['halluxToe'] as num).toDouble(),
    );
  }
}

/// Comprehensive running gait telemetry and biomechanical parameters
class RunningGaitMetrics {
  final String id;
  final String athleteName;
  final DateTime recordedAt;
  final FootStrikeType footStrike;
  final int cadenceSpm; // Steps per minute (ideal 170-185)
  final double groundContactTimeMs; // GCT in milliseconds (ideal 190-230ms)
  final double leftBalancePercent; // e.g. 49.8%
  final double rightBalancePercent; // e.g. 50.2%
  final double verticalOscillationCm; // Vertical bounce (ideal 6.0-8.5cm)
  final double
  verticalRatioPercent; // Oscillation / Stride length (ideal < 7.0%)
  final double strideLengthM; // Stride length in meters (e.g. 1.25m)
  final double overstrideBrakingIndex; // 0.0 - 10.0 (overstride penalty)
  final PlantarPressureMap leftPressure;
  final PlantarPressureMap rightPressure;
  final double efficiencyScore; // 0 - 100 overall running economy score
  final String injuryRiskSummary;
  final List<String> correctiveDrills;

  const RunningGaitMetrics({
    required this.id,
    required this.athleteName,
    required this.recordedAt,
    required this.footStrike,
    required this.cadenceSpm,
    required this.groundContactTimeMs,
    required this.leftBalancePercent,
    required this.rightBalancePercent,
    required this.verticalOscillationCm,
    required this.verticalRatioPercent,
    required this.strideLengthM,
    required this.overstrideBrakingIndex,
    required this.leftPressure,
    required this.rightPressure,
    required this.efficiencyScore,
    required this.injuryRiskSummary,
    required this.correctiveDrills,
  });

  /// Evaluates balance symmetry deviation from perfect 50.0%
  double get asymmetryDeltaPercent =>
      (leftBalancePercent - 50.0).abs() + (rightBalancePercent - 50.0).abs();

  /// Whether asymmetry is within safe athletic boundary (<= 1.5% delta)
  bool get isSymmetric => asymmetryDeltaPercent <= 1.5;

  /// Quality grade of Ground Contact Time
  String get gctRating {
    if (groundContactTimeMs < 205) return 'Elitní (Velmi krátká doba)';
    if (groundContactTimeMs < 235) return 'Výborná (Optimální odraz)';
    if (groundContactTimeMs < 265) return 'Průměrná';
    return 'Dlouhá (Potřeba posílit odraz)';
  }

  /// Quality grade of Vertical Ratio
  String get verticalRatioRating {
    if (verticalRatioPercent < 6.8) return 'Špičková dopředná dynamika';
    if (verticalRatioPercent < 8.2) return 'Dobrá efektivita';
    return 'Vysoký vertikální výskok (Plýtvání energií)';
  }

  /// Default preset profiles for comparison
  static List<RunningGaitMetrics> get defaultPresets {
    final date = DateTime(2026, 10, 22, 10, 30);
    return [
      // 1. Elite Midfoot Neutral (Balanced, low contact time)
      RunningGaitMetrics(
        id: 'preset_elite_midfoot',
        athleteName: 'Pavel Novosad (Závodní tempo)',
        recordedAt: date,
        footStrike: FootStrikeType.midfoot,
        cadenceSpm: 182,
        groundContactTimeMs: 208.0,
        leftBalancePercent: 49.9,
        rightBalancePercent: 50.1,
        verticalOscillationCm: 6.8,
        verticalRatioPercent: 6.4,
        strideLengthM: 1.34,
        overstrideBrakingIndex: 1.4,
        leftPressure: const PlantarPressureMap(
          heelLateral: 0.28,
          heelMedial: 0.22,
          midfootArch: 0.45,
          lateralForefoot: 0.82,
          medialBall: 0.94,
          halluxToe: 0.88,
        ),
        rightPressure: const PlantarPressureMap(
          heelLateral: 0.29,
          heelMedial: 0.21,
          midfootArch: 0.46,
          lateralForefoot: 0.80,
          medialBall: 0.95,
          halluxToe: 0.89,
        ),
        efficiencyScore: 94.5,
        injuryRiskSummary:
            'Optimální symetrie. Minimální nárazové zatížení kolen, výborná elasticita plantární fascie.',
        correctiveDrills: const [
          'Rytmické kotníkové poskoky (Ankling) - 3x 30m',
          'Běh s vysokou frekvencí do mírného klesání (-1%)',
          'Jednonožné výpony na schodu pro posílení achillovky',
        ],
      ),

      // 2. High-Cadence Forefoot Sprint
      RunningGaitMetrics(
        id: 'preset_forefoot_sprint',
        athleteName: 'Intervalový Sprint (Dráha 400m)',
        recordedAt: date,
        footStrike: FootStrikeType.forefoot,
        cadenceSpm: 196,
        groundContactTimeMs: 184.0,
        leftBalancePercent: 49.2,
        rightBalancePercent: 50.8,
        verticalOscillationCm: 5.4,
        verticalRatioPercent: 5.1,
        strideLengthM: 1.52,
        overstrideBrakingIndex: 0.6,
        leftPressure: const PlantarPressureMap(
          heelLateral: 0.08,
          heelMedial: 0.06,
          midfootArch: 0.25,
          lateralForefoot: 0.92,
          medialBall: 0.98,
          halluxToe: 0.96,
        ),
        rightPressure: const PlantarPressureMap(
          heelLateral: 0.09,
          heelMedial: 0.07,
          midfootArch: 0.26,
          lateralForefoot: 0.94,
          medialBall: 0.99,
          halluxToe: 0.97,
        ),
        efficiencyScore: 97.2,
        injuryRiskSummary:
            'Čistý dopad na špičku. Extrémní zatížení lýtkového svalu soleus a achillovy šlachy.',
        correctiveDrills: const [
          'Plyometrické přeskoky nízkých překážek (Hurdle Hops)',
          'Excentrické spouštění pat na schodu s činkou',
          'Rolování chodidla tenisovým míčkem před tréninkem',
        ],
      ),

      // 3. Asymmetric Heel Strike (Needs Attention)
      RunningGaitMetrics(
        id: 'preset_asymmetric_heel',
        athleteName: 'Únavový regenerační běh (Asymetrie)',
        recordedAt: date,
        footStrike: FootStrikeType.heelStrike,
        cadenceSpm: 164,
        groundContactTimeMs: 256.0,
        leftBalancePercent: 47.4,
        rightBalancePercent: 52.6,
        verticalOscillationCm: 9.6,
        verticalRatioPercent: 9.2,
        strideLengthM: 1.12,
        overstrideBrakingIndex: 5.8,
        leftPressure: const PlantarPressureMap(
          heelLateral: 0.92,
          heelMedial: 0.78,
          midfootArch: 0.18,
          lateralForefoot: 0.52,
          medialBall: 0.64,
          halluxToe: 0.58,
        ),
        rightPressure: const PlantarPressureMap(
          heelLateral: 0.96,
          heelMedial: 0.88,
          midfootArch: 0.22,
          lateralForefoot: 0.62,
          medialBall: 0.72,
          halluxToe: 0.68,
        ),
        efficiencyScore: 68.0,
        injuryRiskSummary:
            'Varování: Pravá noha přebírá o 5,2% větší zátěž. Přetížení pravé patní kosti a kolenního úponu ITBS.',
        correctiveDrills: const [
          'Běžecká abeceda se zaměřením na zakopávání a předkopávání (A & B Skip)',
          'Běh s metronomem nastaveným na 175-180 SPM',
          'Posilování abduktorů kyčle (chůze s minibandem)',
          'Zkrácení kroku: dopad pod těžiště, nikoli před tělo',
        ],
      ),
    ];
  }
}
