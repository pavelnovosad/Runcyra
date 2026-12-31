import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../models/game_mode_athlete.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/game_mode_service.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_responsive_action_row.dart';

class MuscleZone {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  double tension; // 0.0 (released) to 1.0 (tense)
  bool isRehabilitated = false;

  MuscleZone({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.tension,
  });
}

class PhysioRehabScreen extends StatefulWidget {
  const PhysioRehabScreen({
    super.key,
    required this.athlete,
    this.onAthleteUpdated,
  });

  final GameModeAthlete athlete;
  final ValueChanged<GameModeAthlete>? onAthleteUpdated;

  @override
  State<PhysioRehabScreen> createState() => _PhysioRehabScreenState();
}

class _PhysioRehabScreenState extends State<PhysioRehabScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late GameModeAthlete _currentAthlete = widget.athlete;
  // Local muscle sectors
  final List<MuscleZone> _muscles = [
    MuscleZone(
      id: 'quads',
      name: 'Quads (Thighs)',
      description: 'Accumulated stress from hill sprints and interval reps.',
      icon: Icons.accessibility_new_rounded,
      tension: 0.72,
    ),
    MuscleZone(
      id: 'hams',
      name: 'Hamstrings',
      description:
          'Tightness from high-velocity sprints and rapid deceleration.',
      icon: Icons.nordic_walking_rounded,
      tension: 0.65,
    ),
    MuscleZone(
      id: 'calves',
      name: 'Calf Muscles',
      description: 'Stiffness from cadence drills and light tempo runs.',
      icon: Icons.directions_run_rounded,
      tension: 0.84,
    ),
    MuscleZone(
      id: 'achilles',
      name: 'Achilles Tendons',
      description:
          'Critical overload zone from transitioning to carbon-plated spikes.',
      icon: Icons.healing_rounded,
      tension: 0.90,
    ),
  ];

  late MuscleZone _selectedMuscle = _muscles[0];
  double _injuryRisk = 48.0; // Simulated risk score (ACWR baseline)

  // Breathing/Rehab minigame states
  bool _isRehabActive = false;
  double _breathCycle = 0.0; // 0.0 to 1.0 (expanding/shrinking)
  bool _isInhaling = true;
  String _breathGuidance = 'INHALE';
  String? _lastAnnouncedGuidance;
  final ValueNotifier<({double cycle, String guidance, bool isInhaling})>
  _breathNotifier =
      ValueNotifier<({double cycle, String guidance, bool isInhaling})>((
        cycle: 0.0,
        guidance: 'INHALE',
        isInhaling: true,
      ));
  Timer? _breathTimer;
  bool _isAppResumed = true;
  bool _isRouteCurrent = true;
  int _rehabProgress = 0; // 0 to 100% completed massage

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Risk baseline calculated from athlete training counts
    _injuryRisk = (35.0 + (widget.athlete.trainingSessions * 1.5)).clamp(
      10.0,
      95.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _breathTimer?.cancel();
    _breathNotifier.dispose();
    super.dispose();
  }

  void _startPhysioRehab() {
    _breathCycle = 0.0;
    _isInhaling = true;
    _breathGuidance = 'INHALE';
    _lastAnnouncedGuidance = 'INHALE';
    _breathNotifier.value = (cycle: 0.0, guidance: 'INHALE', isInhaling: true);
    if (_isAppResumed && _isRouteCurrent && !AppMotion.pauseLiveUpdates.value) {
      unawaited(AccessibilityAnnouncer.announce(context, 'INHALE'.tr()));
    }
    setState(() {
      _isRehabActive = true;
      _rehabProgress = 0;
    });

    HapticService.heavy();

    // Breathing loop timer (updates ValueNotifier only — zero root rebuilds)
    _breathTimer?.cancel();
    _breathTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_isAppResumed || !_isRouteCurrent) {
        return;
      }
      if (AppMotion.pauseLiveUpdates.value) return;

      if (_isInhaling) {
        _breathCycle += 0.02;
        if (_breathCycle >= 1.0) {
          _breathCycle = 1.0;
          _isInhaling = false;
          _breathGuidance = 'HOLD DURING EXHALE';
          HapticService.selection();
        } else if (_breathCycle >= 0.8) {
          _breathGuidance = 'PREPARE TO EXHALE';
        } else {
          _breathGuidance = 'SLOW INHALE...';
        }
      } else {
        _breathCycle -= 0.02;
        if (_breathCycle <= 0.0) {
          _breathCycle = 0.0;
          _isInhaling = true;
          _breathGuidance = 'INHALE';
          HapticService.selection();
        } else if (_breathCycle <= 0.25) {
          _breathGuidance = 'MAINTAIN TENSION';
        } else {
          _breathGuidance = 'EXHALE & RELEASE!';
        }
      }
      if (_breathGuidance != _lastAnnouncedGuidance) {
        _lastAnnouncedGuidance = _breathGuidance;
        unawaited(
          AccessibilityAnnouncer.announce(context, _breathGuidance.tr()),
        );
      }
      _breathNotifier.value = (
        cycle: _breathCycle,
        guidance: _breathGuidance,
        isInhaling: _isInhaling,
      );
    });
  }

  void _performMassageStroke() {
    if (!_isRehabActive) return;

    // Perfect timing window is when breathing is exhaling (shrinking) and in the uvolnění target zone (0.3 to 0.7)
    final isOptimalWindow =
        !_isInhaling && _breathCycle >= 0.3 && _breathCycle <= 0.72;

    setState(() {
      if (isOptimalWindow) {
        _rehabProgress += 12;
        HapticService.heavy();

        // Relieve tension of selected muscle
        _selectedMuscle.tension = math.max(0.0, _selectedMuscle.tension - 0.1);

        if (_rehabProgress >= 100) {
          _rehabProgress = 100;
          _finishPhysioRehab(success: true);
        }
      } else {
        // Tapped out of sync
        _rehabProgress = math.max(0, _rehabProgress - 5);
        HapticService.light();
      }
    });
  }

  void _finishPhysioRehab({required bool success}) {
    _breathTimer?.cancel();
    setState(() {
      _isRehabActive = false;
    });

    if (success) {
      final recovered = _currentAthlete.applyPhysioRecovery(musclesReleased: 1);
      setState(() {
        _currentAthlete = recovered;
        _selectedMuscle.isRehabilitated = true;
        _selectedMuscle.tension = 0.0;

        // Significantly reduce injury risk
        _injuryRisk = math.max(10.0, _injuryRisk - 15.0);
      });

      widget.onAthleteUpdated?.call(recovered);
      unawaited(GameModeService().saveAthlete(recovered));
      HapticService.success();

      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message:
              'Treatment successful! {muscle} released. Injury risk reduced by 15%!'
                  .trWith({'muscle': _selectedMuscle.name.tr()}),
          backgroundColor: const Color(0xFF10B981),
          textStyle: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                _buildHeaderHud(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale = MediaQuery.textScalerOf(
                        context,
                      ).scale(1);
                      if (constraints.maxWidth < 600 || textScale >= 1.35) {
                        return SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildAnatomicalModelView(compact: true),
                              _buildPhysioTreatmentPanel(
                                expandTreatment: false,
                              ),
                            ],
                          ),
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 4, child: _buildAnatomicalModelView()),
                          Expanded(
                            flex: 5,
                            child: _buildPhysioTreatmentPanel(),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderHud() {
    final backButton = IconButton(
      tooltip: 'Back'.tr(),
      icon: const Icon(
        Icons.arrow_back_ios_new_rounded,
        color: AppTheme.shellText,
      ),
      onPressed: () {
        HapticService.selection();
        _breathTimer?.cancel();
        Navigator.of(context).pop();
      },
    );
    final titleWidget = Semantics(
      header: true,
      headingLevel: 1,
      child: Text(
        'PHYSIO REHAB CENTER'.tr(),
        style: const TextStyle(
          color: AppTheme.shellText,
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
    );
    final riskPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.shield_rounded,
            color: _injuryRisk > 50
                ? const Color(0xFFB91C1C)
                : const Color(0xFF15803D),
            size: 16,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Vulnerability: {risk}%'.trWith({
                'risk': _injuryRisk.toStringAsFixed(1),
              }),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            if (constraints.maxWidth < 360 || textScale >= 1.35) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CyraResponsiveActionRow(
                    spaceBetween: true,
                    spacing: 8,
                    runSpacing: 8,
                    children: [backButton, riskPill],
                  ),
                  const SizedBox(height: 8),
                  titleWidget,
                ],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                backButton,
                Expanded(child: Center(child: titleWidget)),
                riskPill,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnatomicalModelView({bool compact = false}) {
    final mapArea = Stack(
      alignment: Alignment.center,
      children: [
        // Vector Anatomical Silhouette Placeholder
        Opacity(
          opacity: 0.14,
          child: Icon(
            Icons.accessibility_new_rounded,
            size: math.min(MediaQuery.of(context).size.height * 0.45, 180.0),
            color: AppTheme.shellText,
          ),
        ),
        // Hotspot 1: Quads (Upper Thighs)
        _buildMuscleHotspot(
          muscle: _muscles[0],
          topOffset: -60.0,
          leftOffset: -20.0,
        ),
        // Hotspot 2: Hamstrings (Back Thighs)
        _buildMuscleHotspot(
          muscle: _muscles[1],
          topOffset: -20.0,
          leftOffset: 25.0,
        ),
        // Hotspot 3: Calves (Lower Legs)
        _buildMuscleHotspot(
          muscle: _muscles[2],
          topOffset: 50.0,
          leftOffset: 15.0,
        ),
        // Hotspot 4: Achilles (Ankles)
        _buildMuscleHotspot(
          muscle: _muscles[3],
          topOffset: 110.0,
          leftOffset: -10.0,
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Column(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'ATHLETE ANATOMICAL MAP'.tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (compact)
              SizedBox(height: 260, child: mapArea)
            else
              Expanded(child: mapArea),
            const SizedBox(height: 10),
            Text(
              'Tap any muscle zone above to begin targeted massage therapy.'
                  .tr(),
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMuscleHotspot({
    required MuscleZone muscle,
    required double topOffset,
    required double leftOffset,
  }) {
    final isSelected = _selectedMuscle.id == muscle.id;
    final color = muscle.isRehabilitated
        ? const Color(0xFF10B981)
        : (muscle.tension > 0.7
              ? const Color(0xFFEF4444)
              : const Color(0xFFFBBF24));

    return Transform.translate(
      offset: Offset(leftOffset, topOffset),
      child: Semantics(
        container: true,
        button: true,
        selected: isSelected,
        enabled: !_isRehabActive,
        label: muscle.name.tr(),
        child: InkWell(
          onTap: _isRehabActive
              ? null
              : () {
                  HapticService.selection();
                  setState(() => _selectedMuscle = muscle);
                },
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: isSelected ? 38 : 28,
            height: isSelected ? 38 : 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: isSelected ? 0.35 : 0.18),
              border: Border.all(color: color, width: isSelected ? 2.5 : 1.5),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.6),
                  blurRadius: isSelected ? 12 : 6,
                  spreadRadius: isSelected ? 2 : 0,
                ),
              ],
            ),
            child: Center(
              child: Icon(
                muscle.icon,
                color: Colors.white,
                size: isSelected ? 18 : 14,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhysioTreatmentPanel({bool expandTreatment = true}) {
    final treatmentContent = _isRehabActive
        ? _buildBreathingGameInterface()
        : _buildRehabStartPrompt();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: expandTreatment ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB91C1C).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PHYSIO & MUSCLE RELEASE'.tr(),
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        _selectedMuscle.name.tr(),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              _selectedMuscle.description.tr(),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _buildTensionMetricsCard(),
            const SizedBox(height: 20),
            if (expandTreatment)
              Expanded(child: treatmentContent)
            else
              treatmentContent,
          ],
        ),
      ),
    );
  }

  Widget _buildTensionMetricsCard() {
    final pct = (_selectedMuscle.tension * 100).round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Acute muscle tension:'.tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$pct%',
                style: TextStyle(
                  color: _selectedMuscle.isRehabilitated
                      ? const Color(0xFF15803D)
                      : (_selectedMuscle.tension > 0.7
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFFB45309)),
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: _selectedMuscle.tension,
              minHeight: 6,
              backgroundColor: AppTheme.progressTrackColor,
              valueColor: AlwaysStoppedAnimation<Color>(
                _selectedMuscle.isRehabilitated
                    ? const Color(0xFF15803D)
                    : (_selectedMuscle.tension > 0.7
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFFB45309)),
              ),
              semanticsLabel: 'Muscle tension',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRehabStartPrompt() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectedMuscle.isRehabilitated) ...[
            const Icon(
              Icons.check_circle_outline_rounded,
              color: Color(0xFF15803D),
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'MUSCLE FULLY REHABILITATED!'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Excellent recovery. You can select another tense muscle from the map.'
                  .tr(),
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 12),
            ),
          ] else ...[
            const Icon(Icons.spa_rounded, size: 48, color: AppTheme.shellMuted),
            const SizedBox(height: 14),
            Text(
              'Ready for Massage Therapy'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Synchronize your breath with targeted pressure strokes to flush accumulated lactic acid.'
                  .tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _startPhysioRehab,
              icon: const Icon(Icons.spa_rounded),
              label: Text('START TREATMENT'.tr()),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ).withDualContrastFocus(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBreathingGameInterface() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ValueListenableBuilder<
            ({double cycle, String guidance, bool isInhaling})
          >(
            valueListenable: _breathNotifier,
            builder: (context, breath, _) {
              final scaleValue = 0.5 + (breath.cycle * 0.5);
              final isTargetWindow =
                  !breath.isInhaling &&
                  breath.cycle >= 0.3 &&
                  breath.cycle <= 0.72;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    liveRegion: true,
                    container: true,
                    child: Text(
                      breath.guidance.tr(),
                      style: TextStyle(
                        color: isTargetWindow
                            ? const Color(0xFF15803D)
                            : AppTheme.shellText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Interactive Breathing Halo
                  CyraFocusableTap(
                    semanticLabel: 'Breathing massage stroke'.tr(context),
                    onTap: _performMassageStroke,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Expanding glowing halo
                        Transform.scale(
                          scale: scaleValue,
                          child: Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isTargetWindow
                                  ? const Color(
                                      0xFF10B981,
                                    ).withValues(alpha: 0.16)
                                  : const Color(
                                      0xFFEF4444,
                                    ).withValues(alpha: 0.12),
                              border: Border.all(
                                color: isTargetWindow
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444),
                                width: 2.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isTargetWindow
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFEF4444),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Center Touch target
                        Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.blueAccent,
                            border: Border.all(
                              color: AppTheme.blueAccent.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.touch_app_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'TAP IN RELEASE ZONE (EXHALE)'.tr(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 14),
          // Progress bar for current rehab session
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _rehabProgress / 100.0,
                    minHeight: 8,
                    backgroundColor: AppTheme.progressTrackColor,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF15803D),
                    ),
                    semanticsLabel: 'Rehab session progress',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$_rehabProgress%',
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
