import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../models/game_mode_athlete.dart';
import '../../services/game_mode_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../localization/app_strings.dart';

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
    with SingleTickerProviderStateMixin {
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
  Timer? _breathTimer;
  int _rehabProgress = 0; // 0 to 100% completed massage

  @override
  void initState() {
    super.initState();
    // Risk baseline calculated from athlete training counts
    _injuryRisk = (35.0 + (widget.athlete.trainingSessions * 1.5)).clamp(
      10.0,
      95.0,
    );
  }

  @override
  void dispose() {
    _breathTimer?.cancel();
    super.dispose();
  }

  void _startPhysioRehab() {
    setState(() {
      _isRehabActive = true;
      _rehabProgress = 0;
      _breathCycle = 0.0;
      _isInhaling = true;
      _breathGuidance = 'INHALE';
    });

    HapticService.heavy();

    // Breathing loop timer (updates cycle value)
    _breathTimer?.cancel();
    _breathTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) return;

      setState(() {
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
      });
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
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          content: Text(
            'Treatment successful! {muscle} released. Injury risk reduced by 15%!'
                .trWith({'muscle': _selectedMuscle.name.tr()}),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppCinematicBackground(
        variant: AppBackgroundVariant.recovery,
        child: Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: [
                  _buildHeaderHud(),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(flex: 4, child: _buildAnatomicalModelView()),
                        Expanded(flex: 5, child: _buildPhysioTreatmentPanel()),
                      ],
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

  Widget _buildHeaderHud() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Back'.tr(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                HapticService.selection();
                _breathTimer?.cancel();
                Navigator.of(context).pop();
              },
            ),
            Text(
              'PHYSIO REHAB CENTER'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.shield_rounded,
                    color: _injuryRisk > 50
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF10B981),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Vulnerability: {risk}%'.trWith({
                      'risk': _injuryRisk.toStringAsFixed(1),
                    }),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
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

  Widget _buildAnatomicalModelView() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF161618).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Column(
          children: [
            Text(
              'ATHLETE ANATOMICAL MAP'.tr(),
              style: const TextStyle(
                color: Color(0xFFEF4444),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Vector Anatomical Silhouette Placeholder
                  Opacity(
                    opacity: 0.28,
                    child: Icon(
                      Icons.accessibility_new_rounded,
                      size: MediaQuery.of(context).size.height * 0.45,
                      color: Colors.white,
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
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Tap any muscle zone above to begin targeted massage therapy.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.44),
                fontSize: 11,
              ),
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

  Widget _buildPhysioTreatmentPanel() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF090D1A).withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Color(0xFFEF4444),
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
                          color: Color(0xFFEF4444),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        _selectedMuscle.name.tr(),
                        style: const TextStyle(
                          color: Colors.white,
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
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _buildTensionMetricsCard(),
            const SizedBox(height: 20),
            Expanded(
              child: _isRehabActive
                  ? _buildBreathingGameInterface()
                  : _buildRehabStartPrompt(),
            ),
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
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Acute muscle tension:'.tr(),
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  color: _selectedMuscle.isRehabilitated
                      ? const Color(0xFF10B981)
                      : (_selectedMuscle.tension > 0.7
                            ? const Color(0xFFEF4444)
                            : const Color(0xFFFBBF24)),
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
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              valueColor: AlwaysStoppedAnimation<Color>(
                _selectedMuscle.isRehabilitated
                    ? const Color(0xFF10B981)
                    : (_selectedMuscle.tension > 0.7
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFFBBF24)),
              ),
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
              color: Color(0xFF10B981),
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'MUSCLE FULLY REHABILITATED!'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Excellent recovery. You can select another tense muscle from the map.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ] else ...[
            Icon(
              Icons.spa_rounded,
              size: 48,
              color: Colors.white.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 14),
            Text(
              'Ready for Massage Therapy'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Synchronize your breath with targeted pressure strokes to flush accumulated lactic acid.'
                  .tr(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.54),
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
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBreathingGameInterface() {
    final scaleValue = 0.5 + (_breathCycle * 0.5); // circular growth
    final isTargetWindow =
        !_isInhaling && _breathCycle >= 0.3 && _breathCycle <= 0.72;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _breathGuidance.tr(),
            style: TextStyle(
              color: isTargetWindow ? const Color(0xFF10B981) : Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 24),
          // Interactive Breathing Halo
          GestureDetector(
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
                          ? const Color(0xFF10B981).withValues(alpha: 0.16)
                          : const Color(0xFFEF4444).withValues(alpha: 0.12),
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
                    color: const Color(0xFF161618),
                    border: Border.all(color: Colors.white24, width: 1.5),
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
          const SizedBox(height: 24),
          Text(
            'TAP IN RELEASE ZONE (EXHALE)'.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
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
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF10B981),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$_rehabProgress%',
                style: const TextStyle(
                  color: Colors.white,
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
