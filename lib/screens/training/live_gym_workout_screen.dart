import 'dart:async';
import '../../widgets/cyra/accessible_draggable_sheet.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_responsive_action_row.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/training/exercise_models.dart';
import '../../services/audio/ai_pace_audio_coach_service.dart';
import '../../services/haptic_service.dart';
import '../../services/native/watch_connectivity_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/exercise_catalog.dart';
import '../../services/training/gym_workout_service.dart';
import '../../widgets/common/accessible_chart_scope.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';

/// Hevy-grade live strength workout logger integrated with RunCyra's
/// ExerciseCatalog, Rest Timer, Previous Ghost performance, Barbell Plate
/// Calculator, e1RM PR detection, and Cross-Modal Fatigue Engine.
class LiveGymWorkoutScreen extends StatefulWidget {
  final GymRoutineTemplate? routine;
  final ScannedGymWorkout? initialWorkout;
  final String? currentUserId;
  final String? currentUserName;

  const LiveGymWorkoutScreen({
    super.key,
    this.routine,
    this.initialWorkout,
    this.currentUserId,
    this.currentUserName,
  });

  @override
  State<LiveGymWorkoutScreen> createState() => _LiveGymWorkoutScreenState();
}

class _LiveGymWorkoutScreenState extends State<LiveGymWorkoutScreen> {
  final GymWorkoutService _gymService = GymWorkoutService.instance;
  final TextEditingController _titleController = TextEditingController();

  late List<ExerciseItem> _exercises;
  final Map<String, List<WorkoutSet>> _previousByExercise = {};
  final Map<String, double> _priorBest1RMByExercise = {};
  GymExerciseHistoryIndex? _historyIndex;

  Timer? _elapsedTimer;
  final ValueNotifier<Duration> _elapsedNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );

  Timer? _restTimer;
  final ValueNotifier<int> _restSecondsNotifier = ValueNotifier<int>(0);
  int _defaultRestSeconds = 90;
  bool _isSaving = false;
  double _cachedCompletedVolumeKg = 0.0;
  int _cachedCompletedSetsCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialWorkout != null) {
      _titleController.text = widget.initialWorkout!.title;
      _exercises = widget.initialWorkout!.exercises
          .map((e) => e.copyWith(sets: List<WorkoutSet>.from(e.sets)))
          .toList();
    } else if (widget.routine != null) {
      _titleController.text = widget.routine!.name;
      _exercises = widget.routine!.exercises
          .map(
            (e) => e.copyWith(
              sets: e.sets.map((s) => s.copyWith(isCompleted: false)).toList(),
            ),
          )
          .toList();
    } else {
      _titleController.text = 'Strength workout'.tr();
      _exercises = [];
    }

    _recomputeTotals();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || AppMotion.pauseLiveUpdates.value) return;
      _elapsedNotifier.value += const Duration(seconds: 1);
    });

    _loadHistoryContext();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
    _elapsedNotifier.dispose();
    _restSecondsNotifier.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadHistoryContext() async {
    final history = await _gymService.getWorkoutHistory();
    if (!mounted) return;
    _historyIndex = _gymService.buildExerciseHistoryIndex(history);
    for (final ex in _exercises) {
      await _hydratePreviousForExercise(ex);
    }
    if (mounted) setState(() {});
  }

  Future<void> _hydratePreviousForExercise(ExerciseItem ex) async {
    final key = ex.name.trim().toLowerCase();
    if (_previousByExercise.containsKey(key)) return;
    final index = _historyIndex;
    if (index != null) {
      final czechKey = (ex.czechName ?? '').trim().toLowerCase();
      _previousByExercise[key] =
          index.previousSetsByKey[key] ??
          (czechKey.isNotEmpty ? index.previousSetsByKey[czechKey] : null) ??
          const [];
      final nameBest = index.best1RMByKey[key] ?? 0.0;
      final czechBest = czechKey.isNotEmpty
          ? (index.best1RMByKey[czechKey] ?? 0.0)
          : 0.0;
      _priorBest1RMByExercise[key] = nameBest >= czechBest
          ? nameBest
          : czechBest;
      return;
    }
    _previousByExercise[key] = await _gymService.getPreviousSetsForExercise(
      ex.name,
    );
    final pr = await _gymService.getPersonalRecord(ex.name);
    _priorBest1RMByExercise[key] = pr?.bestEstimated1RM ?? 0.0;
  }

  void _startRestTimer([int? seconds, String? exerciseName]) {
    _restTimer?.cancel();
    final durationSec = seconds ?? _defaultRestSeconds;
    final resolvedExerciseName = exerciseName ?? 'Gym'.tr(context);
    _restSecondsNotifier.value = durationSec;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Rest {s}s'.trWith({'s': durationSec}, context),
      ),
    );
    unawaited(
      WatchConnectivityService.instance.syncGymRestTimer(
        exerciseName: resolvedExerciseName,
        secondsRemaining: durationSec,
        isActive: true,
      ),
    );
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = _restSecondsNotifier.value;
      if (current <= 1) {
        timer.cancel();
        _restSecondsNotifier.value = 0;
        HapticService.heavy();
        unawaited(
          AccessibilityAnnouncer.announce(context, 'Rest complete'.tr(context)),
        );
        unawaited(
          WatchConnectivityService.instance.syncGymRestTimer(
            exerciseName: resolvedExerciseName,
            secondsRemaining: 0,
            isActive: false,
          ),
        );
        unawaited(
          AiPaceAudioCoachService.instance.speakWithDucking(
            AiPaceAudioCoachService.instance.formatGymRestCompleteCue(),
            eventType: AudioCoachEventType.customCue,
          ),
        );
      } else {
        _restSecondsNotifier.value = current - 1;
      }
    });
  }

  void _adjustRestTimer(int deltaSeconds) {
    HapticService.selection();
    final next = (_restSecondsNotifier.value + deltaSeconds).clamp(0, 600);
    _restSecondsNotifier.value = next;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        next == 0
            ? 'Rest skipped'.tr(context)
            : 'Rest {seconds} s'.trWith({'seconds': '$next'}),
      ),
    );
    if (next == 0) {
      _restTimer?.cancel();
      unawaited(
        WatchConnectivityService.instance.syncGymRestTimer(
          exerciseName: 'Gym'.tr(context),
          secondsRemaining: 0,
          isActive: false,
        ),
      );
    }
  }

  void _recomputeTotals() {
    double volume = 0.0;
    int setsCount = 0;
    for (final ex in _exercises) {
      for (final s in ex.sets) {
        if (s.isCompleted) {
          setsCount++;
          if (!s.isWarmup) {
            volume += s.volumeKg;
          }
        }
      }
    }
    _cachedCompletedVolumeKg = volume;
    _cachedCompletedSetsCount = setsCount;
  }

  double get _completedVolumeKg => _cachedCompletedVolumeKg;

  int get _completedSetsCount => _cachedCompletedSetsCount;

  String _formatDuration(Duration d) => RunCyraFormatters.formatDuration(d);

  void _toggleSetCompletion(int exIdx, int setIdx) {
    final ex = _exercises[exIdx];
    final set = ex.sets[setIdx];
    final nextCompleted = !set.isCompleted;
    HapticService.medium();

    final updatedSets = List<WorkoutSet>.from(ex.sets);
    updatedSets[setIdx] = set.copyWith(isCompleted: nextCompleted);

    setState(() {
      _exercises[exIdx] = ex.copyWith(sets: updatedSets);
      _recomputeTotals();
    });

    if (nextCompleted) {
      _startRestTimer(set.restSeconds ?? _defaultRestSeconds, ex.displayName);
      final prior1RM = _priorBest1RMByExercise[ex.name.toLowerCase()] ?? 0.0;
      if (!set.isWarmup && prior1RM > 0 && set.estimated1RM > prior1RM + 0.5) {
        _priorBest1RMByExercise[ex.name.toLowerCase()] = set.estimated1RM;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E293B),
            content: Text(
              '🏆 New e1RM PR: {exercise} — {weight}!'.trWith({
                'exercise': ex.displayName,
                'weight': UnitPreferencesService.instance.formatWeight(
                  set.estimated1RM,
                ),
              }),
              style: const TextStyle(
                color: Color(0xFFFBBF24),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      }
    }
  }

  void _cycleSetType(int exIdx, int setIdx) {
    HapticService.selection();
    final ex = _exercises[exIdx];
    final s = ex.sets[setIdx];
    WorkoutSet next;
    if (!s.isWarmup && !s.isDropset && !s.isFailure) {
      next = s.copyWith(isWarmup: true, isDropset: false, isFailure: false);
    } else if (s.isWarmup) {
      next = s.copyWith(isWarmup: false, isDropset: true, isFailure: false);
    } else if (s.isDropset) {
      next = s.copyWith(isWarmup: false, isDropset: false, isFailure: true);
    } else {
      next = s.copyWith(isWarmup: false, isDropset: false, isFailure: false);
    }
    final updated = List<WorkoutSet>.from(ex.sets);
    updated[setIdx] = next;
    setState(() {
      _exercises[exIdx] = ex.copyWith(sets: updated);
      _recomputeTotals();
    });
  }

  void _addSet(int exIdx) {
    HapticService.selection();
    final ex = _exercises[exIdx];
    final prevSets = _previousByExercise[ex.name.toLowerCase()] ?? const [];
    final last = ex.sets.isNotEmpty
        ? ex.sets.last
        : (prevSets.isNotEmpty ? prevSets.first : null);
    final newSet = WorkoutSet(
      setNumber: ex.sets.length + 1,
      reps: last?.reps ?? 8,
      weight: last?.weight ?? (ex.isBodyweight ? 0.0 : 20.0),
      rpe: last?.rpe,
      isCompleted: false,
    );
    setState(() {
      _exercises[exIdx] = ex.copyWith(sets: [...ex.sets, newSet]);
      _recomputeTotals();
    });
  }

  void _updateSetField(
    int exIdx,
    int setIdx, {
    double? weight,
    int? reps,
    double? rpe,
  }) {
    final ex = _exercises[exIdx];
    final s = ex.sets[setIdx];
    final updated = List<WorkoutSet>.from(ex.sets);
    updated[setIdx] = s.copyWith(
      weight: weight?.clamp(0.0, 500.0),
      reps: reps?.clamp(0, 200),
      rpe: rpe,
    );
    setState(() {
      _exercises[exIdx] = ex.copyWith(sets: updated);
      _recomputeTotals();
    });
  }

  void _toggleSuperset(int exIdx) {
    HapticService.selection();
    final ex = _exercises[exIdx];
    setState(() {
      if (ex.supersetGroupId != null) {
        _exercises[exIdx] = ex.copyWith(clearSupersetGroupId: true);
      } else {
        _exercises[exIdx] = ex.copyWith(supersetGroupId: 'SS-A');
      }
    });
  }

  void _openPlateCalculator(double initialWeight) {
    double target = initialWeight > 20 ? initialWeight : 60.0;
    double bar = 20.0;
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Plate calculator'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.primaryLightGray,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final breakdown = _gymService.calculateBarbellPlates(
              target,
              barWeightKg: bar,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Plate calculator'.tr(context),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SegmentedButton<double>(
                        segments: [
                          ButtonSegment(
                            value: 20.0,
                            label: Text(
                              UnitPreferencesService.instance.isImperial
                                  ? '45 lb'
                                  : '20 kg',
                            ),
                          ),
                          ButtonSegment(
                            value: 15.0,
                            label: Text(
                              UnitPreferencesService.instance.isImperial
                                  ? '35 lb'
                                  : '15 kg',
                            ),
                          ),
                        ],
                        selected: {bar},
                        onSelectionChanged: (val) {
                          setSheetState(() => bar = val.first);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Target: {target} (actual {actual})'.trWith({
                      'target': UnitPreferencesService.instance.formatWeight(
                        target,
                      ),
                      'actual': UnitPreferencesService.instance.formatWeight(
                        breakdown.achievedWeightKg,
                      ),
                    }),
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Semantics(
                    label: 'Target gym weight',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          v.toStringAsFixed(1),
                      value: target.clamp(20.0, 260.0),
                      min: 20.0,
                      max: 260.0,
                      divisions: 96,
                      activeColor: const Color(0xFF38BDF8),
                      onChanged: (v) {
                        setSheetState(() {
                          target = (v * 2).round() / 2.0;
                        });
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1C1E),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Load on EACH side of the bar:'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          breakdown.formattedSummary,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openAddExerciseSheet() {
    String query = '';
    Timer? searchDebounce;
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Add exercise'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.primaryLightGray,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = ExerciseCatalog.allExercises.where((def) {
              if (query.trim().isEmpty) return true;
              final q = query.toLowerCase();
              return def.czechName.toLowerCase().contains(q) ||
                  def.englishName.toLowerCase().contains(q) ||
                  def.aliases.any((a) => a.toLowerCase().contains(q));
            }).toList();

            return AccessibleDraggableSheet(
              expand: false,
              initialChildSize: 0.78,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'Add exercise'.tr(context),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: TextField(
                        autofocus: true,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Search exercise'.tr(context),
                          hintText:
                              'Search exercise (squat, bench, pull, calves...)'
                                  .tr(context),
                          hintStyle: const TextStyle(color: Color(0xFF8E8E93)),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: Color(0xFF38BDF8),
                          ),
                          filled: true,
                          fillColor: const Color(0xFF1C1C1E),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (v) {
                          searchDebounce?.cancel();
                          if (v.trim().isEmpty) {
                            if (ctx.mounted && query.isNotEmpty) {
                              setSheetState(() => query = '');
                            }
                            return;
                          }
                          searchDebounce = Timer(
                            const Duration(milliseconds: 180),
                            () {
                              if (ctx.mounted) {
                                setSheetState(() => query = v);
                              }
                            },
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          liveRegion: true,
                          container: true,
                          child: Text(
                            'Exercises found: {count}'.trWith({
                              'count': '${filtered.length}',
                            }),
                            style: const TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Semantics(
                                liveRegion: true,
                                container: true,
                                child: Text(
                                  'No matching exercises'.tr(context),
                                  style: const TextStyle(
                                    color: Color(0xFF8E8E93),
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              itemCount: filtered.length,
                              itemBuilder: (_, idx) {
                                final def = filtered[idx];
                                return ListTile(
                                  title: Text(
                                    def.czechName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${def.primaryMuscle.shortLabel} • ${def.category}',
                                    style: TextStyle(
                                      color: def.primaryMuscle.accentColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.add_circle_outline_rounded,
                                    color: Color(0xFF38BDF8),
                                  ),
                                  onTap: () async {
                                    final prev = await _gymService
                                        .getPreviousSetsForExercise(
                                          def.englishName,
                                        );
                                    final defaultSets = prev.isNotEmpty
                                        ? prev
                                              .map(
                                                (s) => s.copyWith(
                                                  isCompleted: false,
                                                ),
                                              )
                                              .toList()
                                        : [
                                            WorkoutSet(
                                              setNumber: 1,
                                              reps: 8,
                                              weight: def.isBodyweight
                                                  ? 0.0
                                                  : 40.0,
                                              isCompleted: false,
                                            ),
                                          ];
                                    final item = ExerciseItem(
                                      id: '${def.id}_${DateTime.now().microsecondsSinceEpoch}',
                                      name: def.englishName,
                                      czechName: def.czechName,
                                      primaryMuscle: def.primaryMuscle,
                                      secondaryMuscles: def.secondaryMuscles,
                                      isBodyweight: def.isBodyweight,
                                      sets: defaultSets,
                                    );
                                    await _hydratePreviousForExercise(item);
                                    if (!mounted) return;
                                    setState(() {
                                      _exercises.add(item);
                                      _recomputeTotals();
                                    });
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    ).whenComplete(() => searchDebounce?.cancel());
  }

  Future<void> _finishWorkout() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    _restTimer?.cancel();
    _elapsedTimer?.cancel();

    final completedExercises = _exercises
        .map(
          (ex) =>
              ex.copyWith(sets: ex.sets.where((s) => s.isCompleted).toList()),
        )
        .where((ex) => ex.sets.isNotEmpty)
        .toList();

    final workout = ScannedGymWorkout(
      id: 'live_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim().isEmpty
          ? 'Strength workout'.tr(context)
          : _titleController.text.trim(),
      timestamp: DateTime.now(),
      exercises: completedExercises.isNotEmpty
          ? completedExercises
          : _exercises,
    );

    final result = await _gymService.finishAndSaveWorkout(
      workout,
      duration: _elapsedNotifier.value,
      routineId: widget.routine?.id,
      currentUserId: widget.currentUserId,
      currentUserName: widget.currentUserName,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: AppTheme.primaryLightGray,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Workout saved 💪'.tr(context),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Volume: {volume} • {sets} sets • {duration}'.trWith({
                'volume': UnitPreferencesService.instance.formatWeight(
                  result.workout.totalVolumeKg,
                  decimals: 0,
                ),
                'sets': '${result.workout.totalSetsCount}',
                'duration': _formatDuration(_elapsedNotifier.value),
              }),
              style: const TextStyle(
                color: Color(0xFF38BDF8),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (result.newPersonalRecords.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'New records:'.tr(context),
                style: const TextStyle(
                  color: Color(0xFFFBBF24),
                  fontWeight: FontWeight.w700,
                ),
              ),
              ...result.newPersonalRecords.map(
                (pr) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '🏆 $pr',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: result.fatigueSnapshot.isLowerBodyHeavyFatigue
                    ? const Color(0xFFFF453A).withValues(alpha: 0.14)
                    : const Color(0xFF30D158).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                result.fatigueSnapshot.advisoryCzech,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(ctx);
              await _gymService.saveWorkoutAsRoutine(result.workout);
              if (ctx.mounted) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Saved to routines: {title}'.trWith({
                        'title': result.workout.title,
                      }),
                    ),
                  ),
                );
              }
            },
            child: Text('Save as routine'.tr(context)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Done'.tr(context)),
          ),
        ],
      ),
    );

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Close'.tr(context),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Row(
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              label: _titleController.text.trim().isEmpty
                  ? 'Live Workout'.tr(context)
                  : _titleController.text.trim(),
              child: const SizedBox(width: 1, height: 1),
            ),
            Expanded(
              child: TextField(
                controller: _titleController,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  labelText: 'Workout title'.tr(context),
                  hintText: 'Workout title'.tr(context),
                  hintStyle: const TextStyle(color: Colors.white54),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _isSaving ? null : _finishWorkout,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF30D158),
                foregroundColor: Colors.black,
              ),
              child: Text(
                _isSaving ? 'Saving...'.tr(context) : 'Finish'.tr(context),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: CyraFocusVisibilityScope(
        bottomObscuredHeight: 88,
        child: Column(
          children: [
            // Live KPI strip
            Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.primaryLightGray,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  ValueListenableBuilder<Duration>(
                    valueListenable: _elapsedNotifier,
                    builder: (_, elapsed, _) => _KpiTile(
                      label: 'TIME'.tr(context),
                      value: _formatDuration(elapsed),
                    ),
                  ),
                  _KpiTile(
                    label: 'VOLUME'.tr(context),
                    value: UnitPreferencesService.instance.formatWeight(
                      _completedVolumeKg,
                      decimals: 0,
                    ),
                    accent: const Color(0xFF38BDF8),
                  ),
                  _KpiTile(
                    label: 'SETS'.tr(context),
                    value: '$_completedSetsCount',
                    accent: const Color(0xFF30D158),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'Default rest duration'.tr(context),
                    initialValue: _defaultRestSeconds,
                    onSelected: (v) => setState(() => _defaultRestSeconds = v),
                    color: const Color(0xFF1C1C1E),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 60,
                        child: Text(
                          'Rest {seconds}s'.trWith({'seconds': '60'}),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      PopupMenuItem(
                        value: 90,
                        child: Text(
                          'Rest {seconds}s'.trWith({'seconds': '90'}),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      PopupMenuItem(
                        value: 120,
                        child: Text(
                          'Rest {seconds}s'.trWith({'seconds': '120'}),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      PopupMenuItem(
                        value: 180,
                        child: Text(
                          'Rest {seconds}s'.trWith({'seconds': '180'}),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                    child: _KpiTile(
                      label: 'REST'.tr(context),
                      value: '${_defaultRestSeconds}s',
                      accent: const Color(0xFFFF9F0A),
                    ),
                  ),
                ],
              ),
            ),

            // Sticky Active Rest Timer
            ValueListenableBuilder<int>(
              valueListenable: _restSecondsNotifier,
              builder: (_, restSeconds, _) {
                if (restSeconds <= 0) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A84FF).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF0A84FF).withValues(alpha: 0.45),
                    ),
                  ),
                  child: CyraResponsiveActionRow(
                    spaceBetween: true,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.timer_rounded,
                            color: Color(0xFF38BDF8),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Rest: {duration}'.trWith({
                                'duration': _formatDuration(
                                  Duration(seconds: restSeconds),
                                ),
                              }),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Theme(
                        data: AppTheme.darkCommandTheme(context),
                        child: Wrap(
                          spacing: 4,
                          children: [
                            TextButton(
                              onPressed: () => _adjustRestTimer(-15),
                              child: const Text('-15s'),
                            ),
                            TextButton(
                              onPressed: () => _adjustRestTimer(15),
                              child: const Text('+15s'),
                            ),
                            TextButton(
                              onPressed: () => _adjustRestTimer(-restSeconds),
                              child: Text('Skip'.tr(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Exercise list
            Expanded(
              child: _exercises.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fitness_center_rounded,
                            size: 56,
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Add your first exercise and start a set'.tr(
                              context,
                            ),
                            style: const TextStyle(color: Color(0xFF8E8E93)),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: _exercises.length,
                      itemBuilder: (_, exIdx) => _buildExerciseCard(exIdx),
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddExerciseSheet,
        backgroundColor: const Color(0xFF38BDF8),
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add exercise'.tr(context),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Future<void> _openExerciseProgressSheet(ExerciseItem ex) async {
    final points = await _gymService.getExerciseProgressHistory(ex.name);
    final pr = await _gymService.getPersonalRecord(ex.name);
    if (!mounted) return;

    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: ex.displayName.trim().isNotEmpty
          ? ex.displayName.trim()
          : 'Exercise progress'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.primaryLightGray,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'Progress: {exercise}'.trWith({'exercise': ex.displayName}),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (pr != null)
                Row(
                  children: [
                    _KpiTile(
                      label: 'MAX WEIGHT'.tr(context),
                      value: UnitPreferencesService.instance.formatWeight(
                        pr.maxWeightKg,
                      ),
                      accent: const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 20),
                    _KpiTile(
                      label: 'BEST e1RM'.tr(context),
                      value: UnitPreferencesService.instance.formatWeight(
                        pr.bestEstimated1RM,
                      ),
                      accent: const Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 20),
                    _KpiTile(
                      label: 'MAX VOLUME'.tr(context),
                      value: UnitPreferencesService.instance.formatWeight(
                        pr.maxSessionVolumeKg,
                        decimals: 0,
                      ),
                      accent: const Color(0xFF34D399),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (points.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Not enough entries for a trend chart yet — e1RM progress appears after 2+ workouts.'
                        .tr(context),
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 13,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 170,
                  child: AccessibleChartScope(
                    label:
                        'Estimated 1RM trend chart, ${points.length} workouts, latest ${UnitPreferencesService.instance.formatWeight(points.last.bestEstimated1RM)}',
                    itemCount: points.length,
                    showActiveReadout: true,
                    valueBuilder: (index) {
                      final pt = points[index];
                      return '#${index + 1}: ${UnitPreferencesService.instance.formatWeight(pt.bestEstimated1RM)}';
                    },
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => FlLine(
                            color: Colors.white.withValues(alpha: 0.08),
                            strokeWidth: 0.8,
                          ),
                        ),
                        titlesData: const FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 38,
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: List.generate(
                              points.length,
                              (i) => FlSpot(
                                i.toDouble(),
                                points[i].bestEstimated1RM,
                              ),
                            ),
                            isCurved: true,
                            color: const Color(0xFF34D399),
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(
                              show: true,
                              color: const Color(
                                0xFF34D399,
                              ).withValues(alpha: 0.16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExerciseCard(int exIdx) {
    final ex = _exercises[exIdx];
    final prevSets = _previousByExercise[ex.name.toLowerCase()] ?? const [];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ex.supersetGroupId != null
              ? const Color(0xFFBF5AF2).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ex.displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (ex.supersetGroupId != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFBF5AF2,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              ex.supersetGroupId!,
                              style: const TextStyle(
                                color: Color(0xFFBF5AF2),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ex.primaryMuscle.shortLabel} • e1RM ${UnitPreferencesService.instance.formatWeight(ex.bestEstimated1RM)}',
                      style: TextStyle(
                        color: ex.primaryMuscle.accentColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Progres e1RM',
                icon: const Icon(
                  Icons.show_chart_rounded,
                  color: Color(0xFF34D399),
                  size: 20,
                ),
                onPressed: () => _openExerciseProgressSheet(ex),
              ),
              IconButton(
                tooltip: 'Plate calculator'.tr(context),
                icon: const Icon(
                  Icons.calculate_outlined,
                  color: Color(0xFF38BDF8),
                  size: 20,
                ),
                onPressed: () =>
                    _openPlateCalculator(ex.topSet?.weight ?? 60.0),
              ),
              Semantics(
                toggled: ex.supersetGroupId != null,
                child: IconButton(
                  tooltip: 'Superset',
                  icon: Icon(
                    Icons.link_rounded,
                    color: ex.supersetGroupId != null
                        ? const Color(0xFFBF5AF2)
                        : const Color(0xFF8E8E93),
                    size: 20,
                  ),
                  onPressed: () => _toggleSuperset(exIdx),
                ),
              ),
              IconButton(
                tooltip: 'Remove exercise'.tr(context),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFFF453A),
                  size: 20,
                ),
                onPressed: () {
                  final removed = _exercises[exIdx];
                  setState(() {
                    _exercises.removeAt(exIdx);
                    _recomputeTotals();
                  });
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.clearSnackBars();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Exercise removed'.tr(context)),
                      duration: const Duration(days: 1),
                      showCloseIcon: true,
                      action: SnackBarAction(
                        label: 'Undo'.tr(context),
                        onPressed: () {
                          if (!mounted) return;
                          final insertAt = exIdx.clamp(0, _exercises.length);
                          setState(() {
                            _exercises.insert(insertAt, removed);
                            _recomputeTotals();
                          });
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  'SET'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'PREV'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  UnitPreferencesService.instance.weightUnit.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'OPAK',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  'RPE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 36),
            ],
          ),
          const SizedBox(height: 4),
          ...List.generate(ex.sets.length, (setIdx) {
            final s = ex.sets[setIdx];
            final prev = setIdx < prevSets.length ? prevSets[setIdx] : null;
            final badgeLabel = s.isWarmup
                ? 'W'
                : (s.isDropset ? 'D' : (s.isFailure ? 'F' : '${s.setNumber}'));
            final badgeColor = s.isWarmup
                ? const Color(0xFFFF9F0A)
                : (s.isDropset
                      ? const Color(0xFFBF5AF2)
                      : (s.isFailure ? const Color(0xFFFF453A) : Colors.white));

            return Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              decoration: BoxDecoration(
                color: s.isCompleted
                    ? const Color(0xFF30D158).withValues(alpha: 0.10)
                    : const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  CyraFocusableTap(
                    onTap: () => _cycleSetType(exIdx, setIdx),
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          color: badgeColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: Text(
                      prev != null
                          ? '${prev.weight.toStringAsFixed(prev.weight % 1 == 0 ? 0 : 1)}×${prev.reps}'
                          : '—',
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Builder(
                      builder: (context) {
                        final canDecWeight = s.weight > 0.0;
                        final canIncWeight = s.weight < 500.0;
                        final weightLabel = s.weight % 1 == 0
                            ? s.weight.toStringAsFixed(0)
                            : s.weight.toStringAsFixed(1);
                        return AccessibleStepperScope(
                          label: 'Weight'.tr(),
                          valueText: weightLabel,
                          decreasedValueText: canDecWeight
                              ? (s.weight - 2.5)
                                    .clamp(0.0, 500.0)
                                    .toStringAsFixed(
                                      (s.weight - 2.5) % 1 == 0 ? 0 : 1,
                                    )
                              : null,
                          increasedValueText: canIncWeight
                              ? (s.weight + 2.5)
                                    .clamp(0.0, 500.0)
                                    .toStringAsFixed(
                                      (s.weight + 2.5) % 1 == 0 ? 0 : 1,
                                    )
                              : null,
                          onDecrease: canDecWeight
                              ? () => _updateSetField(
                                  exIdx,
                                  setIdx,
                                  weight: s.weight - 2.5,
                                )
                              : null,
                          onIncrease: canIncWeight
                              ? () => _updateSetField(
                                  exIdx,
                                  setIdx,
                                  weight: s.weight + 2.5,
                                )
                              : null,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _MiniStepButton(
                                icon: Icons.remove,
                                semanticLabel: 'Decrease {label}'.trWith({
                                  'label': 'Weight'.tr(),
                                }),
                                onTap: canDecWeight
                                    ? () => _updateSetField(
                                        exIdx,
                                        setIdx,
                                        weight: s.weight - 2.5,
                                      )
                                    : null,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Text(
                                  weightLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              _MiniStepButton(
                                icon: Icons.add,
                                semanticLabel: 'Increase {label}'.trWith({
                                  'label': 'Weight'.tr(),
                                }),
                                onTap: canIncWeight
                                    ? () => _updateSetField(
                                        exIdx,
                                        setIdx,
                                        weight: s.weight + 2.5,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Builder(
                      builder: (context) {
                        final canDecReps = s.reps > 0;
                        final canIncReps = s.reps < 200;
                        return AccessibleStepperScope(
                          label: 'Reps'.tr(),
                          valueText: '${s.reps}',
                          decreasedValueText: canDecReps
                              ? '${s.reps - 1}'
                              : null,
                          increasedValueText: canIncReps
                              ? '${s.reps + 1}'
                              : null,
                          onDecrease: canDecReps
                              ? () => _updateSetField(
                                  exIdx,
                                  setIdx,
                                  reps: s.reps - 1,
                                )
                              : null,
                          onIncrease: canIncReps
                              ? () => _updateSetField(
                                  exIdx,
                                  setIdx,
                                  reps: s.reps + 1,
                                )
                              : null,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _MiniStepButton(
                                icon: Icons.remove,
                                semanticLabel: 'Decrease {label}'.trWith({
                                  'label': 'Reps'.tr(),
                                }),
                                onTap: canDecReps
                                    ? () => _updateSetField(
                                        exIdx,
                                        setIdx,
                                        reps: s.reps - 1,
                                      )
                                    : null,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Text(
                                  '${s.reps}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              _MiniStepButton(
                                icon: Icons.add,
                                semanticLabel: 'Increase {label}'.trWith({
                                  'label': 'Reps'.tr(),
                                }),
                                onTap: canIncReps
                                    ? () => _updateSetField(
                                        exIdx,
                                        setIdx,
                                        reps: s.reps + 1,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: PopupMenuButton<double>(
                      tooltip: 'Select set RPE'.tr(context),
                      color: const Color(0xFF1C1C1E),
                      onSelected: (v) => _updateSetField(exIdx, setIdx, rpe: v),
                      itemBuilder: (_) =>
                          [6.0, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0]
                              .map(
                                (r) => PopupMenuItem(
                                  value: r,
                                  child: Text(
                                    'RPE $r',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              )
                              .toList(),
                      child: Center(
                        child: Text(
                          s.rpe != null ? s.rpe!.toStringAsFixed(1) : '—',
                          style: const TextStyle(
                            color: Color(0xFFFF9F0A),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Semantics(
                      toggled: s.isCompleted,
                      child: IconButton(
                        tooltip: s.isCompleted
                            ? 'Mark set incomplete'
                            : 'Mark set complete',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: Icon(
                          s.isCompleted
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: s.isCompleted
                              ? const Color(0xFF30D158)
                              : const Color(0xFF8E8E93),
                          size: 24,
                        ),
                        onPressed: () => _toggleSetCompletion(exIdx, setIdx),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => _addSet(exIdx),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text('Add set'.tr(context)),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF38BDF8),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _KpiTile({
    required this.label,
    required this.value,
    this.accent = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: accent,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  const _MiniStepButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: enabled ? 0.06 : 0.03),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 13,
            color: Colors.white70.withValues(alpha: enabled ? 0.7 : 0.3),
          ),
        ),
      ),
    );
  }
}
