class NeuroBiometrics {
  final double alphaWavePower; // 0.0 - 1.0 (relaxation)
  final double betaWavePower; // 0.0 - 1.0 (focus)
  final double thetaWavePower; // 0.0 - 1.0 (deep meditative state)
  final double flowStateIndex; // 0.0 - 100.0 % (combined flow metric)
  final int cognitiveReactionTimeMs; // Morning Stroop test reaction time (ms)
  final double cognitiveFatigueMultiplier; // 0.8 - 1.2x strain target adjuster

  NeuroBiometrics({
    required this.alphaWavePower,
    required this.betaWavePower,
    required this.thetaWavePower,
    required this.flowStateIndex,
    required this.cognitiveReactionTimeMs,
    required this.cognitiveFatigueMultiplier,
  });

  factory NeuroBiometrics.initial() {
    return NeuroBiometrics(
      alphaWavePower: 0.5,
      betaWavePower: 0.5,
      thetaWavePower: 0.5,
      flowStateIndex: 50.0,
      cognitiveReactionTimeMs: 250,
      cognitiveFatigueMultiplier: 1.0,
    );
  }

  factory NeuroBiometrics.fromJson(Map<String, dynamic> json) {
    return NeuroBiometrics(
      alphaWavePower: (json['alphaWavePower'] as num?)?.toDouble() ?? 0.5,
      betaWavePower: (json['betaWavePower'] as num?)?.toDouble() ?? 0.5,
      thetaWavePower: (json['thetaWavePower'] as num?)?.toDouble() ?? 0.5,
      flowStateIndex: (json['flowStateIndex'] as num?)?.toDouble() ?? 50.0,
      cognitiveReactionTimeMs: json['cognitiveReactionTimeMs'] as int? ?? 250,
      cognitiveFatigueMultiplier:
          (json['cognitiveFatigueMultiplier'] as num?)?.toDouble() ?? 1.0,
    );
  }

  Map<String, dynamic> toJson() => {
    'alphaWavePower': alphaWavePower,
    'betaWavePower': betaWavePower,
    'thetaWavePower': thetaWavePower,
    'flowStateIndex': flowStateIndex,
    'cognitiveReactionTimeMs': cognitiveReactionTimeMs,
    'cognitiveFatigueMultiplier': cognitiveFatigueMultiplier,
  };
}
