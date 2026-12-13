import '../exercise_catalog.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/models/training/structured_interval_models.dart';
import 'package:athletics_app/models/training/training_plan_scan_models.dart';
import '../ocr/ocr_text_normalizer.dart';

/// Offline parser for scanned training schedules, coach notes, and PDF running plans.
class TrainingPlanParser {
  static final RegExp _weekHeaderRe = RegExp(
    r'^\s*(?:t[ýy]den|week|w)\s*(\d+)\s*[:;\-]?\s*$',
    caseSensitive: false,
  );

  /// Parses raw text from a coach's training plan into a structured [ScannedTrainingPlan].
  ScannedTrainingPlan parse(
    String rawText, {
    PlanSpecialization specialization = PlanSpecialization.tenKmPace,
    DateTime? startDate,
    String? planTitle,
  }) {
    final normalized = OcrTextNormalizer.normalize(rawText);
    final start = startDate ?? _getNextMonday(DateTime.now());
    final lines = normalized.split('\n');
    final days = <PlannedTrainingDay>[];

    // Group text lines by day, handling multi-week sequences and headers
    final dayChunks = _chunkLinesByDay(lines);

    if (dayChunks.isEmpty) {
      // Fallback: parse every non-empty line as a sequential training day
      int dayOffset = 0;
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || _isNoiseOrMetaLine(trimmed)) continue;
        final date = start.add(Duration(days: dayOffset));
        final day = _parseDayContent(
          dayName: _getCzechDayName(date.weekday),
          date: date,
          content: trimmed,
          specialization: specialization,
        );
        days.add(day);
        dayOffset++;
      }
    } else {
      for (final entry in dayChunks) {
        DateTime date;
        if (entry.exactDate != null) {
          date = entry.exactDate!;
        } else {
          final dayIndex = entry.weekdayIndex; // 1 (Mon) to 7 (Sun)
          final daysFromWeekStart = dayIndex - 1;
          date = start.add(
            Duration(days: entry.weekIndex * 7 + daysFromWeekStart),
          );
        }

        final combinedContent = entry.contentLines.join(' ').trim();
        final day = _parseDayContent(
          dayName: entry.dayName,
          date: date,
          content: combinedContent,
          specialization: specialization,
        );
        days.add(day);
      }
    }

    // Sort chronologically by date
    days.sort((a, b) => a.date.compareTo(b.date));

    final title = planTitle ?? _generatePlanTitle(specialization, days);

    return ScannedTrainingPlan(
      id: 'plan_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      specialization: specialization,
      startDate: days.isNotEmpty ? days.first.date : start,
      days: days,
      rawOcrText: rawText,
      coachNotes: _extractCoachNotes(normalized),
    );
  }

  /// Parses the textual content of a single day.
  PlannedTrainingDay _parseDayContent({
    required String dayName,
    required DateTime date,
    required String content,
    required PlanSpecialization specialization,
  }) {
    final lower = content.toLowerCase();

    // 1. Check for Rest / Recovery
    if (_isRestDay(lower)) {
      final isRecovery =
          lower.contains('regenerace') ||
          lower.contains('sauna') ||
          lower.contains('masáž') ||
          lower.contains('strečink') ||
          lower.contains('stretching') ||
          lower.contains('mobilita') ||
          lower.contains('jóga') ||
          lower.contains('výklus');

      return PlannedTrainingDay(
        id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
        date: date,
        dayName: dayName,
        trainingType: isRecovery ? TrainingType.recovery : TrainingType.rest,
        title: isRecovery
            ? 'Aktivní regenerace & Mobilita'
            : 'Volný den / Odpočinek',
        description: content,
        isCompleted: false,
      );
    }

    // 2. Check for Race / Competition / Test
    if (_isRaceDay(lower)) {
      final distanceKm = _extractDistanceKm(content);
      final durationMin = _extractDurationMinutes(content);
      return PlannedTrainingDay(
        id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
        date: date,
        dayName: dayName,
        trainingType: TrainingType.race,
        title: 'Závod / Test výkonnosti',
        description: content,
        targetDistanceKm: distanceKm ?? _defaultRaceDistance(specialization),
        targetDurationMinutes: durationMin,
        isCompleted: false,
      );
    }

    // 3. Check for Cross-Training (Cycling, Swimming, Elliptical)
    if (_isCrossTrainingDay(lower)) {
      final distanceKm = _extractDistanceKm(content);
      final durationMin = _extractDurationMinutes(content);
      return PlannedTrainingDay(
        id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
        date: date,
        dayName: dayName,
        trainingType: TrainingType.crossTraining,
        title: _crossTrainingTitle(lower),
        description: content,
        targetDistanceKm: distanceKm,
        targetDurationMinutes: durationMin ?? 60,
        isCompleted: false,
      );
    }

    // 4. Check for Gym / Strength
    if (_isStrengthDay(lower)) {
      final exercises = _extractStrengthExercises(content);
      final durationMin = _extractDurationMinutes(content) ?? 60;
      return PlannedTrainingDay(
        id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
        date: date,
        dayName: dayName,
        trainingType: TrainingType.strength,
        title: _strengthTitle(lower),
        description: content,
        strengthExercises: exercises,
        targetDurationMinutes: durationMin,
        isCompleted: false,
      );
    }

    // 5. Check for Structured Intervals
    final intervalWorkout = parseStructuredIntervals(
      content,
      specialization: specialization,
    );
    if (intervalWorkout != null) {
      return PlannedTrainingDay(
        id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
        date: date,
        dayName: dayName,
        trainingType: TrainingType.intervals,
        title: intervalWorkout.name,
        description: content,
        targetDistanceKm: intervalWorkout.totalDistanceKm,
        targetDurationMinutes: (intervalWorkout.totalDistanceKm * 5.0).round(),
        structuredWorkout: intervalWorkout,
        isCompleted: false,
      );
    }

    // 6. Regular Running (Easy Run, Tempo Run, Long Run, Recovery)
    final distanceKm = _extractDistanceKm(content);
    final durationMin = _extractDurationMinutes(content);

    TrainingType trainingType = TrainingType.easyRun;
    String title = 'Běžecký trénink';

    if (lower.contains('long') ||
        lower.contains('dlouhý') ||
        lower.contains('objem') ||
        (distanceKm != null && distanceKm >= 14.0) ||
        (durationMin != null && durationMin >= 80)) {
      trainingType = TrainingType.longRun;
      title = 'Dlouhý běh (Long Run)';
    } else if (lower.contains('tempo') ||
        lower.contains('prahový') ||
        lower.contains('threshold') ||
        lower.contains('fartlek') ||
        lower.contains('stupňovaný') ||
        lower.contains('progres')) {
      trainingType = TrainingType.tempoRun;
      title = lower.contains('fartlek') ? 'Fartlek' : 'Tempový běh';
    } else if (lower.contains('regenerační') ||
        lower.contains('výklus') ||
        (distanceKm != null && distanceKm <= 5.0)) {
      trainingType = TrainingType.recovery;
      title = 'Regenerační lehký výklus';
    } else {
      title = 'Volný vytrvalostní běh';
    }

    final effectiveDistance =
        distanceKm ??
        (durationMin != null
            ? double.parse((durationMin / 5.5).toStringAsFixed(1))
            : 8.0);

    final effectiveDuration = durationMin ?? (effectiveDistance * 5.5).round();

    return PlannedTrainingDay(
      id: 'day_${date.millisecondsSinceEpoch}_${daysNonce++}',
      date: date,
      dayName: dayName,
      trainingType: trainingType,
      title: title,
      description: content,
      targetDistanceKm: effectiveDistance,
      targetDurationMinutes: effectiveDuration,
      isCompleted: false,
    );
  }

  static int daysNonce = 0;

  /// Parses structured interval formulas from text.
  /// Example: "Rozklus 2 km + 6x 1000m v tempu 3:55/km s meziklusem 90s + výklus 2 km"
  StructuredIntervalWorkout? parseStructuredIntervals(
    String text, {
    PlanSpecialization specialization = PlanSpecialization.tenKmPace,
  }) {
    final lower = text.toLowerCase();

    // Check for interval repeat markers: e.g. "6x 1000m", "8 x 400", "5x 1km", "4x 3 min"
    final repeatRegExp = RegExp(
      r'(\d+)\s*(?:x|\*)\s*(\d+(?:[.,]\d+)?)\s*(m|km|min|s)?\b',
      caseSensitive: false,
    );
    final repeatMatches = repeatRegExp.allMatches(lower).toList();

    if (repeatMatches.isEmpty &&
        !lower.contains('interval') &&
        !lower.contains('opakování') &&
        !lower.contains('úseky') &&
        !lower.contains('kopce')) {
      return null;
    }

    IntervalStep? warmup;
    IntervalStep? cooldown;
    final repeatBlocks = <RepeatBlock>[];

    // 1. Warmup / Rozklus detection: e.g. "Rozklus 2 km", "2km RK", "rozcvička 15 min"
    final warmupMatch = RegExp(
      r'(?:rozklus|rk|warmup|rozcvi[čc]ka)\s*(\d+(?:[.,]\d+)?)\s*(km|m|min)?',
      caseSensitive: false,
    ).firstMatch(lower);

    if (warmupMatch != null) {
      final val =
          double.tryParse((warmupMatch.group(1) ?? '2').replaceAll(',', '.')) ??
          2.0;
      final unit = warmupMatch.group(2) ?? 'km';
      if (unit == 'km') {
        warmup = IntervalStep.warmup(
          distanceMeters: val * 1000.0,
          name: 'Rozklus',
        );
      } else if (unit == 'm') {
        warmup = IntervalStep.warmup(distanceMeters: val, name: 'Rozklus');
      } else {
        warmup = IntervalStep.warmup(
          durationSeconds: (val * 60).round(),
          name: 'Rozcvička',
        );
      }
    } else if (lower.contains('rozklus') || lower.contains('rk')) {
      warmup = IntervalStep.warmup(distanceMeters: 2000.0, name: 'Rozklus');
    }

    // 2. Cooldown / Výklus detection: e.g. "výklus 2 km", "2km VK", "vyklus 10 min"
    final cooldownMatch = RegExp(
      r'(?:v[ýy]klus|vk|cooldown|zklidn[ěe]n[íi])\s*(\d+(?:[.,]\d+)?)\s*(km|m|min)?',
      caseSensitive: false,
    ).firstMatch(lower);

    if (cooldownMatch != null) {
      final val =
          double.tryParse(
            (cooldownMatch.group(1) ?? '2').replaceAll(',', '.'),
          ) ??
          2.0;
      final unit = cooldownMatch.group(2) ?? 'km';
      if (unit == 'km') {
        cooldown = IntervalStep.cooldown(
          distanceMeters: val * 1000.0,
          name: 'Výklus',
        );
      } else if (unit == 'm') {
        cooldown = IntervalStep.cooldown(distanceMeters: val, name: 'Výklus');
      } else {
        cooldown = IntervalStep.cooldown(
          durationSeconds: (val * 60).round(),
          name: 'Výklus',
        );
      }
    } else if (lower.contains('výklus') ||
        lower.contains('vyklus') ||
        lower.contains('vk')) {
      cooldown = IntervalStep.cooldown(distanceMeters: 2000.0, name: 'Výklus');
    }

    // 3. Repeat Blocks extraction
    // Target Pace extraction: e.g. "v tempu 3:55/km", "@ 3:55", "tempo 4:00"
    final paceMatch = RegExp(
      r'(?:v\s*tempu|tempo|@|\/km)?\s*(\d{1,2}):(\d{2})(?:\s*\/km)?',
    ).firstMatch(lower);

    int targetPaceSec = specialization.defaultIntervalPaceSeconds;
    if (paceMatch != null) {
      final mins = int.tryParse(paceMatch.group(1) ?? '3') ?? 3;
      final secs = int.tryParse(paceMatch.group(2) ?? '55') ?? 55;
      targetPaceSec = mins * 60 + secs;
    }

    // Recovery / Rest extraction: e.g. "meziklusem 90s", "pauza 60s", "meziklus 200m", "meziklus 1:30"
    // Handle M:SS rest format (e.g. 1:30 -> 90s)
    final restMatchMss = RegExp(
      r'(?:meziklus|meziklusem|pauza|odpo[čc]inek|p\:)\s*(\d{1,2}):(\d{2})',
      caseSensitive: false,
    ).firstMatch(lower);

    final restMatch = RegExp(
      r'(?:meziklus|meziklusem|pauza|odpo[čc]inek|p\:)\s*(\d+(?:[.,]\d+)?)\s*(s|sec|sek|min|m|km|\x27|\x22)?',
      caseSensitive: false,
    ).firstMatch(lower);

    double? recMeters;
    int? recSeconds = 90; // Default 90s rest

    if (restMatchMss != null) {
      final mins = int.tryParse(restMatchMss.group(1) ?? '1') ?? 1;
      final secs = int.tryParse(restMatchMss.group(2) ?? '30') ?? 30;
      recSeconds = mins * 60 + secs;
    } else if (restMatch != null) {
      final restVal =
          double.tryParse((restMatch.group(1) ?? '90').replaceAll(',', '.')) ??
          90.0;
      final restUnit = (restMatch.group(2) ?? 's').toLowerCase();

      if (restUnit == "'" || restUnit.startsWith('min')) {
        recSeconds = (restVal * 60).round();
      } else if (restUnit.startsWith('m') && !restUnit.startsWith('min')) {
        recMeters = restVal;
        recSeconds = null;
      } else if (restUnit == 'km') {
        recMeters = restVal * 1000.0;
        recSeconds = null;
      } else {
        recSeconds = restVal.round();
      }
    }

    final workTarget = StepTarget.pace(secondsPerKm: targetPaceSec);

    // Process all repeat matches (supports multiple blocks like 4x 800m + 4x 200m)
    for (final rMatch in repeatMatches) {
      final repeatCount = int.tryParse(rMatch.group(1) ?? '6') ?? 6;
      final rawDistance =
          double.tryParse((rMatch.group(2) ?? '1000').replaceAll(',', '.')) ??
          1000.0;
      final distUnit = (rMatch.group(3) ?? 'm').toLowerCase();

      double workMeters = rawDistance;
      int? workSeconds;

      if (distUnit == 'km') {
        workMeters = rawDistance * 1000.0;
      } else if (distUnit == 'min') {
        workMeters = 0;
        workSeconds = (rawDistance * 60).round();
      } else if (distUnit == 's') {
        workMeters = 0;
        workSeconds = rawDistance.round();
      }

      final workStep = IntervalStep.work(
        name: '${rMatch.group(2)}$distUnit interval',
        distanceMeters: workMeters > 0 ? workMeters : null,
        durationSeconds: workSeconds,
        target: workTarget,
      );

      final recStep = IntervalStep.recovery(
        name: recMeters != null
            ? 'Meziklus ${recMeters.round()}m'
            : 'Meziklus ${recSeconds ?? 90}s',
        distanceMeters: recMeters,
        durationSeconds: recSeconds,
        target: StepTarget.open(),
      );

      repeatBlocks.add(
        RepeatBlock(
          id: 'rep_${DateTime.now().microsecondsSinceEpoch}_${repeatBlocks.length}',
          repeatCount: repeatCount,
          steps: [workStep, recStep],
        ),
      );
    }

    final workoutTitle = repeatBlocks.isNotEmpty
        ? 'Intervaly: ${repeatBlocks.first.summary}'
        : 'Strukturovaný intervalový trénink';

    return StructuredIntervalWorkout(
      id: 'interval_${DateTime.now().microsecondsSinceEpoch}',
      name: workoutTitle,
      description: text,
      warmup: warmup,
      repeatBlocks: repeatBlocks,
      cooldown: cooldown,
    );
  }

  /// Extracts distance in kilometers from text (e.g. "8 km", "12.5km", "10 000 m", "5000m").
  double? _extractDistanceKm(String text) {
    // 1. Direct kilometer matches: "8 km", "8.5km", "12,5 km"
    final kmMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*km\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (kmMatch != null) {
      return double.tryParse(kmMatch.group(1)!.replaceAll(',', '.'));
    }

    // 2. Distance range: "8-10 km", "10 až 12 km"
    final rangeMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:-|až)\s*(\d+(?:[.,]\d+)?)\s*km\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (rangeMatch != null) {
      final high = double.tryParse(rangeMatch.group(2)!.replaceAll(',', '.'));
      if (high != null) return high;
    }

    // 3. Meters with space: "10 000 m", "5 000 m"
    final spaceMeterMatch = RegExp(
      r'(\d{1,2})\s+000\s*m\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (spaceMeterMatch != null) {
      final k = double.tryParse(spaceMeterMatch.group(1)!);
      if (k != null) return k;
    }

    // 4. Standalone meters for running (>= 1000m): "8000m", "5000 m", "1500m"
    final meterMatch = RegExp(
      r'\b(\d{4,5})\s*m\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (meterMatch != null) {
      final m = double.tryParse(meterMatch.group(1)!);
      if (m != null && m >= 800) return m / 1000.0;
    }

    return null;
  }

  /// Extracts target duration in minutes from text (e.g. "45 min", "60 minut", "1h 15m", "1.5 hodiny").
  int? _extractDurationMinutes(String text) {
    // 1. Combined hours and minutes: e.g. "1h 30m", "1 hod 15 min"
    final hMinMatch = RegExp(
      r'(\d+)\s*(?:h|hod)\s*(\d+)\s*(?:min|m)?\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (hMinMatch != null) {
      final h = int.tryParse(hMinMatch.group(1)!) ?? 0;
      final m = int.tryParse(hMinMatch.group(2)!) ?? 0;
      return h * 60 + m;
    }

    // 2. Fractional hours: e.g. "1.5 hod", "2 hodiny"
    final hMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:h|hod|hodin|hodiny)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (hMatch != null) {
      final h = double.tryParse(hMatch.group(1)!.replaceAll(',', '.'));
      if (h != null) return (h * 60).round();
    }

    // 3. Minutes: e.g. "45 min", "60 minut"
    final minMatch = RegExp(
      r'(\d+)\s*(?:min|minut|minuty)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (minMatch != null) {
      return int.tryParse(minMatch.group(1)!);
    }

    return null;
  }

  /// Checks if day is designated as rest or recovery.
  bool _isRestDay(String text) {
    if (text.contains('volný den') ||
        text.contains('volny den') ||
        text.contains('den volna') ||
        text.contains('rest day') ||
        text.contains('day off')) {
      return true;
    }
    if (text.contains('běh') ||
        text.contains('beh') ||
        text.contains('km') ||
        text.contains('tempo')) {
      return false;
    }
    return text.contains('volno') ||
        text.contains('volný') ||
        text.contains('volny') ||
        text.contains('odpočinek') ||
        text.contains('odpocinek') ||
        text.contains('regenerace') ||
        text.contains('rest') ||
        text.contains('pauza') ||
        text.contains('relax');
  }

  /// Checks if day is designated as race, competition, or benchmark test.
  bool _isRaceDay(String text) {
    return text.contains('závod') ||
        text.contains('race') ||
        text.contains('soutěž') ||
        text.contains('test 5') ||
        text.contains('test 10') ||
        text.contains('5k test') ||
        text.contains('10k test') ||
        text.contains('závodní');
  }

  /// Checks if day is designated as cross-training.
  bool _isCrossTrainingDay(String text) {
    return text.contains('kolo') ||
        text.contains('cyklo') ||
        text.contains('spinning') ||
        text.contains('plavání') ||
        text.contains('swim') ||
        text.contains('trenažér') ||
        text.contains('eliptikal') ||
        text.contains('veslování') ||
        text.contains('veslo') ||
        text.contains('běžky') ||
        text.contains('brusle') ||
        text.contains('cross-training');
  }

  /// Checks if day is designated as gym or strength training.
  bool _isStrengthDay(String text) {
    return text.contains('posilovna') ||
        text.contains('posilka') ||
        text.contains('silový') ||
        text.contains('fitko') ||
        text.contains('gym') ||
        text.contains('core') ||
        text.contains('kruhový') ||
        text.contains('vršek') ||
        text.contains('nohy') ||
        text.contains('břicho') ||
        text.contains('stabilizace') ||
        text.contains('vzpírání') ||
        text.contains('kettlebell') ||
        text.contains('činky') ||
        text.contains('posilování') ||
        text.contains('strength');
  }

  double _defaultRaceDistance(PlanSpecialization spec) {
    switch (spec) {
      case PlanSpecialization.fiveKm:
        return 5.0;
      case PlanSpecialization.tenKmPace:
        return 10.0;
      case PlanSpecialization.halfMarathon:
        return 21.1;
      case PlanSpecialization.marathon:
        return 42.2;
      case PlanSpecialization.sprint400m:
        return 0.4;
      default:
        return 10.0;
    }
  }

  String _crossTrainingTitle(String lower) {
    if (lower.contains('kolo') || lower.contains('cyklo')) {
      return 'Cyklistický trénink (Kolo)';
    }
    if (lower.contains('plav') || lower.contains('swim')) {
      return 'Plavecký trénink';
    }
    if (lower.contains('veslo')) return 'Veslařský trenažér';
    return 'Doplňkový trénink (Cross-training)';
  }

  String _strengthTitle(String lower) {
    if (lower.contains('vršek')) return 'Posilovna - Vršek těla';
    if (lower.contains('nohy')) return 'Posilovna - Dolní končetiny';
    if (lower.contains('core') || lower.contains('břicho')) {
      return 'Silový trénink: Core & Stabilizace';
    }
    if (lower.contains('kruhov')) return 'Kruhový silový trénink';
    return 'Posilovna & Silový trénink';
  }

  /// Quick extraction of exercises for strength days.
  List<ExerciseItem> _extractStrengthExercises(String text) {
    final items = <ExerciseItem>[];
    for (final def in ExerciseCatalog.allExercises) {
      for (final alias in def.aliases) {
        if (text.toLowerCase().contains(alias)) {
          items.add(
            ExerciseItem(
              id: def.id,
              name: def.englishName,
              czechName: def.czechName,
              primaryMuscle: def.primaryMuscle,
              secondaryMuscles: def.secondaryMuscles,
              sets: [
                const WorkoutSet(setNumber: 1, reps: 10, weight: 0),
                const WorkoutSet(setNumber: 2, reps: 10, weight: 0),
                const WorkoutSet(setNumber: 3, reps: 10, weight: 0),
              ],
            ),
          );
          break;
        }
      }
    }
    return items;
  }

  /// Groups multi-line text into days (Po, Út, St, Čt, Pá, So, Ne or Den 1..7),
  /// correctly managing multi-week transitions and explicit week headers.
  List<_DayChunk> _chunkLinesByDay(List<String> lines) {
    final chunks = <_DayChunk>[];
    _DayChunk? currentChunk;

    int currentWeekIndex = 0;
    int lastWeekdayIndex = 0;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // 1. Check for explicit week header like "Týden 1:", "Week 2", "W3"
      final weekHeaderMatch = _weekHeaderRe.firstMatch(line);

      if (weekHeaderMatch != null) {
        final parsedWeek = int.tryParse(weekHeaderMatch.group(1)!) ?? 1;
        currentWeekIndex = (parsedWeek - 1).clamp(0, 52);
        lastWeekdayIndex = 0;
        continue;
      }

      // 2. Check for day prefix
      final dayMatch = _detectDayPrefix(line);
      if (dayMatch != null) {
        // Auto-increment week index if day wraps around (e.g. Sunday -> Monday, or Tue -> Mon)
        if (lastWeekdayIndex > 0 && dayMatch.weekdayIndex <= lastWeekdayIndex) {
          currentWeekIndex++;
        }
        lastWeekdayIndex = dayMatch.weekdayIndex;

        if (currentChunk != null) {
          chunks.add(currentChunk);
        }
        currentChunk = _DayChunk(
          weekdayIndex: dayMatch.weekdayIndex,
          weekIndex: currentWeekIndex,
          dayName: dayMatch.dayName,
          exactDate: dayMatch.exactDate,
          contentLines: dayMatch.remainingText.isNotEmpty
              ? [dayMatch.remainingText]
              : [],
        );
      } else if (currentChunk != null) {
        // Ignore noise headers like "Poznámka:" inside a chunk if it's the start of notes
        if (_isNoiseOrMetaLine(line)) continue;
        currentChunk.contentLines.add(line);
      }
    }

    if (currentChunk != null) {
      chunks.add(currentChunk);
    }

    return chunks;
  }

  /// Detects leading Czech, English, or numbered day prefixes.
  /// Handles with/without diacritics: Po, Ut, St, Ct, Pa, So, Ne; Den 1, Day 1; 28.10.
  _DayPrefixMatch? _detectDayPrefix(String line) {
    // Strip bullet markers first: "-", "*", "•"
    final clean = line.replaceAll(RegExp(r'^\s*[-*•]\s*'), '').trim();

    // 1. Numbered days: "Den 1:", "Den 2", "Day 1", "D1", "1. den:", "1)", "1."
    final numberedMatch = RegExp(
      r'^\s*(?:den|day|d)\s*([1-7])\s*[:;\-\.]?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(clean);

    if (numberedMatch != null) {
      final dayNum = int.tryParse(numberedMatch.group(1)!) ?? 1;
      return _DayPrefixMatch(
        weekdayIndex: dayNum,
        dayName: _getCzechDayName(dayNum),
        remainingText: numberedMatch.group(2) ?? '',
      );
    }

    // 2. Standard weekday names & abbreviations (with or without accents)
    // po/pondělí, út/ut/úterý/utery, st/středa/streda, čt/ct/čtvrtek/ctvrtek, pá/pa/pátek/patek, so/sobota, ne/neděle/nedele
    final weekdayMatch = RegExp(
      r'^\s*(po(?:nd[ěe]l[íi]|ndelek)?|út(?:er[ýy])?|ut(?:er[ýy])?|st(?:[řr]eda)?|[čc]t(?:vrtek)?|pá(?:tek)?|pa(?:tek)?|so(?:bota)?|ne(?:d[ěe]le)?|mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\s*[:;\-\.]?\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(clean);

    if (weekdayMatch != null) {
      final prefix = weekdayMatch.group(1)!.toLowerCase();
      var remaining = weekdayMatch.group(2) ?? '';

      int weekdayIndex = 1;
      String dayName = 'Pondělí';

      if (prefix.startsWith('po') || prefix.startsWith('mon')) {
        weekdayIndex = 1;
        dayName = 'Pondělí';
      } else if (prefix.startsWith('út') ||
          prefix.startsWith('ut') ||
          prefix.startsWith('tue')) {
        weekdayIndex = 2;
        dayName = 'Úterý';
      } else if (prefix.startsWith('st') || prefix.startsWith('wed')) {
        weekdayIndex = 3;
        dayName = 'Středa';
      } else if (prefix.startsWith('čt') ||
          prefix.startsWith('ct') ||
          prefix.startsWith('thu')) {
        weekdayIndex = 4;
        dayName = 'Čtvrtek';
      } else if (prefix.startsWith('pá') ||
          prefix.startsWith('pa') ||
          prefix.startsWith('fri')) {
        weekdayIndex = 5;
        dayName = 'Pátek';
      } else if (prefix.startsWith('so') || prefix.startsWith('sat')) {
        weekdayIndex = 6;
        dayName = 'Sobota';
      } else if (prefix.startsWith('ne') || prefix.startsWith('sun')) {
        weekdayIndex = 7;
        dayName = 'Neděle';
      }

      // Check if remainder has an attached date: e.g. "28.10.: 10 km"
      final attachedDateMatch = RegExp(
        r'^\s*(\d{1,2})\s*\.\s*(\d{1,2})\.?\s*[:;\-]?\s*(.*)$',
      ).firstMatch(remaining);
      DateTime? exactDate;
      if (attachedDateMatch != null) {
        final day = int.tryParse(attachedDateMatch.group(1)!);
        final month = int.tryParse(attachedDateMatch.group(2)!);
        if (day != null &&
            month != null &&
            day >= 1 &&
            day <= 31 &&
            month >= 1 &&
            month <= 12) {
          final year = DateTime.now().year;
          exactDate = DateTime(year, month, day);
          remaining = attachedDateMatch.group(3) ?? '';
        }
      }

      return _DayPrefixMatch(
        weekdayIndex: weekdayIndex,
        dayName: dayName,
        exactDate: exactDate,
        remainingText: remaining,
      );
    }

    // 3. Isolated date prefix: "28.10.: 8 km"
    final isolatedDateMatch = RegExp(
      r'^\s*(\d{1,2})\s*\.\s*(\d{1,2})\.?\s*[:;\-]\s*(.*)$',
    ).firstMatch(clean);

    if (isolatedDateMatch != null) {
      final day = int.tryParse(isolatedDateMatch.group(1)!);
      final month = int.tryParse(isolatedDateMatch.group(2)!);
      if (day != null &&
          month != null &&
          day >= 1 &&
          day <= 31 &&
          month >= 1 &&
          month <= 12) {
        final year = DateTime.now().year;
        final date = DateTime(year, month, day);
        return _DayPrefixMatch(
          weekdayIndex: date.weekday,
          dayName: _getCzechDayName(date.weekday),
          exactDate: date,
          remainingText: isolatedDateMatch.group(3) ?? '',
        );
      }
    }

    return null;
  }

  bool _isNoiseOrMetaLine(String line) {
    final lower = line.toLowerCase();
    return lower.startsWith('poznámka:') ||
        lower.startsWith('trenér:') ||
        lower.startsWith('plán:') ||
        lower.startsWith('autor:');
  }

  DateTime _getNextMonday(DateTime from) {
    final daysUntilMonday = (DateTime.monday - from.weekday + 7) % 7;
    return DateTime(
      from.year,
      from.month,
      from.day,
    ).add(Duration(days: daysUntilMonday == 0 ? 0 : daysUntilMonday));
  }

  String _getCzechDayName(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Pondělí';
      case DateTime.tuesday:
        return 'Úterý';
      case DateTime.wednesday:
        return 'Středa';
      case DateTime.thursday:
        return 'Čtvrtek';
      case DateTime.friday:
        return 'Pátek';
      case DateTime.saturday:
        return 'Sobota';
      case DateTime.sunday:
      default:
        return 'Neděle';
    }
  }

  String _generatePlanTitle(
    PlanSpecialization spec,
    List<PlannedTrainingDay> days,
  ) {
    final weeks = (days.length / 7).ceil().clamp(1, 12);
    if (weeks > 1) {
      return 'Tréninkový plán: ${spec.displayName} ($weeks týdny)';
    }
    return 'Tréninkový plán: ${spec.displayName} (${days.length} dní)';
  }

  String _extractCoachNotes(String rawText) {
    final lower = rawText.toLowerCase();
    if (lower.contains('poznámka:') || lower.contains('trenér:')) {
      final idx = lower.indexOf('poznámka:');
      if (idx != -1) return rawText.substring(idx).trim();
      final idxT = lower.indexOf('trenér:');
      if (idxT != -1) return rawText.substring(idxT).trim();
    }
    return '';
  }
}

class _DayChunk {
  final int weekdayIndex;
  final int weekIndex;
  final String dayName;
  final DateTime? exactDate;
  final List<String> contentLines;

  _DayChunk({
    required this.weekdayIndex,
    this.weekIndex = 0,
    required this.dayName,
    this.exactDate,
    required this.contentLines,
  });
}

class _DayPrefixMatch {
  final int weekdayIndex;
  final String dayName;
  final DateTime? exactDate;
  final String remainingText;

  _DayPrefixMatch({
    required this.weekdayIndex,
    required this.dayName,
    this.exactDate,
    required this.remainingText,
  });
}
