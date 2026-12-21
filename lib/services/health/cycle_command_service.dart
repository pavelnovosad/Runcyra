import 'dart:convert';

import 'package:flutter/material.dart';

import '../../models/cycle_command_models.dart';
import '../../models/habit_models.dart';
import '../../models/wellness_snapshot.dart';
import '../habits/habit_service.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';
import '../wellness/wellness_service.dart';

class CycleCommandService {
  CycleCommandService({
    WellnessService? wellnessService,
    HabitService? habitService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _habitService = habitService ?? HabitService();

  static const String _settingsKey = 'cycle_command_settings_v1';
  static const String _logsKey = 'cycle_command_logs_v1';
  static const Duration _cacheTtl = Duration(seconds: 60);
  static CycleCommandSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static Future<CycleCommandSnapshot>? _inFlightBuild;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _inFlightBuild = null;
  }

  final WellnessService _wellnessService;
  final HabitService _habitService;

  Future<CycleCommandSnapshot> build({
    CycleCommandSettings? settingsOverride,
    bool forceRefresh = false,
  }) {
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh && _inFlightBuild != null) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild(settingsOverride: settingsOverride)
        .then((snapshot) {
          if (epoch == _cacheEpoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
          }
          return snapshot;
        })
        .whenComplete(() {
          if (epoch == _cacheEpoch) {
            _inFlightBuild = null;
          }
        });
    _inFlightBuild = future;
    return future;
  }

  Future<CycleCommandSnapshot> _computeBuild({
    CycleCommandSettings? settingsOverride,
  }) async {
    final settingsFuture = settingsOverride != null
        ? Future.value(settingsOverride)
        : loadSettings();
    final logsFuture = loadLogs();
    final wellnessFuture = _wellnessService.getSnapshot();
    final habitsFuture = _habitService.getDashboardSnapshot();
    await Future.wait([
      settingsFuture,
      logsFuture,
      wellnessFuture,
      habitsFuture,
    ]);
    final settings = await settingsFuture;
    final logs = await logsFuture;
    final wellness = await wellnessFuture;
    final habits = await habitsFuture;
    final latestCheckIn = habits.latestCheckIn;

    final now = DateTime.now();
    final cycleDay =
        now.difference(_day(settings.lastCycleStart)).inDays %
        settings.cycleLengthDays;
    final dayOfCycle = cycleDay + 1;
    final phase = _phaseForDay(
      dayOfCycle: dayOfCycle,
      cycleLengthDays: settings.cycleLengthDays,
      periodLengthDays: settings.periodLengthDays,
    );
    final nextPhaseInDays = _daysUntilNextPhase(
      phase: phase,
      dayOfCycle: dayOfCycle,
      cycleLengthDays: settings.cycleLengthDays,
      periodLengthDays: settings.periodLengthDays,
    );

    final symptomLoad = _symptomLoad(logs);
    final recoverySensitivity = _recoverySensitivity(
      phase: phase,
      checkIn: latestCheckIn,
      wellness: wellness,
    );
    final stabilityGuard = _stabilityGuard(
      phase: phase,
      symptomLoad: symptomLoad,
    );
    final planningConfidence = _planningConfidence(
      settings: settings,
      logs: logs,
      latestCheckIn: latestCheckIn,
    );

    final cycleScore =
        ((recoverySensitivity * 0.30) +
                (stabilityGuard * 0.26) +
                (planningConfidence * 0.24) +
                ((100 - symptomLoad).clamp(0, 100) * 0.20))
            .round()
            .clamp(0, 100);

    final metrics = <CycleCommandMetric>[
      CycleCommandMetric(
        label: 'Phase readiness',
        value: '$recoverySensitivity',
        unit: '/100',
        status: recoverySensitivity >= 78
            ? 'Open'
            : recoverySensitivity >= 60
            ? 'Manage'
            : 'Protect',
        summary:
            'This combines current phase pressure with subjective recovery so training choices are phase-aware instead of phase-ignorant.',
        progress: recoverySensitivity / 100,
        accent: const Color(0xFFEC4899),
      ),
      CycleCommandMetric(
        label: 'Symptom load',
        value: '$symptomLoad',
        unit: '/100',
        status: symptomLoad <= 25
            ? 'Light'
            : symptomLoad <= 50
            ? 'Moderate'
            : 'Heavy',
        summary:
            'A phase is not enough on its own. This score keeps real symptom pressure visible so the cycle layer stays individualized.',
        progress: 1 - (symptomLoad / 100),
        accent: const Color(0xFFF97316),
      ),
      CycleCommandMetric(
        label: 'Planning confidence',
        value: '$planningConfidence',
        unit: '/100',
        status: planningConfidence >= 80
            ? 'Clear'
            : planningConfidence >= 60
            ? 'Buildable'
            : 'Thin',
        summary:
            'Shows how trustworthy the current cycle map is based on logging consistency and signal quality.',
        progress: planningConfidence / 100,
        accent: const Color(0xFF38BDF8),
      ),
      CycleCommandMetric(
        label: 'Stability guard',
        value: '$stabilityGuard',
        unit: '/100',
        status: stabilityGuard >= 78
            ? 'Calm'
            : stabilityGuard >= 60
            ? 'Watch'
            : 'Fragile',
        summary:
            'Translates cycle phase into likely glucose, sleep, and mood fragility instead of treating those systems separately.',
        progress: stabilityGuard / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    final phaseCards = <CyclePhaseCard>[
      CyclePhaseCard(
        title: 'Current phase',
        primaryValue: phase.label,
        secondaryValue: 'Day $dayOfCycle • next shift in $nextPhaseInDays d',
        summary: _phaseSummary(phase),
        accent: _phaseAccent(phase),
      ),
      CyclePhaseCard(
        title: 'Training lens',
        primaryValue: _trainingLens(phase),
        secondaryValue: _trainingGuardrail(phase),
        summary:
            'This goes beyond a tracker by turning phase state into a training recommendation that can actually shape the day.',
        accent: const Color(0xFF22C55E),
      ),
      CyclePhaseCard(
        title: 'Recovery lens',
        primaryValue: _recoveryLens(phase),
        secondaryValue: 'Sleep + glucose + stress interplay',
        summary:
            'The cycle layer becomes more valuable when it explains why recovery and stability may feel different this week than last.',
        accent: const Color(0xFF14B8A6),
      ),
    ];

    final actionCards = _buildActions(
      phase: phase,
      symptomLoad: symptomLoad,
      latestCheckIn: latestCheckIn,
      wellness: wellness,
    );

    return CycleCommandSnapshot(
      cycleScore: cycleScore,
      cycleLabel: cycleScore >= 80
          ? 'Cycle System In Sync'
          : cycleScore >= 62
          ? 'Cycle System Readable'
          : 'Needs Better Signal',
      cycleSummary: _summary(
        phase: phase,
        cycleScore: cycleScore,
        symptomLoad: symptomLoad,
      ),
      currentPhase: phase,
      dayOfCycle: dayOfCycle,
      nextPhaseInDays: nextPhaseInDays,
      metrics: metrics,
      phaseCards: phaseCards,
      actionCards: actionCards,
      recentLogs: logs.take(6).toList(growable: false),
      symptomLoad: symptomLoad,
    );
  }

  Future<CycleCommandSettings> loadSettings() async {
    final raw = await SecureStorageService.instance.getStringMigrated(
      _settingsKey,
    );
    if (raw == null || raw.isEmpty) {
      return CycleCommandSettings(
        lastCycleStart: _day(DateTime.now().subtract(const Duration(days: 12))),
        cycleLengthDays: 28,
        periodLengthDays: 5,
      );
    }

    try {
      return CycleCommandSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return CycleCommandSettings(
        lastCycleStart: _day(DateTime.now().subtract(const Duration(days: 12))),
        cycleLengthDays: 28,
        periodLengthDays: 5,
      );
    }
  }

  Future<void> saveSettings(CycleCommandSettings settings) async {
    await SecureStorageService.instance.putAndPurgeLegacy(
      _settingsKey,
      jsonEncode(settings.toJson()),
    );
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<List<CycleLogEntry>> loadLogs() async {
    final raw = await SecureStorageService.instance.getStringMigrated(_logsKey);
    if (raw == null || raw.isEmpty) {
      return <CycleLogEntry>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final logs =
          decoded
              .map(
                (item) => CycleLogEntry.fromJson(item as Map<String, dynamic>),
              )
              .toList(growable: false)
            ..sort((a, b) => b.date.compareTo(a.date));
      return logs;
    } catch (_) {
      return <CycleLogEntry>[];
    }
  }

  Future<void> addLogEntry({
    required int flowLevel,
    required List<String> symptoms,
    required String note,
  }) async {
    final logs = await loadLogs();
    final now = _day(DateTime.now());
    final entry = CycleLogEntry(
      id: now.microsecondsSinceEpoch.toString(),
      date: now,
      flowLevel: flowLevel,
      symptoms: symptoms,
      note: note,
    );

    final index = logs.indexWhere((item) => _isSameDay(item.date, now));
    if (index >= 0) {
      logs[index] = entry;
    } else {
      logs.insert(0, entry);
    }

    await SecureStorageService.instance.putAndPurgeLegacy(
      _logsKey,
      jsonEncode(logs.map((item) => item.toJson()).toList(growable: false)),
    );
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  int _symptomLoad(List<CycleLogEntry> logs) {
    if (logs.isEmpty) {
      return 28;
    }
    final recent = logs.take(4).toList(growable: false);
    final symptomCount = recent.fold<int>(
      0,
      (sum, item) => sum + item.symptoms.length,
    );
    final flowLoad = recent.fold<int>(0, (sum, item) => sum + item.flowLevel);
    return ((symptomCount * 8) + (flowLoad * 5)).clamp(0, 100);
  }

  int _recoverySensitivity({
    required CyclePhase phase,
    required RecoveryCheckIn? checkIn,
    required WellnessSnapshot wellness,
  }) {
    final phaseBase = switch (phase) {
      CyclePhase.menstrual => 62,
      CyclePhase.follicular => 84,
      CyclePhase.ovulatory => 78,
      CyclePhase.luteal => 66,
    };
    final subjective = checkIn == null
        ? 70
        : ((checkIn.energy + checkIn.mood + checkIn.sleepQuality) * 7 -
                  (checkIn.stress + checkIn.soreness) * 5 +
                  40)
              .clamp(0, 100);
    return ((phaseBase * 0.56) +
            (subjective * 0.24) +
            (wellness.readinessScore * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _stabilityGuard({required CyclePhase phase, required int symptomLoad}) {
    final phaseBase = switch (phase) {
      CyclePhase.menstrual => 58,
      CyclePhase.follicular => 82,
      CyclePhase.ovulatory => 72,
      CyclePhase.luteal => 60,
    };
    return (phaseBase - (symptomLoad * 0.18)).round().clamp(0, 100);
  }

  int _planningConfidence({
    required CycleCommandSettings settings,
    required List<CycleLogEntry> logs,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    final logScore = (logs.length.clamp(0, 6) / 6 * 100).round();
    final cycleScore =
        settings.cycleLengthDays >= 24 && settings.cycleLengthDays <= 35
        ? 86
        : 68;
    final checkInScore = latestCheckIn == null ? 60 : 82;
    return ((logScore * 0.42) + (cycleScore * 0.28) + (checkInScore * 0.30))
        .round()
        .clamp(0, 100);
  }

  List<CycleActionCard> _buildActions({
    required CyclePhase phase,
    required int symptomLoad,
    required RecoveryCheckIn? latestCheckIn,
    required WellnessSnapshot wellness,
  }) {
    final cards = <CycleActionCard>[
      CycleActionCard(
        title: _trainingLens(phase),
        summary: _trainingAction(phase),
        accent: _phaseAccent(phase),
        positive:
            phase == CyclePhase.follicular || phase == CyclePhase.ovulatory,
      ),
      CycleActionCard(
        title: symptomLoad <= 35
            ? 'Symptoms look manageable'
            : 'Symptoms should override phase theory',
        summary: symptomLoad <= 35
            ? 'Your current symptom load is light enough that phase planning can stay useful.'
            : 'This is where the product gets smarter than a generic cycle app: real symptoms should beat generic phase assumptions today.',
        accent: symptomLoad <= 35
            ? const Color(0xFF22C55E)
            : const Color(0xFFEF4444),
        positive: symptomLoad <= 35,
      ),
      CycleActionCard(
        title: wellness.readinessScore >= 70
            ? 'Recovery signal is cooperating'
            : 'Recovery and phase are both asking for caution',
        summary:
            latestCheckIn != null &&
                latestCheckIn.sleepQuality <= 2 &&
                latestCheckIn.stress >= 4
            ? 'Poor sleep and higher stress on top of this phase state suggest protecting intensity and stability together.'
            : 'Cycle awareness matters most when it is fused with real recovery data, not used in isolation.',
        accent: wellness.readinessScore >= 70
            ? const Color(0xFF38BDF8)
            : const Color(0xFFA855F7),
        positive: wellness.readinessScore >= 70,
      ),
    ];

    return cards;
  }

  CyclePhase _phaseForDay({
    required int dayOfCycle,
    required int cycleLengthDays,
    required int periodLengthDays,
  }) {
    if (dayOfCycle <= periodLengthDays) {
      return CyclePhase.menstrual;
    }

    final ovulationStart = (cycleLengthDays * 0.46).round();
    final ovulationEnd = (cycleLengthDays * 0.58).round();
    if (dayOfCycle < ovulationStart) {
      return CyclePhase.follicular;
    }
    if (dayOfCycle <= ovulationEnd) {
      return CyclePhase.ovulatory;
    }
    return CyclePhase.luteal;
  }

  int _daysUntilNextPhase({
    required CyclePhase phase,
    required int dayOfCycle,
    required int cycleLengthDays,
    required int periodLengthDays,
  }) {
    final ovulationStart = (cycleLengthDays * 0.46).round();
    final ovulationEnd = (cycleLengthDays * 0.58).round();
    switch (phase) {
      case CyclePhase.menstrual:
        return (periodLengthDays - dayOfCycle + 1).clamp(1, cycleLengthDays);
      case CyclePhase.follicular:
        return (ovulationStart - dayOfCycle).clamp(1, cycleLengthDays);
      case CyclePhase.ovulatory:
        return (ovulationEnd - dayOfCycle + 1).clamp(1, cycleLengthDays);
      case CyclePhase.luteal:
        return (cycleLengthDays - dayOfCycle + 1).clamp(1, cycleLengthDays);
    }
  }

  String _phaseSummary(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual =>
        'Recovery sensitivity is often higher here, so the product emphasizes symptom truth over forcing normality.',
      CyclePhase.follicular =>
        'This is often the cleanest window to push quality and skill density if the rest of the system agrees.',
      CyclePhase.ovulatory =>
        'Performance can feel available here, but the product still guards against mistaking short-term pop for unlimited resilience.',
      CyclePhase.luteal =>
        'The useful move here is often stability: tighter sleep, smoother fueling, and cleaner stress control.',
    };
  }

  String _trainingLens(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual => 'Support and adapt',
      CyclePhase.follicular => 'Build and press',
      CyclePhase.ovulatory => 'Use the pop intelligently',
      CyclePhase.luteal => 'Stabilize and protect',
    };
  }

  String _trainingGuardrail(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual => 'Do not confuse lower pressure with failure.',
      CyclePhase.follicular => 'Best window for quality if recovery agrees.',
      CyclePhase.ovulatory => 'Good for sharp work, but watch overconfidence.',
      CyclePhase.luteal => 'Protect sleep, glucose, and emotional steadiness.',
    };
  }

  String _recoveryLens(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual => 'Restore and reduce internal friction',
      CyclePhase.follicular => 'Capitalize on steadier recovery',
      CyclePhase.ovulatory => 'Keep momentum but monitor drift',
      CyclePhase.luteal => 'Guard stability more aggressively',
    };
  }

  String _trainingAction(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual =>
        'Use movement to support circulation and confidence, but keep the session flexible and honest.',
      CyclePhase.follicular =>
        'If readiness cooperates, this is often the most efficient phase to place higher-quality training.',
      CyclePhase.ovulatory =>
        'Lean into sharpness, but do not spend tomorrow just because today feels explosive.',
      CyclePhase.luteal =>
        'Make sleep, fueling, and glucose smoothness part of the performance plan, not cleanup.',
    };
  }

  String _summary({
    required CyclePhase phase,
    required int cycleScore,
    required int symptomLoad,
  }) {
    if (cycleScore >= 80) {
      return 'The cycle layer is doing what it should: giving context to recovery and performance without taking over the whole story.';
    }
    if (symptomLoad > 45) {
      return 'The current phase matters, but symptoms matter more. The product is correctly shifting from prediction to protection.';
    }
    return 'Your cycle layer is already useful, but it becomes much more powerful as phase data, symptoms, and recovery signals stay linked together.';
  }

  Color _phaseAccent(CyclePhase phase) {
    return switch (phase) {
      CyclePhase.menstrual => const Color(0xFFEC4899),
      CyclePhase.follicular => const Color(0xFF22C55E),
      CyclePhase.ovulatory => const Color(0xFF38BDF8),
      CyclePhase.luteal => const Color(0xFFA855F7),
    };
  }

  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
