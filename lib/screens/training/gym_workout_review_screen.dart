import 'dart:async';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/training/exercise_models.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/exercise_catalog.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Interactive review and edit screen for scanned gym workouts.
/// Allows full modification of exercises, weights, sets, reps, and displays muscle load distribution.
class GymWorkoutReviewScreen extends StatefulWidget {
  final ScannedGymWorkout initialWorkout;
  final Function(ScannedGymWorkout)? onSaved;

  const GymWorkoutReviewScreen({
    super.key,
    required this.initialWorkout,
    this.onSaved,
  });

  @override
  State<GymWorkoutReviewScreen> createState() => _GymWorkoutReviewScreenState();
}

class _GymWorkoutReviewScreenState extends State<GymWorkoutReviewScreen> {
  late String _title;
  late DateTime _workoutDate;
  late List<ExerciseItem> _exercises;
  ScannedGymWorkout? _cachedWorkout;
  Map<MuscleGroup, double>? _cachedMuscleDist;

  @override
  void initState() {
    super.initState();
    _title = widget.initialWorkout.title;
    _workoutDate = widget.initialWorkout.timestamp;
    _exercises = List<ExerciseItem>.from(widget.initialWorkout.exercises);
  }

  void _invalidateWorkoutCache() {
    _cachedWorkout = null;
    _cachedMuscleDist = null;
  }

  ScannedGymWorkout get _currentWorkout {
    return _cachedWorkout ??= ScannedGymWorkout(
      id: widget.initialWorkout.id,
      title: _title,
      timestamp: _workoutDate,
      exercises: _exercises,
      rawOcrText: widget.initialWorkout.rawOcrText,
    );
  }

  Map<MuscleGroup, double> get _muscleLoadDistribution {
    return _cachedMuscleDist ??= _currentWorkout.muscleLoadDistribution;
  }

  void _addSet(int exerciseIndex) {
    HapticService.selection();
    final ex = _exercises[exerciseIndex];
    final lastSet = ex.sets.isNotEmpty ? ex.sets.last : null;
    final newSet = WorkoutSet(
      setNumber: ex.sets.length + 1,
      reps: lastSet?.reps ?? 8,
      weight: lastSet?.weight ?? 0.0,
      weightUnit: lastSet?.weightUnit ?? 'kg',
    );

    setState(() {
      _exercises[exerciseIndex] = ex.copyWith(sets: [...ex.sets, newSet]);
      _invalidateWorkoutCache();
    });
  }

  Future<void> _removeSet(int exerciseIndex, int setIndex) async {
    final ex = _exercises[exerciseIndex];
    if (ex.sets.length <= 1) {
      _removeExercise(exerciseIndex);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete set?'.tr(dialogContext)),
        content: Text(
          'Remove set #{number} from {exercise}?'.trWith({
            'number': setIndex + 1,
            'exercise': ex.name,
          }, dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
            child: Text('Delete'.tr(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    HapticService.light();
    final newSets = List<WorkoutSet>.from(ex.sets)..removeAt(setIndex);
    // Renumber remaining sets
    final renumbered = <WorkoutSet>[];
    for (int i = 0; i < newSets.length; i++) {
      renumbered.add(newSets[i].copyWith(setNumber: i + 1));
    }

    setState(() {
      _exercises[exerciseIndex] = ex.copyWith(sets: renumbered);
      _invalidateWorkoutCache();
    });
  }

  void _updateSetWeight(int exerciseIndex, int setIndex, double delta) {
    HapticService.selection();
    final ex = _exercises[exerciseIndex];
    final s = ex.sets[setIndex];
    final newWeight = (s.weight + delta).clamp(0.0, 500.0);

    final newSets = List<WorkoutSet>.from(ex.sets);
    newSets[setIndex] = s.copyWith(weight: newWeight);

    setState(() {
      _exercises[exerciseIndex] = ex.copyWith(sets: newSets);
      _invalidateWorkoutCache();
    });
  }

  void _updateSetReps(int exerciseIndex, int setIndex, int delta) {
    HapticService.selection();
    final ex = _exercises[exerciseIndex];
    final s = ex.sets[setIndex];
    final newReps = (s.reps + delta).clamp(1, 100);

    final newSets = List<WorkoutSet>.from(ex.sets);
    newSets[setIndex] = s.copyWith(reps: newReps);

    setState(() {
      _exercises[exerciseIndex] = ex.copyWith(sets: newSets);
      _invalidateWorkoutCache();
    });
  }

  void _removeExercise(int index) {
    HapticService.medium();
    final removed = _exercises[index];
    setState(() {
      _exercises.removeAt(index);
      _invalidateWorkoutCache();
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
            final insertAt = index.clamp(0, _exercises.length);
            setState(() {
              _exercises.insert(insertAt, removed);
              _invalidateWorkoutCache();
            });
          },
        ),
      ),
    );
  }

  void _openAddExerciseCatalogModal() {
    HapticService.light();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Add exercise'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CatalogSearchModal(
        onSelected: (definition) {
          final newExercise = ExerciseItem(
            id: definition.id,
            name: definition.englishName,
            czechName: definition.czechName,
            primaryMuscle: definition.primaryMuscle,
            secondaryMuscles: definition.secondaryMuscles,
            isBodyweight: definition.isBodyweight,
            sets: [
              const WorkoutSet(setNumber: 1, reps: 8, weight: 0.0),
              const WorkoutSet(setNumber: 2, reps: 8, weight: 0.0),
              const WorkoutSet(setNumber: 3, reps: 8, weight: 0.0),
            ],
          );
          setState(() {
            _exercises.add(newExercise);
            _invalidateWorkoutCache();
          });
        },
      ),
    );
  }

  void _saveAndFinish() {
    HapticService.success();
    widget.onSaved?.call(_currentWorkout);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppTheme.success,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Trénink uložen (${UnitPreferencesService.instance.formatWeight(_currentWorkout.totalVolumeKg, decimals: 0)}, ${_currentWorkout.totalSetsCount} sérií)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.shellSurfaceAlt,
        duration: const Duration(seconds: 3),
      ),
    );

    Navigator.of(context).pop(_currentWorkout);
  }

  @override
  Widget build(BuildContext context) {
    final workout = _currentWorkout;
    final muscleDist = _muscleLoadDistribution;

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.shellSurface,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Zpět',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppTheme.shellText,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                _title,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Text(
              'Revize rozpoznaného tréninku',
              style: TextStyle(color: AppTheme.accessibleCyan, fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.edit_outlined,
              color: AppTheme.shellMuted,
              size: 20,
            ),
            tooltip: 'Upravit název',
            onPressed: () => _editTitleDialog(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                children: [
                  // KPI Cards: Volume, Sets, Reps
                  _buildKpiSection(workout),
                  const SizedBox(height: 16),

                  // Muscle Load Distribution Card
                  _buildMuscleDistributionCard(muscleDist),
                  const SizedBox(height: 20),

                  // Section Header: Exercises
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'ROZPOZNANÉ CVIKY (${_exercises.length})',
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppTheme.accessibleCyan,
                        ),
                        onPressed: _openAddExerciseCatalogModal,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Přidat cvik',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (_exercises.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          const Icon(
                            Icons.fitness_center_outlined,
                            size: 48,
                            color: AppTheme.shellMuted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Žádné cviky v rozpisu',
                            style: TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.cyanAccent,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: _openAddExerciseCatalogModal,
                            child: const Text('Vybrat z katalogu'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(_exercises.length, (i) {
                      return _buildExerciseCard(i, _exercises[i]);
                    }),

                  const SizedBox(height: 24),
                ],
              ),
            ),

            // Bottom Floating Confirmation Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppTheme.shellSurface,
                border: Border(top: BorderSide(color: AppTheme.shellBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.cyanAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _exercises.isNotEmpty ? _saveAndFinish : null,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_rounded, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Potvrdit a uložit do deníku',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiSection(ScannedGymWorkout workout) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            label: 'OBJEM VÁHY',
            value: UnitPreferencesService.instance.isImperial
                ? UnitPreferencesService.instance.formatWeight(
                    workout.totalVolumeKg,
                    decimals: 0,
                  )
                : (workout.totalVolumeKg >= 1000
                      ? '${(workout.totalVolumeKg / 1000).toStringAsFixed(1)} t'
                      : '${workout.totalVolumeKg.toStringAsFixed(0)} kg'),
            color: AppTheme.accessibleCyan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricCard(
            label: 'CELKEM SÉRIÍ',
            value: '${workout.totalSetsCount}',
            color: AppTheme.accessibleAmber,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricCard(
            label: 'OPAKOVÁNÍ',
            value: '${workout.totalRepsCount}',
            color: AppTheme.accessibleGreen,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMuscleDistributionCard(Map<MuscleGroup, double> dist) {
    if (dist.isEmpty) return const SizedBox.shrink();

    // Sort descending by load percentage
    final sorted = dist.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.pie_chart_outline_rounded,
                size: 16,
                color: AppTheme.accessibleCyan,
              ),
              SizedBox(width: 8),
              Text(
                'ZASAŽENÉ SVALOVÉ PARTIE',
                style: TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Visual segmented progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                children: sorted.map((entry) {
                  return Expanded(
                    flex: (entry.value * 10).round().clamp(1, 1000),
                    child: Container(color: entry.key.accentColor),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Muscle chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: sorted.map((entry) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: entry.key.accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: entry.key.accentColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: entry.key.accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${entry.key.shortLabel} ${entry.value.toStringAsFixed(0)}%',
                      style: TextStyle(
                        color: entry.key.accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseCard(int exIndex, ExerciseItem exercise) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header: Exercise Name & Muscle Badge
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: exercise.primaryMuscle.accentColor.withValues(
                      alpha: 0.15,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    exercise.primaryMuscle.shortLabel,
                    style: TextStyle(
                      color: exercise.primaryMuscle.accentColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.displayName,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (exercise.isBodyweight)
                        const Text(
                          'Cvik s vlastní vahou',
                          style: TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.danger,
                    size: 20,
                  ),
                  tooltip: 'Odstranit cvik',
                  onPressed: () => _removeExercise(exIndex),
                ),
              ],
            ),
          ),

          const Divider(color: AppTheme.shellBorder, height: 1),

          // Working Sets List (Column avoids nested shrinkWrap ListView layout)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: [
                for (
                  int setIdx = 0;
                  setIdx < exercise.sets.length;
                  setIdx++
                ) ...[
                  if (setIdx > 0) const SizedBox(height: 6),
                  Builder(
                    builder: (context) {
                      final setItem = exercise.sets[setIdx];
                      return Row(
                        children: [
                          // Set #
                          SizedBox(
                            width: 32,
                            child: Text(
                              '#${setItem.setNumber}',
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          // Weight Stepper
                          Expanded(
                            flex: 5,
                            child: Builder(
                              builder: (context) {
                                final canDecreaseWeight = setItem.weight > 0.0;
                                final canIncreaseWeight =
                                    setItem.weight < 500.0;
                                final weightDecimals =
                                    UnitPreferencesService.instance.isImperial
                                    ? 1
                                    : (setItem.weight % 1 == 0 ? 0 : 1);
                                final weightText = UnitPreferencesService
                                    .instance
                                    .formatWeight(
                                      setItem.weight,
                                      decimals: weightDecimals,
                                    );
                                return AccessibleStepperScope(
                                  label: 'Weight'.tr(),
                                  valueText: weightText,
                                  decreasedValueText: canDecreaseWeight
                                      ? UnitPreferencesService.instance
                                            .formatWeight(
                                              (setItem.weight - 2.5).clamp(
                                                0.0,
                                                500.0,
                                              ),
                                              decimals: weightDecimals,
                                            )
                                      : null,
                                  increasedValueText: canIncreaseWeight
                                      ? UnitPreferencesService.instance
                                            .formatWeight(
                                              (setItem.weight + 2.5).clamp(
                                                0.0,
                                                500.0,
                                              ),
                                              decimals: weightDecimals,
                                            )
                                      : null,
                                  onDecrease: canDecreaseWeight
                                      ? () => _updateSetWeight(
                                          exIndex,
                                          setIdx,
                                          -2.5,
                                        )
                                      : null,
                                  onIncrease: canIncreaseWeight
                                      ? () => _updateSetWeight(
                                          exIndex,
                                          setIdx,
                                          2.5,
                                        )
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.shellBackground,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Semantics(
                                          container: true,
                                          button: true,
                                          enabled: canDecreaseWeight,
                                          label:
                                              UnitPreferencesService
                                                  .instance
                                                  .isImperial
                                              ? 'Snížit váhu o 5 lb'
                                              : 'Snížit váhu o 2,5 kg',
                                          onTap: canDecreaseWeight
                                              ? () => _updateSetWeight(
                                                  exIndex,
                                                  setIdx,
                                                  -2.5,
                                                )
                                              : null,
                                          child: CyraFocusableTap(
                                            exposeDisabledSemantics: true,
                                            onTap: canDecreaseWeight
                                                ? () => _updateSetWeight(
                                                    exIndex,
                                                    setIdx,
                                                    -2.5,
                                                  )
                                                : null,
                                            child: ExcludeSemantics(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                child: Icon(
                                                  Icons.remove,
                                                  size: 16,
                                                  color: canDecreaseWeight
                                                      ? AppTheme.accessibleCyan
                                                      : AppTheme.accessibleCyan
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          weightText,
                                          style: const TextStyle(
                                            color: AppTheme.shellText,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Semantics(
                                          container: true,
                                          button: true,
                                          enabled: canIncreaseWeight,
                                          label:
                                              UnitPreferencesService
                                                  .instance
                                                  .isImperial
                                              ? 'Zvýšit váhu o 5 lb'
                                              : 'Zvýšit váhu o 2,5 kg',
                                          onTap: canIncreaseWeight
                                              ? () => _updateSetWeight(
                                                  exIndex,
                                                  setIdx,
                                                  2.5,
                                                )
                                              : null,
                                          child: CyraFocusableTap(
                                            exposeDisabledSemantics: true,
                                            onTap: canIncreaseWeight
                                                ? () => _updateSetWeight(
                                                    exIndex,
                                                    setIdx,
                                                    2.5,
                                                  )
                                                : null,
                                            child: ExcludeSemantics(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                child: Icon(
                                                  Icons.add,
                                                  size: 16,
                                                  color: canIncreaseWeight
                                                      ? AppTheme.accessibleCyan
                                                      : AppTheme.accessibleCyan
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Reps Stepper
                          Expanded(
                            flex: 4,
                            child: Builder(
                              builder: (context) {
                                final canDecreaseReps = setItem.reps > 1;
                                final canIncreaseReps = setItem.reps < 100;
                                return AccessibleStepperScope(
                                  label: 'Reps'.tr(),
                                  valueText: '${setItem.reps} rep',
                                  decreasedValueText: canDecreaseReps
                                      ? '${setItem.reps - 1} rep'
                                      : null,
                                  increasedValueText: canIncreaseReps
                                      ? '${setItem.reps + 1} rep'
                                      : null,
                                  onDecrease: canDecreaseReps
                                      ? () =>
                                            _updateSetReps(exIndex, setIdx, -1)
                                      : null,
                                  onIncrease: canIncreaseReps
                                      ? () => _updateSetReps(exIndex, setIdx, 1)
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.shellBackground,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Semantics(
                                          container: true,
                                          button: true,
                                          enabled: canDecreaseReps,
                                          label: 'Snížit počet opakování',
                                          onTap: canDecreaseReps
                                              ? () => _updateSetReps(
                                                  exIndex,
                                                  setIdx,
                                                  -1,
                                                )
                                              : null,
                                          child: CyraFocusableTap(
                                            exposeDisabledSemantics: true,
                                            onTap: canDecreaseReps
                                                ? () => _updateSetReps(
                                                    exIndex,
                                                    setIdx,
                                                    -1,
                                                  )
                                                : null,
                                            child: ExcludeSemantics(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                child: Icon(
                                                  Icons.remove,
                                                  size: 16,
                                                  color: canDecreaseReps
                                                      ? AppTheme.orangeAccent
                                                      : AppTheme.orangeAccent
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${setItem.reps} rep',
                                          style: const TextStyle(
                                            color: AppTheme.shellText,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Semantics(
                                          container: true,
                                          button: true,
                                          enabled: canIncreaseReps,
                                          label: 'Zvýšit počet opakování',
                                          onTap: canIncreaseReps
                                              ? () => _updateSetReps(
                                                  exIndex,
                                                  setIdx,
                                                  1,
                                                )
                                              : null,
                                          child: CyraFocusableTap(
                                            exposeDisabledSemantics: true,
                                            onTap: canIncreaseReps
                                                ? () => _updateSetReps(
                                                    exIndex,
                                                    setIdx,
                                                    1,
                                                  )
                                                : null,
                                            child: ExcludeSemantics(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                child: Icon(
                                                  Icons.add,
                                                  size: 16,
                                                  color: canIncreaseReps
                                                      ? AppTheme.orangeAccent
                                                      : AppTheme.orangeAccent
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          // Delete Set Button
                          IconButton(
                            tooltip: 'Odebrat sérii',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppTheme.shellMuted,
                            ),
                            onPressed: () => _removeSet(exIndex, setIdx),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),

          // Add Set Button
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                foregroundColor: AppTheme.shellMuted,
                alignment: Alignment.centerLeft,
              ),
              onPressed: () => _addSet(exIndex),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
              label: const Text(
                '+ Přidat sérii',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _editTitleDialog() {
    final controller = TextEditingController(text: _title);
    String? errorText;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.shellSurface,
          title: Text(
            'Edit workout title'.tr(ctx),
            style: const TextStyle(color: AppTheme.shellText),
          ),
          content: TextField(
            controller: controller,
            style: const TextStyle(color: AppTheme.shellText),
            decoration: InputDecoration(
              labelText: 'Workout title'.tr(ctx),
              hintText: 'Workout title'.tr(ctx),
              hintStyle: const TextStyle(color: AppTheme.shellMuted),
              errorText: errorText,
            ),
            onChanged: (_) {
              if (errorText != null) {
                setDialogState(() => errorText = null);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel'.tr(ctx),
                style: const TextStyle(color: AppTheme.shellMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cyanAccent,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                final trimmed = controller.text.trim();
                if (trimmed.isEmpty) {
                  final msg = 'Please enter a workout title.'.tr(ctx);
                  setDialogState(() => errorText = msg);
                  AccessibilityAnnouncer.announce(ctx, msg);
                  return;
                }
                setState(() {
                  _title = trimmed;
                  _invalidateWorkoutCache();
                });
                Navigator.of(ctx).pop();
              },
              child: Text('Save'.tr(ctx)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Catalog search bottom sheet modal to add an exercise.
class _CatalogSearchModal extends StatefulWidget {
  final Function(CatalogExerciseDefinition) onSelected;

  const _CatalogSearchModal({required this.onSelected});

  @override
  State<_CatalogSearchModal> createState() => _CatalogSearchModalState();
}

class _CatalogSearchModalState extends State<_CatalogSearchModal> {
  Timer? _searchDebounce;
  String _searchQuery = '';
  String _cachedQuery = '\x00';
  List<CatalogExerciseDefinition> _cachedFiltered = const [];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<CatalogExerciseDefinition> filtered;
    if (_cachedQuery == _searchQuery) {
      filtered = _cachedFiltered;
    } else {
      final q = _searchQuery.toLowerCase();
      filtered = ExerciseCatalog.allExercises.where((def) {
        if (q.isEmpty) return true;
        return def.czechName.toLowerCase().contains(q) ||
            def.englishName.toLowerCase().contains(q) ||
            def.aliases.any((a) => a.toLowerCase().contains(q));
      }).toList();
      _cachedQuery = _searchQuery;
      _cachedFiltered = filtered;
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.only(top: 14, left: 16, right: 16),
      decoration: const BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.shellMuted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            headingLevel: 2,
            child: const Text(
              'Katalog cviků (65+ cviků)',
              style: TextStyle(
                color: AppTheme.shellText,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            autofocus: true,
            style: const TextStyle(color: AppTheme.shellText),
            decoration: InputDecoration(
              labelText: 'Hledat cvik',
              hintText: 'Hledat cvik (např. bench, dřep, shyby)...',
              hintStyle: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.accessibleCyan,
              ),
              filled: true,
              fillColor: AppTheme.shellBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.shellBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.shellBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.accessibleCyan),
              ),
            ),
            onChanged: (val) {
              _searchDebounce?.cancel();
              if (val.isEmpty) {
                if (_searchQuery.isNotEmpty) {
                  setState(() => _searchQuery = '');
                }
                return;
              }
              _searchDebounce = Timer(const Duration(milliseconds: 180), () {
                if (!mounted || val == _searchQuery) return;
                setState(() => _searchQuery = val);
              });
            },
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Nalezeno cviků: ${filtered.length}',
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? Semantics(
                    liveRegion: true,
                    child: const Center(
                      child: Text(
                        'Žádné odpovídající cviky',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (ctx, i) =>
                        const Divider(color: AppTheme.shellBorder, height: 1),
                    itemBuilder: (context, idx) {
                      final item = filtered[idx];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        leading: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: item.primaryMuscle.accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(
                          item.czechName,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '${item.primaryMuscle.shortLabel} • ${item.category}',
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 12,
                          ),
                        ),
                        onTap: () {
                          HapticService.selection();
                          widget.onSelected(item);
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
