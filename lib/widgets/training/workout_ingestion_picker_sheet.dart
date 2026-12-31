import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../cyra/modal_semantics_scope.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/training/exercise_models.dart';
import '../../models/training/training_plan_scan_models.dart';
import '../../services/haptic_service.dart';
import '../../services/training/workout_ingestion_service.dart';
import '../../theme/app_theme.dart';
import '../../screens/training/gym_workout_review_screen.dart';
import '../../screens/training/training_plan_review_screen.dart';
import '../common/light_surface_accents.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/cyra_route_title.dart';

/// Minimalist, modern bottom sheet for scanning workouts or plans offline from photo/file.
class WorkoutIngestionPickerSheet extends StatefulWidget {
  final IngestionMode initialMode;
  final PlanSpecialization initialSpecialization;
  final Function(ScannedGymWorkout)? onGymWorkoutSaved;
  final Function(ScannedTrainingPlan)? onPlanSaved;

  const WorkoutIngestionPickerSheet({
    super.key,
    this.initialMode = IngestionMode.gymWorkout,
    this.initialSpecialization = PlanSpecialization.tenKmPace,
    this.onGymWorkoutSaved,
    this.onPlanSaved,
  });

  /// Static helper to display the sheet modal.
  static Future<void> show(
    BuildContext context, {
    IngestionMode initialMode = IngestionMode.gymWorkout,
    PlanSpecialization initialSpecialization = PlanSpecialization.tenKmPace,
    Function(ScannedGymWorkout)? onGymWorkoutSaved,
    Function(ScannedTrainingPlan)? onPlanSaved,
  }) {
    HapticService.selection();
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Import workout'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WorkoutIngestionPickerSheet(
        initialMode: initialMode,
        initialSpecialization: initialSpecialization,
        onGymWorkoutSaved: onGymWorkoutSaved,
        onPlanSaved: onPlanSaved,
      ),
    );
  }

  @override
  State<WorkoutIngestionPickerSheet> createState() =>
      _WorkoutIngestionPickerSheetState();
}

class _WorkoutIngestionPickerSheetState
    extends State<WorkoutIngestionPickerSheet> {
  final WorkoutIngestionService _service = WorkoutIngestionService();

  late IngestionMode _mode;
  late PlanSpecialization _specialization;
  bool _isProcessing = false;
  String _processingMessage = '';

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _specialization = widget.initialSpecialization;
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _handleSourceSelection(WorkoutIngestionSource source) async {
    HapticService.light();

    if (source == WorkoutIngestionSource.manualText) {
      _showManualTextInputDialog();
      return;
    }

    try {
      final filePath = await _service.pickMedia(source);
      if (filePath == null) return; // User cancelled

      setState(() {
        _isProcessing = true;
        _processingMessage =
            'Načítám soubor & analyzuji rozpis (100% offline)...';
      });

      if (_mode == IngestionMode.gymWorkout) {
        final workout = await _service.ingestGymWorkoutFromFile(filePath);
        if (!mounted) return;
        Navigator.of(context).pop();

        // Navigate to Gym Review Screen
        Navigator.of(context).push(
          cyraPageRoute(
            routeName: '/gym_workout_review_screen',
            title: 'Gym Workout Review',
            builder: (_) => GymWorkoutReviewScreen(
              initialWorkout: workout,
              onSaved: widget.onGymWorkoutSaved,
            ),
          ),
        );
      } else {
        final plan = await _service.ingestTrainingPlanFromFile(
          filePath,
          specialization: _specialization,
        );
        if (!mounted) return;
        Navigator.of(context).pop();

        // Navigate to Plan Review Screen
        final savedPlan = await Navigator.of(context).push<ScannedTrainingPlan>(
          cyraPageRoute(
            routeName: '/training_plan_review_screen',
            title: 'Training Plan Review',
            builder: (_) => TrainingPlanReviewScreen(
              initialPlan: plan,
              onPlanSaved: widget.onPlanSaved,
            ),
          ),
        );

        if (savedPlan != null) {
          widget.onPlanSaved?.call(savedPlan);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
      });
      HapticService.error();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Chyba při skenování / nahrávání: $e',
            style: TextStyle(
              color: AppTheme.onSurfaceForBackground(AppTheme.danger),
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: AppTheme.danger,
          closeIconColor: AppTheme.onSurfaceForBackground(AppTheme.danger),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _showManualTextInputDialog() {
    final textController = TextEditingController();

    String? errorText;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          backgroundColor: AppTheme.shellSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppTheme.shellBorder),
          ),
          title: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              _mode == IngestionMode.gymWorkout
                  ? 'Vložit rozpis cviků'
                  : 'Vložit text plánu',
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: textController,
                  maxLines: 8,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontFamily: 'monospace',
                  ),
                  decoration: InputDecoration(
                    labelText: _mode == IngestionMode.gymWorkout
                        ? 'Workout text'.tr(ctx)
                        : 'Plan text'.tr(ctx),
                    errorText: errorText,
                    hintText: _mode == IngestionMode.gymWorkout
                        ? 'Např.:\nBench 80kg 4x8\nDřep: 100 3x5\nTlaky JR 24kg 3x10\nShyby 4x10'
                        : 'Např.:\nPo: 8 km volně\nÚt: Posilovna\nSt: Rozklus 2 km + 6x 1000m @ 3:55/km, meziklus 90s + výklus 2 km\nČt: Volno\nPá: 10 km tempo 4:15\nNe: Dlouhý běh 18 km',
                    hintStyle: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                    ),
                    filled: true,
                    fillColor: AppTheme.shellBackground,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.inputBorderColor,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.inputBorderColor,
                      ),
                    ),
                    focusedBorder: AppTheme.lightFocusedBorder(
                      borderRadius: 12,
                    ),
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
              },
              child: const Text(
                'Zrušit',
                style: TextStyle(color: AppTheme.shellMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cyanAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                final raw = textController.text.trim();
                if (raw.isEmpty) {
                  final msg = _mode == IngestionMode.gymWorkout
                      ? 'Please enter workout text.'.tr(ctx)
                      : 'Please enter plan text.'.tr(ctx);
                  setDialogState(() => errorText = msg);
                  AccessibilityAnnouncer.announce(ctx, msg);
                  return;
                }
                Navigator.of(ctx).pop(); // close dialog
                Navigator.of(context).pop(); // close bottom sheet

                if (_mode == IngestionMode.gymWorkout) {
                  final workout = _service.ingestGymWorkoutFromText(raw);
                  Navigator.of(context).push(
                    cyraPageRoute(
                      routeName: '/gym_workout_review_screen',
                      title: 'Gym Workout Review',
                      builder: (_) => GymWorkoutReviewScreen(
                        initialWorkout: workout,
                        onSaved: widget.onGymWorkoutSaved,
                      ),
                    ),
                  );
                } else {
                  final plan = _service.ingestTrainingPlanFromText(
                    raw,
                    specialization: _specialization,
                  );
                  Navigator.of(context)
                      .push<ScannedTrainingPlan>(
                        cyraPageRoute(
                          routeName: '/training_plan_review_screen',
                          title: 'Training Plan Review',
                          builder: (_) => TrainingPlanReviewScreen(
                            initialPlan: plan,
                            onPlanSaved: widget.onPlanSaved,
                          ),
                        ),
                      )
                      .then((saved) {
                        if (saved != null) {
                          widget.onPlanSaved?.call(saved);
                        }
                      });
                }
              },
              child: const Text(
                'Zpracovat text',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: AppTheme.shellBorder, width: 1.5),
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Grab handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.shellMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header title
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.cyanAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.document_scanner_rounded,
                    color: AppTheme.accessibleCyan,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: const Text(
                          'Nahrát rozpis (Foto / Soubor)',
                          style: TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      Text(
                        'Chytré 100% offline rozpoznávání na zařízení',
                        style: TextStyle(
                          color: AppTheme.shellMuted.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Mode Selector: Gym vs Training Plan
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.shellBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: Semantics(
                role: SemanticsRole.tabBar,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  children: [
                    Expanded(
                      child: _buildModeTab(
                        mode: IngestionMode.trainingPlan,
                        icon: Icons.calendar_month_rounded,
                        label: 'Běžecký plán',
                      ),
                    ),
                    Expanded(
                      child: _buildModeTab(
                        mode: IngestionMode.gymWorkout,
                        icon: Icons.fitness_center_rounded,
                        label: 'Posilovna',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Specialization selector if Training Plan is selected
            if (_mode == IngestionMode.trainingPlan) ...[
              const Text(
                'ZVOLTE SPECIALIZACI / ZAMĚŘENÍ PLÁNU:',
                style: TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 38),
                child: Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (
                          var idx = 0;
                          idx < PlanSpecialization.values.length;
                          idx++
                        ) ...[
                          if (idx > 0) const SizedBox(width: 8),
                          Builder(
                            builder: (context) {
                              final spec = PlanSpecialization.values[idx];
                              final isSelected = _specialization == spec;
                              return CyraFocusableTap(
                                selected: isSelected,
                                inMutuallyExclusiveGroup: true,
                                onTap: () {
                                  HapticService.selection();
                                  setState(() {
                                    _specialization = spec;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppTheme.cyanAccent
                                        : AppTheme.shellSurfaceAlt,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppTheme.cyanAccent
                                          : AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      spec.displayName,
                                      style: TextStyle(
                                        color: isSelected
                                            ? Colors.black
                                            : AppTheme.shellText,
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Helpful tips banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.cyanAccent.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      color: AppTheme.resolveLightForeground(
                        AppTheme.cyanAccent,
                        AppTheme.shellSurface,
                        tintAlpha: 0.08,
                        minRatio: 3.0,
                      ),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Podporuje české i anglické dny (Po, Den 1), kilometry, metry, posilovnu, volno i strukturované úseky (např. 6x 1000m v tempu 3:55). Všechny dny lze po naskenování ručně upravit.',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (_isProcessing) ...[
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          semanticsLabel: 'Loading'.tr(),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.resolveLightForeground(
                              AppTheme.cyanAccent,
                              AppTheme.shellSurface,
                              minRatio: 3.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _processingMessage,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Action buttons grid
              Row(
                children: [
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.camera_alt_rounded,
                      title: 'Fotoaparát',
                      subtitle: 'Vyfotit papír / tabuli',
                      color: AppTheme.cyanAccent,
                      onTap: () =>
                          _handleSourceSelection(WorkoutIngestionSource.camera),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.photo_library_rounded,
                      title: 'Galerie',
                      subtitle: 'Vybrat fotku či screenshot',
                      color: AppTheme.blueAccent,
                      onTap: () => _handleSourceSelection(
                        WorkoutIngestionSource.gallery,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.picture_as_pdf_rounded,
                      title: 'Nahrát soubor',
                      subtitle: 'PDF, TXT, CSV, MD',
                      color: AppTheme.magentaAccent,
                      onTap: () =>
                          _handleSourceSelection(WorkoutIngestionSource.file),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.edit_note_rounded,
                      title: 'Zadat text',
                      subtitle: 'Vložit ze schránky',
                      color: AppTheme.greenAccent,
                      onTap: () => _handleSourceSelection(
                        WorkoutIngestionSource.manualText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildModeTab({
    required IngestionMode mode,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _mode == mode;
    return CyraFocusableTap(
      semanticRole: SemanticsRole.tab,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _mode = mode;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.shellSurfaceAlt : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppTheme.cyanAccent.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? AppTheme.resolveLightForeground(
                      AppTheme.cyanAccent,
                      AppTheme.shellSurfaceAlt,
                      minRatio: 3.0,
                    )
                  : AppTheme.shellMuted,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppTheme.shellText : AppTheme.shellMuted,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.shellSurfaceAlt,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LightSurfaceTintedIconBox(
              icon: icon,
              accent: color,
              surface: AppTheme.shellSurfaceAlt,
              tintAlpha: 0.12,
              size: 36,
              iconSize: 20,
              borderRadius: 10,
            ),
            const SizedBox(height: 12),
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
              subtitle,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
