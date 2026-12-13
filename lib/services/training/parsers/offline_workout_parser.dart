import 'package:athletics_app/models/training/exercise_models.dart';
import '../exercise_catalog.dart';

/// Alias for OfflineWorkoutParser as requested in spec.
typedef GymTextParser = OfflineWorkoutParser;

/// Offline parser for whiteboard notes, workout sheets, and gym logs.
/// Extracts exercise names, sets, repetitions, and weights with 0 external network requests.
class OfflineWorkoutParser {
  final ExerciseCatalog _catalog = ExerciseCatalog.instance;

  /// Parses raw OCR text or pasted workout text into a structured [ScannedGymWorkout].
  ScannedGymWorkout parse(
    String rawText, {
    String? customTitle,
    DateTime? date,
  }) {
    final exercises = <ExerciseItem>[];
    final lines = rawText.split('\n');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty || _isHeaderOrNoise(line)) continue;

      final parsed = _parseSingleLine(line);
      if (parsed != null) {
        exercises.add(parsed);
      }
    }

    final workoutTitle = customTitle ?? _generateWorkoutTitle(exercises);

    return ScannedGymWorkout(
      id: 'gym_${DateTime.now().microsecondsSinceEpoch}',
      title: workoutTitle,
      timestamp: date ?? DateTime.now(),
      exercises: exercises,
      rawOcrText: rawText,
    );
  }

  /// Filters out noisy lines like headers, dates, or motivational text.
  bool _isHeaderOrNoise(String line) {
    final lower = line.toLowerCase();
    if (lower.startsWith('trénink') ||
        lower.startsWith('workout') ||
        lower.startsWith('rozpis') ||
        lower.startsWith('posilovna') ||
        lower.startsWith('datum:') ||
        lower.startsWith('pondělí') ||
        lower.startsWith('úterý') ||
        lower.startsWith('středa')) {
      // If it doesn't contain sets or numbers, treat as noise header
      if (!RegExp(r'\d+\s*(?:x|\*|-)\s*\d+').hasMatch(lower)) {
        return true;
      }
    }
    return false;
  }

  /// Parses an individual line representing an exercise (e.g. "Bench 80kg 4x8").
  ExerciseItem? _parseSingleLine(String line) {
    // 1. Strip leading numbering or bullet points: e.g. "1.", "1)", "-", "•"
    var cleanLine = line
        .replaceAll(RegExp(r'^\s*(?:\d+[\.\)]|\-|\*|•)\s*'), '')
        .trim();

    // 2. Detect Sets and Reps patterns
    int setCount = 3;
    int repCount = 8;
    List<int>? individualReps;

    // Pattern A: "4x8", "4*8", "4 x 10", "4x8-10", "4s x 12r", "3x12op"
    final setsRepsMatch = RegExp(
      r'(\d+)\s*(?:x|\*|s|sérií|serii)\s*[xX]?\s*(\d+)(?:\s*-\s*(\d+))?(?:\s*(?:op|reps|opakování|r))?',
      caseSensitive: false,
    ).firstMatch(cleanLine);

    // Pattern B: Dash separated reps, e.g. "5-5-5-5-5" or "8-8-8"
    final dashRepsMatch = RegExp(
      r'(\d+)\s*-\s*(\d+)\s*-\s*(\d+)(?:\s*-\s*(\d+))?',
    ).firstMatch(cleanLine);

    if (setsRepsMatch != null) {
      setCount = int.tryParse(setsRepsMatch.group(1) ?? '3') ?? 3;
      final repGroup = setsRepsMatch.group(3) ?? setsRepsMatch.group(2);
      repCount = int.tryParse(repGroup ?? '8') ?? 8;
    } else if (dashRepsMatch != null) {
      final reps = <int>[];
      for (int i = 1; i <= dashRepsMatch.groupCount; i++) {
        final val = dashRepsMatch.group(i);
        if (val != null) {
          final parsed = int.tryParse(val);
          if (parsed != null) reps.add(parsed);
        }
      }
      if (reps.isNotEmpty) {
        individualReps = reps;
        setCount = reps.length;
        repCount = reps.first;
      }
    }

    // 3. Detect Weight in kg or lbs
    double weight = 0.0;
    String weightUnit = 'kg';

    // Patterns for weight:
    // e.g. "80kg", "82.5 kg", "+15kg", "100 kg", "24 kg", "150lbs"
    final weightMatch = RegExp(
      r'(?:@|\:|\+|\bv[aá]ha\b)?\s*(\d+(?:[.,]\d+)?)\s*(kg|kilo|kila|kg|lbs|liber)?',
      caseSensitive: false,
    ).allMatches(cleanLine);

    // Find the weight match that doesn't overlap with setsReps match
    for (final m in weightMatch) {
      final matchedStr = m.group(0) ?? '';
      final numStr = (m.group(1) ?? '').replaceAll(',', '.');
      final val = double.tryParse(numStr);
      if (val == null) continue;

      // Ensure it is not the set count or rep count
      final start = m.start;
      final end = m.end;
      if (setsRepsMatch != null &&
          start >= setsRepsMatch.start &&
          end <= setsRepsMatch.end) {
        continue;
      }

      // If unit is lbs
      final unitStr = (m.group(2) ?? '').toLowerCase();
      if (unitStr.contains('lb')) {
        weightUnit = 'lbs';
      }

      // If explicit kg or plausible weight (> 10kg or has decimal)
      if (unitStr.contains('kg') ||
          unitStr.contains('kilo') ||
          val >= 10 ||
          matchedStr.contains('+')) {
        weight = val;
        break;
      }
    }

    // 4. Extract exercise name by removing recognized weight and sets/reps segments
    var nameCandidate = cleanLine;
    if (setsRepsMatch != null) {
      nameCandidate = nameCandidate.replaceFirst(setsRepsMatch.group(0)!, ' ');
    } else if (dashRepsMatch != null) {
      nameCandidate = nameCandidate.replaceFirst(dashRepsMatch.group(0)!, ' ');
    }

    // Remove weight string
    nameCandidate = nameCandidate.replaceAll(
      RegExp(
        r'(?:@|\:|\+)?\s*\d+(?:[.,]\d+)?\s*(?:kg|kilo|kila|lbs|liber)\b',
        caseSensitive: false,
      ),
      ' ',
    );
    // Remove isolated weight numbers (like "Dřep: 100")
    if (weight > 0) {
      final weightInt = weight.round();
      nameCandidate = nameCandidate.replaceAll(RegExp('\\b$weightInt\\b'), ' ');
    }

    // Clean remaining punctuation and whitespace
    nameCandidate = nameCandidate
        .replaceAll(RegExp(r'[:;\-_()\[\]]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (nameCandidate.isEmpty) {
      nameCandidate = 'Cvik';
    }

    // 5. Match against catalog
    final catalogMatch = _catalog.findExercise(nameCandidate);

    final exerciseId =
        catalogMatch?.id ??
        'custom_${nameCandidate.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';
    final exerciseName = catalogMatch?.englishName ?? nameCandidate;
    final czechName = catalogMatch?.czechName ?? nameCandidate;
    final primaryMuscle = catalogMatch?.primaryMuscle ?? MuscleGroup.chest;
    final secondaryMuscles =
        catalogMatch?.secondaryMuscles ?? const [MuscleGroup.absCore];
    final isBodyweight = catalogMatch?.isBodyweight ?? (weight == 0.0);

    // 6. Generate WorkoutSets
    final sets = <WorkoutSet>[];
    for (int i = 1; i <= setCount; i++) {
      final reps = individualReps != null && individualReps.length >= i
          ? individualReps[i - 1]
          : repCount;

      sets.add(
        WorkoutSet(
          setNumber: i,
          reps: reps,
          weight: weight,
          weightUnit: weightUnit,
          isCompleted: true,
        ),
      );
    }

    return ExerciseItem(
      id: exerciseId,
      name: exerciseName,
      czechName: czechName,
      originalParsedName: line,
      primaryMuscle: primaryMuscle,
      secondaryMuscles: secondaryMuscles,
      sets: sets,
      isBodyweight: isBodyweight,
    );
  }

  /// Suggests a descriptive workout title based on the primary muscle groups worked.
  String _generateWorkoutTitle(List<ExerciseItem> exercises) {
    if (exercises.isEmpty) return 'Silový trénink';

    final muscleCounts = <MuscleGroup, int>{};
    for (final ex in exercises) {
      muscleCounts[ex.primaryMuscle] =
          (muscleCounts[ex.primaryMuscle] ?? 0) + 1;
    }

    final hasChest = (muscleCounts[MuscleGroup.chest] ?? 0) > 0;
    final hasBack =
        (muscleCounts[MuscleGroup.back] ?? 0) > 0 ||
        (muscleCounts[MuscleGroup.lats] ?? 0) > 0;
    final hasLegs =
        (muscleCounts[MuscleGroup.quadriceps] ?? 0) > 0 ||
        (muscleCounts[MuscleGroup.hamstrings] ?? 0) > 0;
    final hasShoulders = (muscleCounts[MuscleGroup.shoulders] ?? 0) > 0;

    if (hasLegs && !hasChest && !hasBack) {
      return 'Trénink nohou & Hýždí';
    } else if (hasChest && hasBack) {
      return 'Vršek těla (Hrudník & Záda)';
    } else if (hasChest && hasShoulders) {
      return 'Tlakový trénink (Push)';
    } else if (hasBack) {
      return 'Tahový trénink (Pull)';
    } else if (hasLegs && (hasChest || hasBack)) {
      return 'Full Body silový trénink';
    }

    return 'Silový trénink v posilovně';
  }
}
