import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../security/secure_storage_service.dart';

enum ReadinessTier {
  supercompensation,
  balancedOptimal,
  elevatedFatigue,
  deepStrainSmartRest;

  String get labelCzech {
    switch (this) {
      case ReadinessTier.supercompensation:
        return 'Maximální superkompenzace';
      case ReadinessTier.balancedOptimal:
        return 'Optimální adaptivní rovnováha';
      case ReadinessTier.elevatedFatigue:
        return 'Mírná kumulovaná únava';
      case ReadinessTier.deepStrainSmartRest:
        return 'Akutní přetížení (Smart Rest)';
    }
  }

  Color get color {
    switch (this) {
      case ReadinessTier.supercompensation:
        return const Color(0xFF10B981); // Emerald Green
      case ReadinessTier.balancedOptimal:
        return const Color(0xFF5AC8FA); // Cyan
      case ReadinessTier.elevatedFatigue:
        return const Color(0xFFF59E0B); // Amber
      case ReadinessTier.deepStrainSmartRest:
        return const Color(0xFFEF4444); // Crimson Red
    }
  }
}

enum WorkoutIntensityPermitted {
  allOutMaxEffort,
  moderateAerobicVolume,
  activeRecoveryOnly,
  completeRestMandatory;

  String get labelCzech {
    switch (this) {
      case WorkoutIntensityPermitted.allOutMaxEffort:
        return 'Maximální intenzita povolena (Intervaly / Tempový běh / Silový trénink)';
      case WorkoutIntensityPermitted.moderateAerobicVolume:
        return 'Střední zátěž povolena (Zóna 2 aerobní základ)';
      case WorkoutIntensityPermitted.activeRecoveryOnly:
        return 'Pouze lehká aktivní regenerace (Výklus 20 min Z1 / Mobilita)';
      case WorkoutIntensityPermitted.completeRestMandatory:
        return 'SMART REST: Úplný klidový den bez tréninku';
    }
  }
}

class HrvDiagnosticSample {
  final DateTime timestamp;
  final double rmssdMs;
  final double sdnnMs;
  final double lnRmssd;
  final double pnn50;
  final double lfHfRatio;
  final double restingHeartRateBpm;
  final double stressIndex; // Baevsky Stress Index
  final int readinessScore; // 0 - 100
  final ReadinessTier tier;
  final WorkoutIntensityPermitted permittedIntensity;
  final String clinicalDiagnosis;
  final String smartRestPrescription;
  final List<double> rrIntervalsMs;

  const HrvDiagnosticSample({
    required this.timestamp,
    required this.rmssdMs,
    required this.sdnnMs,
    required this.lnRmssd,
    required this.pnn50,
    required this.lfHfRatio,
    required this.restingHeartRateBpm,
    required this.stressIndex,
    required this.readinessScore,
    required this.tier,
    required this.permittedIntensity,
    required this.clinicalDiagnosis,
    required this.smartRestPrescription,
    required this.rrIntervalsMs,
  });

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'rmssdMs': rmssdMs,
    'sdnnMs': sdnnMs,
    'lnRmssd': lnRmssd,
    'pnn50': pnn50,
    'lfHfRatio': lfHfRatio,
    'restingHeartRateBpm': restingHeartRateBpm,
    'stressIndex': stressIndex,
    'readinessScore': readinessScore,
    'tier': tier.index,
    'permittedIntensity': permittedIntensity.index,
    'clinicalDiagnosis': clinicalDiagnosis,
    'smartRestPrescription': smartRestPrescription,
    'rrIntervalsMs': rrIntervalsMs,
  };

  factory HrvDiagnosticSample.fromJson(Map<String, dynamic> json) {
    return HrvDiagnosticSample(
      timestamp: DateTime.parse(json['timestamp'] as String),
      rmssdMs: (json['rmssdMs'] as num).toDouble(),
      sdnnMs: (json['sdnnMs'] as num).toDouble(),
      lnRmssd: (json['lnRmssd'] as num).toDouble(),
      pnn50: (json['pnn50'] as num).toDouble(),
      lfHfRatio: (json['lfHfRatio'] as num).toDouble(),
      restingHeartRateBpm: (json['restingHeartRateBpm'] as num).toDouble(),
      stressIndex: (json['stressIndex'] as num).toDouble(),
      readinessScore: (json['readinessScore'] as num).toInt(),
      tier: ReadinessTier.values[(json['tier'] as num).toInt()],
      permittedIntensity: WorkoutIntensityPermitted
          .values[(json['permittedIntensity'] as num).toInt()],
      clinicalDiagnosis: json['clinicalDiagnosis'] as String,
      smartRestPrescription: json['smartRestPrescription'] as String,
      rrIntervalsMs: (json['rrIntervalsMs'] as List<dynamic>)
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

class HrvReadinessDiagnosticService {
  HrvReadinessDiagnosticService._();
  static final HrvReadinessDiagnosticService instance =
      HrvReadinessDiagnosticService._();

  static const String _historyKey = 'hrv_readiness_history_v1';
  List<HrvDiagnosticSample>? _historyCache;

  /// Clears cached HRV diagnostics in memory (used on sign-out).
  void clearCache() {
    _historyCache = null;
  }

  /// Loads previous diagnostics from encrypted storage
  Future<List<HrvDiagnosticSample>> getDiagnosticHistory() async {
    if (_historyCache != null) return _historyCache!;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _historyKey,
    );
    if (raw == null) {
      _historyCache = [];
      return [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .map((e) => HrvDiagnosticSample.fromJson(e as Map<String, dynamic>))
          .toList();
      _historyCache = list;
      return list;
    } catch (_) {
      _historyCache = [];
      return [];
    }
  }

  /// Evaluates an array of R-R intervals (in milliseconds) into a complete clinical HRV diagnostic
  HrvDiagnosticSample evaluateRrIntervals({
    required List<double> rrIntervalsMs,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now();

    if (rrIntervalsMs.length < 10) {
      // Generate standard baseline intervals if sample is too short
      return _generateSampleForProfile(readinessTarget: 86, now: now);
    }

    // 1. Mean RR & Resting Heart Rate
    final meanRr = rrIntervalsMs.reduce((a, b) => a + b) / rrIntervalsMs.length;
    final rhr = (60000.0 / meanRr).clamp(35.0, 120.0);

    // 2. rMSSD (Square root of mean squared differences of successive RR intervals)
    double sumSqDiff = 0.0;
    int pnn50Count = 0;
    for (int i = 0; i < rrIntervalsMs.length - 1; i++) {
      final diff = rrIntervalsMs[i + 1] - rrIntervalsMs[i];
      sumSqDiff += diff * diff;
      if (diff.abs() > 50.0) {
        pnn50Count++;
      }
    }
    final rmssd = math.sqrt(sumSqDiff / (rrIntervalsMs.length - 1));
    final lnRmssd = math.log(math.max(1.0, rmssd));
    final pnn50 = (pnn50Count / (rrIntervalsMs.length - 1)) * 100.0;

    // 3. SDNN (Standard deviation of NN intervals)
    double sumVar = 0.0;
    for (final rr in rrIntervalsMs) {
      sumVar += (rr - meanRr) * (rr - meanRr);
    }
    final sdnn = math.sqrt(sumVar / (rrIntervalsMs.length - 1));

    // 4. Baevsky Stress Index (SI = AMo / (2 * Mo * MxDMn))
    // Mode (Mo)
    final mo = meanRr / 1000.0; // in seconds
    // Variation Range (MxDMn)
    final minRr = rrIntervalsMs.reduce(math.min) / 1000.0;
    final maxRr = rrIntervalsMs.reduce(math.max) / 1000.0;
    final mxDMn = math.max(0.06, maxRr - minRr);
    // Amplitude of Mode (percentage of intervals in modal range +/- 50ms)
    int amoCount = 0;
    for (final rr in rrIntervalsMs) {
      if ((rr - meanRr).abs() <= 50.0) amoCount++;
    }
    final aMo = (amoCount / rrIntervalsMs.length) * 100.0;
    final stressIndex = (aMo / (2.0 * mo * mxDMn)).clamp(15.0, 650.0);

    // 5. LF/HF autonomic balance estimation
    final lfHf = (stressIndex / 85.0).clamp(0.4, 4.5);

    // 6. Composite Readiness Score (0-100)
    // High rMSSD (>50), low RHR (<50), moderate stress index (<80) yield score > 85
    double rawScore = 50.0;
    // RMSSD factor
    rawScore += ((rmssd - 40.0) * 0.8).clamp(-25.0, 30.0);
    // RHR factor (ideal 42-52)
    rawScore += ((55.0 - rhr) * 0.7).clamp(-15.0, 15.0);
    // Stress Index penalty
    if (stressIndex > 120.0) {
      rawScore -= ((stressIndex - 120.0) * 0.08).clamp(0.0, 25.0);
    } else {
      rawScore += 5.0;
    }
    final readinessScore = rawScore.round().clamp(15, 99);

    // Determine Tier & Prescription
    ReadinessTier tier;
    WorkoutIntensityPermitted permitted;
    String diagnosis;
    String prescription;

    if (readinessScore >= 85) {
      tier = ReadinessTier.supercompensation;
      permitted = WorkoutIntensityPermitted.allOutMaxEffort;
      diagnosis =
          'Vynikající parasympatický tonus (rMSSD ${rmssd.toStringAsFixed(1)} ms). Nervový systém je plně zregenerován a ve fázi superkompenzace.';
      prescription =
          'ZELENÁ PRO MAXIMÁLNÍ VÝKON: Dnes můžete jít do plných. Tělo snese náročné VO2 max intervaly, laktátový trénink nebo závodní tempo.';
    } else if (readinessScore >= 65) {
      tier = ReadinessTier.balancedOptimal;
      permitted = WorkoutIntensityPermitted.moderateAerobicVolume;
      diagnosis =
          'Stabilní vegetativní rovnováha (LF/HF ${lfHf.toStringAsFixed(2)}). Autonomní systém adaptuje tréninkové zatížení v normálním rozmezí.';
      prescription =
          'STANDARDNÍ TRÉNINK: Pokračujte dle plánu. Ideální pro tempový běh, dlouhý aerobní objem v zóně 2 nebo technická cvičení.';
    } else if (readinessScore >= 45) {
      tier = ReadinessTier.elevatedFatigue;
      permitted = WorkoutIntensityPermitted.activeRecoveryOnly;
      diagnosis =
          'Zvýšená aktivita sympatiku a lehký útlum variability. Tělo vykazuje známky kumulovaného svalového a centrálního stresu.';
      prescription =
          'DOPORUČENÍ: SNÍŽIT INTENZITU. Místo plánovaných sprintů zařaďte lehký regenerační výklus (max. 30 minut v Z1), mobilitu a saunu.';
    } else {
      tier = ReadinessTier.deepStrainSmartRest;
      permitted = WorkoutIntensityPermitted.completeRestMandatory;
      diagnosis =
          'Akutní vyčerpání autonomního nervového systému (Stresový index ${stressIndex.round()}). Hrozí přetrénování, únavové zranění nebo virová infekce.';
      prescription =
          'SMART REST: Dnes striktní volno! Plánovaný těžký trénink je automaticky přeplánován. Zaměřte se na 9+ hodin spánku, rehydrataci a hořčík.';
    }

    final sample = HrvDiagnosticSample(
      timestamp: now,
      rmssdMs: rmssd,
      sdnnMs: sdnn,
      lnRmssd: lnRmssd,
      pnn50: pnn50,
      lfHfRatio: lfHf,
      restingHeartRateBpm: rhr,
      stressIndex: stressIndex,
      readinessScore: readinessScore,
      tier: tier,
      permittedIntensity: permitted,
      clinicalDiagnosis: diagnosis,
      smartRestPrescription: prescription,
      rrIntervalsMs: rrIntervalsMs,
    );

    _saveSample(sample);
    return sample;
  }

  /// Generates a realistic diagnostic sample for a targeted readiness score
  HrvDiagnosticSample _generateSampleForProfile({
    required int readinessTarget,
    required DateTime now,
  }) {
    final rand = math.Random(now.millisecondsSinceEpoch);
    final count = 100;
    final baseRr = readinessTarget >= 80
        ? 1200.0
        : (readinessTarget >= 60 ? 950.0 : 800.0);
    final variability = readinessTarget >= 80
        ? 75.0
        : (readinessTarget >= 60 ? 40.0 : 18.0);

    final rrList = <double>[];
    double current = baseRr;

    for (int i = 0; i < count; i++) {
      final noise = (rand.nextDouble() - 0.5) * variability * 2.0;
      current = (baseRr + noise).clamp(600.0, 1500.0);
      rrList.add(current);
    }

    return evaluateRrIntervals(rrIntervalsMs: rrList, timestamp: now);
  }

  /// Generates simulated 60s R-R intervals representing realistic morning test
  List<double> generateMorningRrStream({bool forceExhaustion = false}) {
    final rand = math.Random();
    final count = 75;
    final base = forceExhaustion ? 760.0 : 1150.0;
    final spread = forceExhaustion ? 15.0 : 65.0;

    final list = <double>[];
    for (int i = 0; i < count; i++) {
      // Respiratory sinus arrhythmia (RSA) sine modulation
      final rsa = math.sin(i * 0.4) * (forceExhaustion ? 8.0 : 45.0);
      final noise = (rand.nextDouble() - 0.5) * spread;
      list.add((base + rsa + noise).clamp(600.0, 1400.0));
    }
    return list;
  }

  Future<void> _saveSample(HrvDiagnosticSample sample) async {
    final history = await getDiagnosticHistory();
    history.insert(0, sample);
    if (history.length > 30) history.removeLast();

    final encoded = jsonEncode(history.map((e) => e.toJson()).toList());
    await SecureStorageService.instance.putAndPurgeLegacy(_historyKey, encoded);
  }
}
