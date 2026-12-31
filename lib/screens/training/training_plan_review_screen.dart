import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/training/structured_interval_models.dart';
import '../../models/training/training_plan_scan_models.dart';
import '../../models/training_plan.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/export/watch_export_bridge.dart';
import '../../services/training/parsers/training_plan_parser.dart';
import '../../services/training/training_plan_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Review, edit, and confirmation screen for scanned coach plans.
/// Allows full inline modification of days, training types, distances, durations,
/// inspecting/editing raw OCR text with live re-parsing, and direct watch sync export.
class TrainingPlanReviewScreen extends StatefulWidget {
  final ScannedTrainingPlan initialPlan;
  final Function(ScannedTrainingPlan)? onPlanSaved;

  const TrainingPlanReviewScreen({
    super.key,
    required this.initialPlan,
    this.onPlanSaved,
  });

  @override
  State<TrainingPlanReviewScreen> createState() =>
      _TrainingPlanReviewScreenState();
}

class _TrainingPlanReviewScreenState extends State<TrainingPlanReviewScreen> {
  late ScannedTrainingPlan _plan;
  final WatchExportBridge _watchBridge = const WatchExportBridge();
  final TrainingPlanService _planService = TrainingPlanService();
  final TrainingPlanParser _parser = TrainingPlanParser();

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _plan = widget.initialPlan;
  }

  void _exportWorkoutToWatch(StructuredIntervalWorkout workout) {
    HapticService.selection();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: workout.name.trim().isNotEmpty
          ? workout.name.trim()
          : 'Export to watch'.tr(context),
      enableVerticalScroll: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) =>
          _WatchExportModal(workout: workout, watchBridge: _watchBridge),
    );
  }

  Future<void> _savePlanToCalendar() async {
    HapticService.success();
    setState(() => _isSaving = true);

    try {
      // 1. Direct persistence to TrainingPlanService
      await _planService.saveScannedPlan(_plan);

      // 2. Notify parent callback
      widget.onPlanSaved?.call(_plan);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message:
              'Plan "{title}" added to calendar ({count} scheduled workouts)'
                  .trWith({
                    'title': _plan.title,
                    'count': _plan.days.length,
                  }, context),
          icon: Icons.check_circle_rounded,
          backgroundColor: AppTheme.shellSurfaceAlt,
          duration: const Duration(seconds: 4),
          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      );

      Navigator.of(context).pop(_plan);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Error saving plan: {error}'.trWith({
            'error': '$e',
          }, context),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  void _showEditDayModal(int dayIndex) {
    HapticService.medium();
    final day = _plan.days[dayIndex];

    final titleController = TextEditingController(text: day.title);
    final descController = TextEditingController(text: day.description);
    double distanceKm = day.targetDistanceKm ?? 0.0;
    int durationMinutes = day.targetDurationMinutes ?? 0;
    TrainingType selectedType = day.trainingType;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: day.dayName.trim().isNotEmpty
          ? '${'Edit workout day'.tr(context)}: ${day.dayName}'
          : 'Edit workout day'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: EdgeInsets.only(
              top: 16,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: AppTheme.shellBorder)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.shellMuted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Edit {day} ({date})'.trWith({
                            'day': day.dayName,
                            'date': DateFormat.Md(
                              Localizations.localeOf(ctx).toLanguageTag(),
                            ).format(day.date),
                          }, ctx),
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.danger,
                          size: 22,
                        ),
                        tooltip: 'Delete this day'.tr(ctx),
                        onPressed: () {
                          HapticService.light();
                          Navigator.of(ctx).pop();
                          _removeDay(dayIndex);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Training Type selector chips
                  Text(
                    'WORKOUT TYPE:'.tr(context),
                    style: TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    role: SemanticsRole.radioGroup,
                    container: true,
                    explicitChildNodes: true,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildTypeChip(
                          type: TrainingType.easyRun,
                          label: 'Easy Run'.tr(context),
                          isSelected: selectedType == TrainingType.easyRun,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.easyRun,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.intervals,
                          label: 'Intervals'.tr(context),
                          isSelected: selectedType == TrainingType.intervals,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.intervals,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.tempoRun,
                          label: 'Tempo',
                          isSelected: selectedType == TrainingType.tempoRun,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.tempoRun,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.longRun,
                          label: 'Long Run'.tr(context),
                          isSelected: selectedType == TrainingType.longRun,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.longRun,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.strength,
                          label: 'Gym'.tr(context),
                          isSelected: selectedType == TrainingType.strength,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.strength,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.rest,
                          label: 'Rest'.tr(context),
                          isSelected: selectedType == TrainingType.rest,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.rest,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.race,
                          label: 'Race'.tr(context),
                          isSelected: selectedType == TrainingType.race,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.race,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.recovery,
                          label: 'Recovery'.tr(context),
                          isSelected: selectedType == TrainingType.recovery,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.recovery,
                          ),
                        ),
                        _buildTypeChip(
                          type: TrainingType.crossTraining,
                          label: 'Cross-training',
                          isSelected:
                              selectedType == TrainingType.crossTraining,
                          onTap: () => setModalState(
                            () => selectedType = TrainingType.crossTraining,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title field
                  TextField(
                    controller: titleController,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Workout name'.tr(context),
                      labelStyle: const TextStyle(color: AppTheme.shellMuted),
                      filled: true,
                      fillColor: AppTheme.shellBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Distance and Duration steppers (if not rest day)
                  if (selectedType != TrainingType.rest) ...[
                    Row(
                      children: [
                        // Distance (km)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                UnitPreferencesService.instance.isImperial
                                    ? 'Distance (mi)'.tr()
                                    : 'Distance (km)'.tr(),
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AccessibleStepperScope(
                                label:
                                    UnitPreferencesService.instance.isImperial
                                    ? 'Distance (mi)'.tr()
                                    : 'Distance (km)'.tr(),
                                valueText: UnitPreferencesService.instance
                                    .formatDistance(distanceKm, decimals: 1),
                                decreasedValueText: distanceKm > 0.0
                                    ? UnitPreferencesService.instance
                                          .formatDistance(
                                            (distanceKm - 1.0).clamp(
                                              0.0,
                                              100.0,
                                            ),
                                            decimals: 1,
                                          )
                                    : null,
                                increasedValueText: distanceKm < 100.0
                                    ? UnitPreferencesService.instance
                                          .formatDistance(
                                            (distanceKm + 1.0).clamp(
                                              0.0,
                                              100.0,
                                            ),
                                            decimals: 1,
                                          )
                                    : null,
                                onDecrease: distanceKm > 0.0
                                    ? () {
                                        setModalState(() {
                                          distanceKm = (distanceKm - 1.0).clamp(
                                            0.0,
                                            100.0,
                                          );
                                        });
                                      }
                                    : null,
                                onIncrease: distanceKm < 100.0
                                    ? () {
                                        setModalState(() {
                                          distanceKm = (distanceKm + 1.0).clamp(
                                            0.0,
                                            100.0,
                                          );
                                        });
                                      }
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        tooltip: 'Decrease distance'.tr(
                                          context,
                                        ),
                                        icon: const Icon(
                                          Icons.remove,
                                          size: 18,
                                          color: AppTheme.shellMuted,
                                        ),
                                        onPressed: distanceKm > 0.0
                                            ? () {
                                                setModalState(() {
                                                  distanceKm =
                                                      (distanceKm - 1.0).clamp(
                                                        0.0,
                                                        100.0,
                                                      );
                                                });
                                              }
                                            : null,
                                      ),
                                      Text(
                                        UnitPreferencesService.instance
                                            .formatDistance(
                                              distanceKm,
                                              decimals: 1,
                                            ),
                                        style: const TextStyle(
                                          color: AppTheme.accessibleCyan,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Increase distance'.tr(
                                          context,
                                        ),
                                        icon: const Icon(
                                          Icons.add,
                                          size: 18,
                                          color: AppTheme.shellMuted,
                                        ),
                                        onPressed: distanceKm < 100.0
                                            ? () {
                                                setModalState(() {
                                                  distanceKm =
                                                      (distanceKm + 1.0).clamp(
                                                        0.0,
                                                        100.0,
                                                      );
                                                });
                                              }
                                            : null,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Duration (min)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Time (min)'.tr(context),
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AccessibleStepperScope(
                                label: 'Time (min)'.tr(context),
                                valueText: '$durationMinutes min',
                                decreasedValueText: durationMinutes > 0
                                    ? '${(durationMinutes - 5).clamp(0, 360)} min'
                                    : null,
                                increasedValueText: durationMinutes < 360
                                    ? '${(durationMinutes + 5).clamp(0, 360)} min'
                                    : null,
                                onDecrease: durationMinutes > 0
                                    ? () {
                                        setModalState(() {
                                          durationMinutes =
                                              (durationMinutes - 5).clamp(
                                                0,
                                                360,
                                              );
                                        });
                                      }
                                    : null,
                                onIncrease: durationMinutes < 360
                                    ? () {
                                        setModalState(() {
                                          durationMinutes =
                                              (durationMinutes + 5).clamp(
                                                0,
                                                360,
                                              );
                                        });
                                      }
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        tooltip: 'Decrease duration'.tr(
                                          context,
                                        ),
                                        icon: const Icon(
                                          Icons.remove,
                                          size: 18,
                                          color: AppTheme.shellMuted,
                                        ),
                                        onPressed: durationMinutes > 0
                                            ? () {
                                                setModalState(() {
                                                  durationMinutes =
                                                      (durationMinutes - 5)
                                                          .clamp(0, 360);
                                                });
                                              }
                                            : null,
                                      ),
                                      Text(
                                        '$durationMinutes min',
                                        style: const TextStyle(
                                          color: AppTheme.blueAccent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Increase duration'.tr(
                                          context,
                                        ),
                                        icon: const Icon(
                                          Icons.add,
                                          size: 18,
                                          color: AppTheme.shellMuted,
                                        ),
                                        onPressed: durationMinutes < 360
                                            ? () {
                                                setModalState(() {
                                                  durationMinutes =
                                                      (durationMinutes + 5)
                                                          .clamp(0, 360);
                                                });
                                              }
                                            : null,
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
                    const SizedBox(height: 12),
                  ],

                  // Description
                  TextField(
                    controller: descController,
                    maxLines: 3,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Notes / Workout description'.tr(context),
                      labelStyle: const TextStyle(color: AppTheme.shellMuted),
                      filled: true,
                      fillColor: AppTheme.shellBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Confirm button
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accessibleCyan,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ).withDualContrastFocus(),
                    onPressed: () {
                      HapticService.selection();
                      final updatedDay = day.copyWith(
                        title: titleController.text.trim().isNotEmpty
                            ? titleController.text.trim()
                            : day.title,
                        description: descController.text.trim(),
                        trainingType: selectedType,
                        targetDistanceKm: selectedType == TrainingType.rest
                            ? 0.0
                            : distanceKm,
                        targetDurationMinutes: selectedType == TrainingType.rest
                            ? 0
                            : durationMinutes,
                      );

                      final newDays = List<PlannedTrainingDay>.from(_plan.days);
                      newDays[dayIndex] = updatedDay;

                      setState(() {
                        _plan = _plan.copyWith(days: newDays);
                      });

                      Navigator.of(ctx).pop();
                    },
                    child: Text(
                      'Save day edits'.tr(context),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeChip({
    required TrainingType type,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.accessibleCyan
              : AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppTheme.accessibleCyan : AppTheme.shellBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.shellText,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  void _removeDay(int index) {
    HapticService.light();
    final removed = _plan.days[index];
    final newDays = List<PlannedTrainingDay>.from(_plan.days)..removeAt(index);
    setState(() {
      _plan = _plan.copyWith(days: newDays);
    });
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Day removed'.tr(context)),
        duration: const Duration(days: 1),
        showCloseIcon: true,
        action: SnackBarAction(
          label: 'Undo'.tr(context),
          onPressed: () {
            if (!mounted) return;
            final restored = List<PlannedTrainingDay>.from(_plan.days);
            final insertAt = index.clamp(0, restored.length);
            restored.insert(insertAt, removed);
            setState(() {
              _plan = _plan.copyWith(days: restored);
            });
          },
        ),
      ),
    );
  }

  void _addNewDay() {
    HapticService.selection();
    final nextDate = _plan.days.isNotEmpty
        ? _plan.days.last.date.add(const Duration(days: 1))
        : DateTime.now();

    final newDay = PlannedTrainingDay(
      id: 'day_${DateTime.now().microsecondsSinceEpoch}',
      date: nextDate,
      dayName: _getCzechDayName(nextDate.weekday),
      trainingType: TrainingType.easyRun,
      title: 'New running workout'.tr(context),
      description: UnitPreferencesService.instance.isImperial
          ? '8 km easy run'
                .tr(context)
                .replaceAll(
                  '8 km',
                  UnitPreferencesService.instance.formatDistance(
                    8,
                    decimals: 1,
                  ),
                )
          : '8 km easy run'.tr(context),
      targetDistanceKm: 8.0,
      targetDurationMinutes: 45,
    );

    final newDays = List<PlannedTrainingDay>.from(_plan.days)..add(newDay);
    setState(() {
      _plan = _plan.copyWith(days: newDays);
    });

    _showEditDayModal(newDays.length - 1);
  }

  String _getCzechDayName(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Monday'.tr();
      case DateTime.tuesday:
        return 'Tuesday'.tr();
      case DateTime.wednesday:
        return 'Wednesday'.tr();
      case DateTime.thursday:
        return 'Thursday'.tr();
      case DateTime.friday:
        return 'Friday'.tr();
      case DateTime.saturday:
        return 'Saturday'.tr();
      case DateTime.sunday:
      default:
        return 'Sunday'.tr();
    }
  }

  void _showRawOcrEditModal() {
    HapticService.medium();
    final textController = TextEditingController(text: _plan.rawOcrText);
    String? errorText;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Original scanned plan text'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.only(
            top: 16,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: AppTheme.shellBorder)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.shellMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'Original scanned plan text'.tr(context),
                  style: TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'You can fix OCR errors from the photo and re-analyze the plan.'
                    .tr(context),
                style: TextStyle(color: AppTheme.shellMuted, fontSize: 12),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: textController,
                maxLines: 9,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 13,
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  labelText: 'Plan text'.tr(ctx),
                  errorText: errorText,
                  filled: true,
                  fillColor: AppTheme.shellBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setSheetState(() => errorText = null);
                  }
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accessibleCyan,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ).withDualContrastFocus(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  'Re-analyze and recalculate'.tr(ctx),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  final updatedRaw = textController.text.trim();
                  if (updatedRaw.isEmpty) {
                    final msg = 'Please enter plan text.'.tr(ctx);
                    setSheetState(() => errorText = msg);
                    AccessibilityAnnouncer.announce(ctx, msg);
                    return;
                  }

                  final reParsed = _parser.parse(
                    updatedRaw,
                    specialization: _plan.specialization,
                    startDate: _plan.startDate,
                    planTitle: _plan.title,
                  );

                  setState(() {
                    _plan = reParsed;
                  });

                  Navigator.of(ctx).pop();
                  HapticService.success();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditPlanTitleDialog() {
    final titleController = TextEditingController(text: _plan.title);
    String? errorText;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: AppTheme.shellSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Rename plan'.tr(ctx),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: TextField(
            controller: titleController,
            autofocus: true,
            style: const TextStyle(color: AppTheme.shellText),
            decoration: InputDecoration(
              labelText: 'Plan title'.tr(ctx),
              errorText: errorText,
              filled: true,
              fillColor: AppTheme.shellBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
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
                backgroundColor: AppTheme.accessibleCyan,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final newTitle = titleController.text.trim();
                if (newTitle.isEmpty) {
                  final msg = 'Please enter a plan title.'.tr(ctx);
                  setDialogState(() => errorText = msg);
                  AccessibilityAnnouncer.announce(ctx, msg);
                  return;
                }
                setState(() {
                  _plan = _plan.copyWith(title: newTitle);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.shellSurface,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back'.tr(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppTheme.shellText,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: CyraFocusableTap(
          onTap: _showEditPlanTitleDialog,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        _plan.title,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: AppTheme.shellMuted,
                  ),
                ],
              ),
              Text(
                'Focus: {focus}'.trWith({
                  'focus': _plan.specialization.displayName,
                }, context),
                style: const TextStyle(
                  color: AppTheme.accessibleCyan,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.text_snippet_outlined,
              color: AppTheme.accessibleCyan,
              size: 22,
            ),
            tooltip: 'Show original text'.tr(context),
            onPressed: _showRawOcrEditModal,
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
                  // Plan Overview KPI Cards
                  _buildSummaryCards(),
                  const SizedBox(height: 20),

                  // Calendar Timeline Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'WEEKLY SCHEDULE (TAP TO EDIT)'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accessibleCyan.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _plan.specialization.shortTag,
                          style: const TextStyle(
                            color: AppTheme.accessibleCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Days List
                  ...List.generate(_plan.days.length, (idx) {
                    final day = _plan.days[idx];
                    return _buildDayCard(day, idx);
                  }),

                  const SizedBox(height: 8),

                  // Add Day Button
                  OutlinedButton.icon(
                    onPressed: _addNewDay,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.accessibleCyan,
                      side: const BorderSide(color: AppTheme.accessibleCyan),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withFocusRingSide(),
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 18,
                    ),
                    label: Text(
                      '+ Add another day to plan'.tr(context),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),

            // Bottom Save Action Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppTheme.shellSurface,
                border: Border(top: BorderSide(color: AppTheme.shellBorder)),
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accessibleCyan,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ).withDualContrastFocus(),
                onPressed: _isSaving ? null : _savePlanToCalendar,
                child: _isSaving
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: Semantics(
                          liveRegion: true,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Loading'.tr(),
                            color: Colors.white,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.event_available_rounded, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Save to training calendar'.tr(context),
                            style: const TextStyle(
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
    );
  }

  Widget _buildSummaryCards() {
    return Row(
      children: [
        Expanded(
          child: _buildMetricTile(
            label: 'TOTAL RUNNING'.tr(context),
            value: UnitPreferencesService.instance.formatDistance(
              _plan.totalRunningKm,
              decimals: 1,
            ),
            color: AppTheme.accessibleCyan,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildMetricTile(
            label: 'RUNNING DAYS'.tr(context),
            value: '${_plan.runningSessionsCount}x',
            color: AppTheme.blueAccent,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildMetricTile(
            label: 'GYM'.tr(),
            value: '${_plan.strengthSessionsCount}x',
            color: AppTheme.orangeAccent,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildMetricTile(
            label: 'REST'.tr(),
            value: '${_plan.restDaysCount}x',
            color: AppTheme.greenAccent,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: AppTheme.resolveLightForeground(
                color,
                AppTheme.shellSurface,
                minRatio: 4.5,
              ),
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCard(PlannedTrainingDay day, int index) {
    final dateFormat = DateFormat('d. M.');
    final isRest = day.isRestDay;
    final isInterval = day.isIntervalDay;
    final isStrength = day.isStrengthDay;
    final isRace = day.trainingType == TrainingType.race;
    final isCross = day.trainingType == TrainingType.crossTraining;

    Color badgeColor = AppTheme.accessibleCyan;
    IconData typeIcon = Icons.directions_run_rounded;
    String typeLabel = 'Run'.tr(context);

    if (isRest) {
      badgeColor = AppTheme.greenAccent;
      typeIcon = Icons.nightlight_round;
      typeLabel = 'Rest'.tr(context);
    } else if (isStrength) {
      badgeColor = AppTheme.orangeAccent;
      typeIcon = Icons.fitness_center_rounded;
      typeLabel = 'Gym'.tr(context);
    } else if (isRace) {
      badgeColor = Colors.amber;
      typeIcon = Icons.emoji_events_rounded;
      typeLabel = 'Race'.tr(context);
    } else if (isCross) {
      badgeColor = Colors.purpleAccent;
      typeIcon = Icons.pedal_bike_rounded;
      typeLabel = 'Cross';
    } else if (isInterval) {
      badgeColor = AppTheme.magentaAccent;
      typeIcon = Icons.bolt_rounded;
      typeLabel = 'Intervals'.tr(context);
    }

    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () => _showEditDayModal(index),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isInterval
                ? AppTheme.magentaAccent.withValues(alpha: 0.35)
                : AppTheme.shellBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Day Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.shellSurfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${day.dayName} ${dateFormat.format(day.date)}',
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                LightSurfaceAccentPill(
                  label: typeLabel,
                  accent: badgeColor == Colors.amber
                      ? AppTheme.accessibleAmber
                      : badgeColor,
                  surface: AppTheme.shellSurface,
                  tintAlpha: 0.12,
                  icon: typeIcon,
                  iconSize: 14,
                  minRatio: 4.5,
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppTheme.shellMuted,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Title & Description
            Text(
              day.title,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (day.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                day.description,
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],

            if (day.targetDistanceKm != null && day.targetDistanceKm! > 0) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.straighten_rounded,
                    size: 14,
                    color: AppTheme.accessibleCyan,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Target: {dist}'.trWith({
                      'dist': UnitPreferencesService.instance.formatDistance(
                        day.targetDistanceKm!,
                        decimals: 1,
                      ),
                    }, context),
                    style: const TextStyle(
                      color: AppTheme.accessibleCyan,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (day.targetDurationMinutes != null &&
                      day.targetDurationMinutes! > 0) ...[
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: AppTheme.blueAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '~${day.targetDurationMinutes} min',
                      style: const TextStyle(
                        color: AppTheme.blueAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ],

            // Structured Interval Details if present
            if (day.structuredWorkout != null) ...[
              const SizedBox(height: 12),
              _buildIntervalDetailCard(day.structuredWorkout!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildIntervalDetailCard(StructuredIntervalWorkout workout) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.magentaAccent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 16,
                color: AppTheme.magentaAccent,
              ),
              const SizedBox(width: 6),
              Text(
                'Structured interval phases:'.tr(context),
                style: TextStyle(
                  color: AppTheme.magentaAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              // One-tap Watch Sync Pill Button
              CyraFocusableTap(
                onTap: () => _exportWorkoutToWatch(workout),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accessibleCyan.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.accessibleCyan.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.watch_rounded,
                        size: 14,
                        color: AppTheme.accessibleCyan,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Do hodinek',
                        style: TextStyle(
                          color: AppTheme.accessibleCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Steps list (Warmup, Repeat, Cooldown)
          if (workout.warmup != null)
            _buildStepRow(
              icon: Icons.flag_outlined,
              label: 'Warm-up'.tr(),
              value: workout.warmup!.displayGoal,
              target: workout.warmup!.target.formattedDescription,
              color: AppTheme.accessibleCyan,
            ),

          for (final block in workout.repeatBlocks) _buildRepeatRow(block),

          if (workout.cooldown != null)
            _buildStepRow(
              icon: Icons.sports_score_rounded,
              label: 'Cooldown'.tr(context),
              value: workout.cooldown!.displayGoal,
              target: workout.cooldown!.target.formattedDescription,
              color: AppTheme.blueAccent,
            ),
        ],
      ),
    );
  }

  Widget _buildStepRow({
    required IconData icon,
    required String label,
    required String value,
    required String target,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 12),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '($target)',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepeatRow(RepeatBlock block) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.magentaAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.repeat_rounded,
              size: 16,
              color: AppTheme.magentaAccent,
            ),
            const SizedBox(width: 8),
            Text(
              '${block.repeatCount}x',
              style: const TextStyle(
                color: AppTheme.magentaAccent,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                block.summary,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modal for exporting a structured interval workout to sports watches (Garmin/Coros FIT or Apple Watch).
class _WatchExportModal extends StatefulWidget {
  final StructuredIntervalWorkout workout;
  final WatchExportBridge watchBridge;

  const _WatchExportModal({required this.workout, required this.watchBridge});

  @override
  State<_WatchExportModal> createState() => _WatchExportModalState();
}

class _WatchExportModalState extends State<_WatchExportModal> {
  bool _isExporting = false;

  Future<void> _export(WatchEcosystem ecosystem) async {
    HapticService.medium();
    setState(() {
      _isExporting = true;
    });

    try {
      await widget.watchBridge.exportAndShareWorkout(
        widget.workout,
        ecosystem: ecosystem,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExporting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Export error: {error}'.trWith({'error': '$e'}, context),
            style: TextStyle(
              color: AppTheme.onSurfaceForBackground(AppTheme.danger),
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppTheme.danger,
          closeIconColor: AppTheme.onSurfaceForBackground(AppTheme.danger),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      decoration: const BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.shellMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(
                  Icons.watch_rounded,
                  color: AppTheme.accessibleCyan,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Export intervals to watch'.tr(context),
                    style: TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Send {name} directly to Garmin Connect, COROS, or Apple Watch.'
                  .trWith({'name': widget.workout.name}, context),
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 12),
            ),
            const SizedBox(height: 20),

            if (_isExporting)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      color: AppTheme.accessibleCyan,
                      semanticsLabel: 'Loading'.tr(),
                    ),
                  ),
                ),
              )
            else ...[
              _buildEcosystemTile(
                ecosystem: WatchEcosystem.garmin,
                title: 'Garmin (.FIT Workout)',
                description:
                    'For Forerunner, Fenix, Epix. Opens in Garmin Connect.'.tr(
                      context,
                    ),
                icon: Icons.speed_rounded,
                color: AppTheme.accessibleCyan,
              ),
              const SizedBox(height: 10),
              _buildEcosystemTile(
                ecosystem: WatchEcosystem.appleWatch,
                title: 'Apple Watch (WorkoutKit)',
                description: 'watchOS 10+ structured workout file.'.tr(context),
                icon: Icons.apple_rounded,
                color: Colors.white,
              ),
              const SizedBox(height: 10),
              _buildEcosystemTile(
                ecosystem: WatchEcosystem.coros,
                title: 'COROS (.FIT Workout)',
                description: 'For Pace, Apex, Vertix. Syncs via COROS app.'.tr(
                  context,
                ),
                icon: Icons.navigation_rounded,
                color: AppTheme.orangeAccent,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEcosystemTile({
    required WatchEcosystem ecosystem,
    required String title,
    required String description,
    required IconData icon,
    required Color color,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () => _export(ecosystem),
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.shellSurfaceAlt,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Row(
          children: [
            LightSurfaceTintedIconBox(
              icon: icon,
              accent: color,
              surface: AppTheme.shellSurfaceAlt,
              tintAlpha: 0.12,
              size: 42,
              iconSize: 22,
              borderRadius: 12,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppTheme.shellMuted,
            ),
          ],
        ),
      ),
    );
  }
}
