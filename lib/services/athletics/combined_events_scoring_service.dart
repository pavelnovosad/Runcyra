import 'dart:math' as math;

/// Event type categorization defining the mathematical scoring curve formula.
enum CombinedEventCategory {
  track, // Time in seconds (lower is better): P = a * (b - T)^c
  jump, // Distance in centimetres (higher is better): P = a * (D - b)^c
  throwEvent, // Distance in metres (higher is better): P = a * (D - b)^c
}

/// Competition variant supported by World Athletics regulations.
enum CombinedEventType {
  decathlon,
  heptathlon,
  indoorHeptathlonMen,
  indoorPentathlonWomen,
}

/// Definition of an individual combined event discipline with IAAF formula coefficients.
class CombinedEventDiscipline {
  final String code;
  final String nameEn;
  final String nameCs;
  final CombinedEventCategory category;
  final double a;
  final double b;
  final double c;
  final int day; // 1 or 2
  final String unit; // 's', 'm', 'cm'

  const CombinedEventDiscipline({
    required this.code,
    required this.nameEn,
    required this.nameCs,
    required this.category,
    required this.a,
    required this.b,
    required this.c,
    required this.day,
    required this.unit,
  });

  /// Calculates official World Athletics points for a given [rawMark].
  ///
  /// For track events: [rawMark] in seconds (e.g. 10.42 or 258.20 for 1500m).
  /// For jumps: [rawMark] in metres (e.g. 7.64, converted to 764.0 cm internally).
  /// For throws: [rawMark] in metres (e.g. 15.80, 68.40).
  int calculatePoints(double rawMark) {
    if (rawMark <= 0) return 0;

    double pointsFloat = 0.0;
    switch (category) {
      case CombinedEventCategory.track:
        if (rawMark < b) {
          pointsFloat = a * math.pow(b - rawMark, c);
        }
        break;
      case CombinedEventCategory.jump:
        final cm = rawMark * 100.0;
        if (cm > b) {
          pointsFloat = a * math.pow(cm - b, c);
        }
        break;
      case CombinedEventCategory.throwEvent:
        if (rawMark > b) {
          pointsFloat = a * math.pow(rawMark - b, c);
        }
        break;
    }

    if (pointsFloat.isNaN || pointsFloat.isInfinite || pointsFloat <= 0) {
      return 0;
    }
    // World Athletics rules strictly specify flooring (rounding down)
    return pointsFloat.floor();
  }

  /// Inversely calculates the target performance mark required to earn [targetPoints].
  ///
  /// Returns target seconds for track events, or target metres for jumps and throws.
  double calculateRequiredMark(int targetPoints) {
    if (targetPoints <= 0) return 0.0;

    final term = math.pow(targetPoints / a, 1.0 / c).toDouble();
    switch (category) {
      case CombinedEventCategory.track:
        final seconds = b - term;
        return seconds > 0 ? seconds : 0.0;
      case CombinedEventCategory.jump:
        final cm = b + term;
        return cm / 100.0; // Return in metres
      case CombinedEventCategory.throwEvent:
        return b + term; // Return in metres
    }
  }

  /// Formats raw numerical mark into human-readable notation (e.g. "10.42 s", "4:18.20", "7.64 m").
  String formatMark(double mark) {
    if (code == '1500m' || code == '1000m' || code == '800m') {
      final totalSeconds = mark;
      final minutes = totalSeconds ~/ 60;
      final remSec = totalSeconds - (minutes * 60);
      final secStr = remSec.toStringAsFixed(2).padLeft(5, '0');
      return '$minutes:$secStr';
    }
    if (category == CombinedEventCategory.track) {
      return '${mark.toStringAsFixed(2)} s';
    }
    return '${mark.toStringAsFixed(2)} m';
  }

  bool get isTime => category == CombinedEventCategory.track;
}

typedef CombinedDiscipline = CombinedEventDiscipline;

/// Score entry for an individual event in a scorecard.
class CombinedEventScoreEntry {
  final CombinedEventDiscipline discipline;
  final double rawMark;
  final int points;

  const CombinedEventScoreEntry({
    required this.discipline,
    required this.rawMark,
    required this.points,
  });

  double get mark => rawMark;
  String get formattedMark => discipline.formatMark(rawMark);
}

/// Complete combined events evaluation report.
class CombinedEventsReport {
  final CombinedEventType eventType;
  final List<CombinedEventScoreEntry> entries;
  final int day1Points;
  final int day2Points;
  final int totalPoints;
  final String
  masterTier; // e.g. "Olympian (9000+)", "World Class (8500+)", "Elite (8000+)"
  final Map<String, int> categoryPoints; // track, jump, throw
  final String balanceDiagnosisCs;

  const CombinedEventsReport({
    required this.eventType,
    required this.entries,
    required this.day1Points,
    required this.day2Points,
    required this.totalPoints,
    required this.masterTier,
    required this.categoryPoints,
    required this.balanceDiagnosisCs,
  });
}

/// Official World Athletics Combined Events Scoring & Simulation Service.
class CombinedEventsScoringService {
  const CombinedEventsScoringService();

  static const CombinedEventsScoringService instance =
      CombinedEventsScoringService();

  // ──────────────────────────────────────────────────────────────────────────
  // World Athletics Official Discipline Definitions
  // ──────────────────────────────────────────────────────────────────────────

  // Men's Decathlon Disciplines
  static const decathlon100m = CombinedEventDiscipline(
    code: '100m',
    nameEn: '100m Sprint',
    nameCs: '100 m sprint',
    category: CombinedEventCategory.track,
    a: 25.4347,
    b: 18.0,
    c: 1.81,
    day: 1,
    unit: 's',
  );

  static const decathlonLongJump = CombinedEventDiscipline(
    code: 'LJ',
    nameEn: 'Long Jump',
    nameCs: 'Skok daleký',
    category: CombinedEventCategory.jump,
    a: 0.14354,
    b: 220.0,
    c: 1.40,
    day: 1,
    unit: 'm',
  );

  static const decathlonShotPut = CombinedEventDiscipline(
    code: 'SP',
    nameEn: 'Shot Put',
    nameCs: 'Vrh koulí',
    category: CombinedEventCategory.throwEvent,
    a: 51.39,
    b: 1.5,
    c: 1.05,
    day: 1,
    unit: 'm',
  );

  static const decathlonHighJump = CombinedEventDiscipline(
    code: 'HJ',
    nameEn: 'High Jump',
    nameCs: 'Skok vysoký',
    category: CombinedEventCategory.jump,
    a: 0.8465,
    b: 75.0,
    c: 1.42,
    day: 1,
    unit: 'm',
  );

  static const decathlon400m = CombinedEventDiscipline(
    code: '400m',
    nameEn: '400m Dash',
    nameCs: 'Běh na 400 m',
    category: CombinedEventCategory.track,
    a: 1.53775,
    b: 82.0,
    c: 1.81,
    day: 1,
    unit: 's',
  );

  static const decathlon110mHurdles = CombinedEventDiscipline(
    code: '110H',
    nameEn: '110m Hurdles',
    nameCs: '110 m překážek',
    category: CombinedEventCategory.track,
    a: 5.74352,
    b: 28.5,
    c: 1.92,
    day: 2,
    unit: 's',
  );

  static const decathlonDiscusThrow = CombinedEventDiscipline(
    code: 'DT',
    nameEn: 'Discus Throw',
    nameCs: 'Hod diskem',
    category: CombinedEventCategory.throwEvent,
    a: 12.91,
    b: 4.0,
    c: 1.10,
    day: 2,
    unit: 'm',
  );

  static const decathlonPoleVault = CombinedEventDiscipline(
    code: 'PV',
    nameEn: 'Pole Vault',
    nameCs: 'Skok o tyči',
    category: CombinedEventCategory.jump,
    a: 0.2797,
    b: 100.0,
    c: 1.35,
    day: 2,
    unit: 'm',
  );

  static const decathlonJavelinThrow = CombinedEventDiscipline(
    code: 'JT',
    nameEn: 'Javelin Throw',
    nameCs: 'Hod oštěpem',
    category: CombinedEventCategory.throwEvent,
    a: 10.14,
    b: 7.0,
    c: 1.08,
    day: 2,
    unit: 'm',
  );

  static const decathlon1500m = CombinedEventDiscipline(
    code: '1500m',
    nameEn: '1500m Final',
    nameCs: 'Běh na 1500 m',
    category: CombinedEventCategory.track,
    a: 0.03768,
    b: 480.0,
    c: 1.85,
    day: 2,
    unit: 's',
  );

  static const List<CombinedEventDiscipline> decathlonDisciplines = [
    decathlon100m,
    decathlonLongJump,
    decathlonShotPut,
    decathlonHighJump,
    decathlon400m,
    decathlon110mHurdles,
    decathlonDiscusThrow,
    decathlonPoleVault,
    decathlonJavelinThrow,
    decathlon1500m,
  ];

  // Women's Heptathlon Disciplines
  static const heptathlon100mHurdles = CombinedEventDiscipline(
    code: '100H',
    nameEn: '100m Hurdles',
    nameCs: '100 m překážek',
    category: CombinedEventCategory.track,
    a: 9.23076,
    b: 26.7,
    c: 1.835,
    day: 1,
    unit: 's',
  );

  static const heptathlonHighJump = CombinedEventDiscipline(
    code: 'HJ',
    nameEn: 'High Jump',
    nameCs: 'Skok vysoký',
    category: CombinedEventCategory.jump,
    a: 1.84523,
    b: 75.0,
    c: 1.348,
    day: 1,
    unit: 'm',
  );

  static const heptathlonShotPut = CombinedEventDiscipline(
    code: 'SP',
    nameEn: 'Shot Put',
    nameCs: 'Vrh koulí',
    category: CombinedEventCategory.throwEvent,
    a: 56.0211,
    b: 1.50,
    c: 1.05,
    day: 1,
    unit: 'm',
  );

  static const heptathlon200m = CombinedEventDiscipline(
    code: '200m',
    nameEn: '200m Sprint',
    nameCs: 'Běh na 200 m',
    category: CombinedEventCategory.track,
    a: 4.99087,
    b: 42.5,
    c: 1.81,
    day: 1,
    unit: 's',
  );

  static const heptathlonLongJump = CombinedEventDiscipline(
    code: 'LJ',
    nameEn: 'Long Jump',
    nameCs: 'Skok daleký',
    category: CombinedEventCategory.jump,
    a: 0.188807,
    b: 210.0,
    c: 1.41,
    day: 2,
    unit: 'm',
  );

  static const heptathlonJavelinThrow = CombinedEventDiscipline(
    code: 'JT',
    nameEn: 'Javelin Throw',
    nameCs: 'Hod oštěpem',
    category: CombinedEventCategory.throwEvent,
    a: 15.9803,
    b: 3.80,
    c: 1.04,
    day: 2,
    unit: 'm',
  );

  static const heptathlon800m = CombinedEventDiscipline(
    code: '800m',
    nameEn: '800m Final',
    nameCs: 'Běh na 800 m',
    category: CombinedEventCategory.track,
    a: 0.11193,
    b: 254.0,
    c: 1.88,
    day: 2,
    unit: 's',
  );

  static const List<CombinedEventDiscipline> heptathlonDisciplines = [
    heptathlon100mHurdles,
    heptathlonHighJump,
    heptathlonShotPut,
    heptathlon200m,
    heptathlonLongJump,
    heptathlonJavelinThrow,
    heptathlon800m,
  ];

  /// Returns discipline list for given competition type.
  List<CombinedEventDiscipline> getDisciplines(CombinedEventType type) {
    switch (type) {
      case CombinedEventType.decathlon:
        return decathlonDisciplines;
      case CombinedEventType.heptathlon:
        return heptathlonDisciplines;
      case CombinedEventType.indoorHeptathlonMen:
        return [
          const CombinedEventDiscipline(
            code: '60m',
            nameEn: '60m Sprint',
            nameCs: '60 m sprint',
            category: CombinedEventCategory.track,
            a: 58.0150,
            b: 11.5,
            c: 1.81,
            day: 1,
            unit: 's',
          ),
          decathlonLongJump,
          decathlonShotPut,
          decathlonHighJump,
          const CombinedEventDiscipline(
            code: '60H',
            nameEn: '60m Hurdles',
            nameCs: '60 m překážek',
            category: CombinedEventCategory.track,
            a: 20.5173,
            b: 15.5,
            c: 1.92,
            day: 2,
            unit: 's',
          ),
          decathlonPoleVault,
          const CombinedEventDiscipline(
            code: '1000m',
            nameEn: '1000m Final',
            nameCs: 'Běh na 1000 m',
            category: CombinedEventCategory.track,
            a: 0.08713,
            b: 305.5,
            c: 1.85,
            day: 2,
            unit: 's',
          ),
        ];
      case CombinedEventType.indoorPentathlonWomen:
        return [
          const CombinedEventDiscipline(
            code: '60H',
            nameEn: '60m Hurdles',
            nameCs: '60 m překážek',
            category: CombinedEventCategory.track,
            a: 20.0479,
            b: 17.0,
            c: 1.835,
            day: 1,
            unit: 's',
          ),
          heptathlonHighJump,
          heptathlonShotPut,
          heptathlonLongJump,
          heptathlon800m,
        ];
    }
  }

  /// Calculates complete scorecard report for the provided [marksByCode].
  CombinedEventsReport evaluateScorecard({
    required CombinedEventType type,
    required Map<String, double> marksByCode,
  }) {
    final disciplines = getDisciplines(type);
    final entries = <CombinedEventScoreEntry>[];

    int day1 = 0;
    int day2 = 0;
    int trackPoints = 0;
    int jumpPoints = 0;
    int throwPoints = 0;

    for (final disc in disciplines) {
      final rawMark = marksByCode[disc.code] ?? 0.0;
      final pts = disc.calculatePoints(rawMark);
      entries.add(
        CombinedEventScoreEntry(
          discipline: disc,
          rawMark: rawMark,
          points: pts,
        ),
      );

      if (disc.day == 1) {
        day1 += pts;
      } else {
        day2 += pts;
      }

      switch (disc.category) {
        case CombinedEventCategory.track:
          trackPoints += pts;
          break;
        case CombinedEventCategory.jump:
          jumpPoints += pts;
          break;
        case CombinedEventCategory.throwEvent:
          throwPoints += pts;
          break;
      }
    }

    final total = day1 + day2;

    // Master tier determination
    String masterTier;
    if (type == CombinedEventType.decathlon) {
      if (total >= 9000) {
        masterTier = 'Olympijská legenda (9000+)';
      } else if (total >= 8500) {
        masterTier = 'Světová extratřída (8500+)';
      } else if (total >= 8000) {
        masterTier = 'Mistrovská úroveň (8000+)';
      } else if (total >= 7000) {
        masterTier = 'Národní špička (7000+)';
      } else if (total >= 6000) {
        masterTier = 'Pokročilý vícebojař (6000+)';
      } else {
        masterTier = 'Rozvíjející se vícebojař';
      }
    } else {
      if (total >= 6800) {
        masterTier = 'Olympijská medaile (6800+)';
      } else if (total >= 6400) {
        masterTier = 'Světová špička (6400+)';
      } else if (total >= 5800) {
        masterTier = 'Mistrovská úroveň (5800+)';
      } else if (total >= 5000) {
        masterTier = 'Národní špička (5000+)';
      } else {
        masterTier = 'Rozvíjející se vícebojařka';
      }
    }

    // Athlete balance diagnosis
    final totalDiscs = disciplines.length;
    final double avgPts = totalDiscs > 0
        ? (total / totalDiscs).toDouble()
        : 0.0;
    final balanceDiagnosis = _diagnoseBalance(
      entries: entries,
      avgPts: avgPts,
      trackPts: trackPoints,
      jumpPts: jumpPoints,
      throwPts: throwPoints,
    );

    return CombinedEventsReport(
      eventType: type,
      entries: entries,
      day1Points: day1,
      day2Points: day2,
      totalPoints: total,
      masterTier: masterTier,
      categoryPoints: {
        'track': trackPoints,
        'jump': jumpPoints,
        'throw': throwPoints,
      },
      balanceDiagnosisCs: balanceDiagnosis,
    );
  }

  /// Calculates the required mark in the final discipline to reach a [targetTotal].
  ///
  /// Returns target time in seconds (for 1500m or 800m) or null if target is already met or impossible.
  double? calculateFinalEventRequirement({
    required CombinedEventType type,
    required Map<String, double> marksByCode,
    required int targetTotal,
  }) {
    final disciplines = getDisciplines(type);
    if (disciplines.isEmpty) return null;

    final finalDiscipline = disciplines.last;
    int currentSum = 0;

    for (final disc in disciplines) {
      if (disc.code == finalDiscipline.code) continue;
      final rawMark = marksByCode[disc.code] ?? 0.0;
      currentSum += disc.calculatePoints(rawMark);
    }

    final pointsNeeded = targetTotal - currentSum;
    if (pointsNeeded <= 0) return 0.0; // Already met!

    final reqMark = finalDiscipline.calculateRequiredMark(pointsNeeded);
    return reqMark;
  }

  String _diagnoseBalance({
    required List<CombinedEventScoreEntry> entries,
    required double avgPts,
    required int trackPts,
    required int jumpPts,
    required int throwPts,
  }) {
    if (entries.isEmpty || avgPts <= 0) {
      return 'Zatím není zadán dostatek výkonů pro diagnostiku rovnováhy.';
    }

    final strongDisciplines = entries
        .where((e) => e.points >= avgPts + 60)
        .map((e) => e.discipline.nameCs)
        .toList();
    final weakDisciplines = entries
        .where((e) => e.points <= avgPts - 60)
        .map((e) => e.discipline.nameCs)
        .toList();

    final buffer = StringBuffer();
    if (strongDisciplines.isNotEmpty) {
      buffer.write('Silné disciplíny: ${strongDisciplines.join(", ")}. ');
    }
    if (weakDisciplines.isNotEmpty) {
      buffer.write('Prostor pro zisk bodů: ${weakDisciplines.join(", ")}. ');
    }

    if (throwPts > 0 && trackPts > 0 && throwPts < trackPts * 0.7) {
      buffer.write(
        'Dominance běžecké rychlosti s rezervou ve vrhačské explozivitě.',
      );
    } else if (throwPts > 0 && trackPts > 0 && throwPts > trackPts * 1.3) {
      buffer.write(
        'Vynikající silová vrhačská základna, doporučeno zacílit na rychlostní vytrvalost.',
      );
    } else {
      buffer.write('Vyvážený vícebojařský profil bez výrazných propadů.');
    }

    return buffer.toString().trim();
  }
}
