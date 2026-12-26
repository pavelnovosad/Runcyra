import 'package:flutter/material.dart';

import '../../models/track_oval_tactics_models.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/track/track_oval_visualizer_painter.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../theme/app_motion.dart';

/// Screen for World Athletics 400m track tactics, lane geometries, and curve physics
class TrackOvalTacticsScreen extends StatefulWidget {
  final TrackDisciplineType initialDiscipline;
  final int initialLane;
  final bool autoAnimateRunner;

  const TrackOvalTacticsScreen({
    super.key,
    this.initialDiscipline = TrackDisciplineType.sprint400m,
    this.initialLane = 1,
    this.autoAnimateRunner = true,
  });

  @override
  State<TrackOvalTacticsScreen> createState() => _TrackOvalTacticsScreenState();
}

class _TrackOvalTacticsScreenState extends State<TrackOvalTacticsScreen>
    with SingleTickerProviderStateMixin {
  // Apple HIG & Figma UI3 Standard
  static const Color _bgDark = Colors.black;
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _neonCyan = Color(0xFF38BDF8);
  static const Color _neonGold = Color(0xFFFFD60A);
  static const Color _neonGreen = Color(0xFF30D158);
  static const Color _neonAmber = Color(0xFFFF9F0A);
  static const Color _neonRed = Color(0xFFFF453A);

  late TrackDisciplineType _selectedDiscipline;
  late int _selectedLane;
  late Duration _targetTime;
  int? _selectedSectorIndex;
  TrackSurfaceTheme _surfaceTheme = TrackSurfaceTheme.olympicRed;
  final double _athleteWeightKg = 72.0;

  late AnimationController _runnerController;
  bool _isAnimationRunning = true;

  @override
  void initState() {
    super.initState();
    _selectedDiscipline = widget.initialDiscipline;
    _selectedLane = widget.initialLane.clamp(1, 8);
    _targetTime = _selectedDiscipline.defaultTargetTime;

    _isAnimationRunning = widget.autoAnimateRunner;
    _runnerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _runnerController.stop();
    } else if (_isAnimationRunning && !_runnerController.isAnimating) {
      _runnerController.repeat();
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _runnerController.dispose();
    super.dispose();
  }

  void _onDisciplineChanged(TrackDisciplineType discipline) {
    setState(() {
      _selectedDiscipline = discipline;
      _targetTime = discipline.defaultTargetTime;
      _selectedSectorIndex = null;
    });
  }

  void _onLaneChanged(int lane) {
    setState(() {
      _selectedLane = lane;
    });
  }

  void _toggleAnimation() {
    setState(() {
      if (_isAnimationRunning) {
        _runnerController.stop();
        _isAnimationRunning = false;
      } else {
        if (!AppMotion.reduced(context)) {
          _runnerController.repeat();
        }
        _isAnimationRunning = true;
      }
    });
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60);
    final ms = d.inMilliseconds.remainder(1000) ~/ 100;
    if (m > 0) {
      return '$m:${s.toString().padLeft(2, '0')}.${ms}s';
    }
    return '$s.${ms}s';
  }

  @override
  Widget build(BuildContext context) {
    final plan = TrackLapStrategyPlan.generate(
      discipline: _selectedDiscipline,
      laneNumber: _selectedLane,
      targetTime: _targetTime,
      athleteWeightKg: _athleteWeightKg,
    );

    final maxLateralNewtons = plan.laneGeometry.centripetalForceNewtons(
      plan.sectors.first.avgSpeedMps,
      _athleteWeightKg,
    );

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _cardBg,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              child: const Text(
                'Dráhový 400m Taktik & Fyzika Zatáček',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            Text(
              'World Athletics Pravidlo 14 • Odstředivé přetížení a rozvržení sil',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _surfaceTheme.label,
            icon: Icon(
              Icons.palette_outlined,
              color: _surfaceTheme == TrackSurfaceTheme.olympicRed
                  ? _neonRed
                  : Colors.blueAccent,
            ),
            onPressed: () {
              setState(() {
                _surfaceTheme = _surfaceTheme == TrackSurfaceTheme.olympicRed
                    ? TrackSurfaceTheme.berlinBlue
                    : TrackSurfaceTheme.olympicRed;
              });
            },
          ),
          IconButton(
            tooltip: _isAnimationRunning ? 'Pozastavit běžce' : 'Spustit běžce',
            icon: Icon(
              _isAnimationRunning
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
              color: _neonCyan,
            ),
            onPressed: _toggleAnimation,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Discipline Selector Chips
            _buildDisciplineSelector(),

            const SizedBox(height: 14),

            // 2. Interactive Track Visualizer Canvas
            _buildTrackVisualizerCard(plan),

            const SizedBox(height: 14),

            // 3. Lane Selector (Lanes 1 to 8)
            _buildLaneSelector(plan),

            const SizedBox(height: 14),

            // 4. Centripetal Force & Curve Deceleration Penalty
            _buildCentripetalPhysicsCard(plan, maxLateralNewtons),

            const SizedBox(height: 14),

            // 5. Tactical 4-Sector Splits Breakdown
            _buildSectorSplitsCard(plan),

            const SizedBox(height: 14),

            // 6. Lane Strategic Advantage & World Athletics Geometry Card
            _buildTacticalAnalysisCard(plan),

            const SizedBox(height: 20),

            // 7. Bottom CTA Button
            _buildStartSessionButton(context),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildDisciplineSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: TrackDisciplineType.values.map((disc) {
          final isSelected = disc == _selectedDiscipline;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                disc.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.black : Colors.white70,
                ),
              ),
              selected: isSelected,
              selectedColor: _neonCyan,
              backgroundColor: _cardBg,
              side: BorderSide(
                color: isSelected
                    ? _neonCyan
                    : Colors.white.withValues(alpha: 0.12),
              ),
              onSelected: (_) => _onDisciplineChanged(disc),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTrackVisualizerCard(TrackLapStrategyPlan plan) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _surfaceTheme.trackColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'OVÁL 400M • DRÁHA $_selectedLane',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Cíl: ${_formatDuration(_targetTime)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _neonGold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Canvas rendering the Olympic track
          SizedBox(
            height: 220,
            width: double.infinity,
            child: Semantics(
              image: true,
              label:
                  'Olympic track oval diagram, lane $_selectedLane${_selectedSectorIndex != null ? ', sector ${_selectedSectorIndex! + 1}' : ''}, radius ${plan.laneGeometry.radiusMeters.toStringAsFixed(2)} meters',
              child: ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: TrackOvalVisualizerPainter(
                            selectedLane: _selectedLane,
                            selectedSectorIndex: _selectedSectorIndex,
                            surfaceTheme: _surfaceTheme,
                            showStaggers: true,
                            showSectorCues: true,
                            drawRunner: false,
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _runnerController,
                          builder: (context, _) {
                            return CustomPaint(
                              painter: TrackOvalRunnerOverlayPainter(
                                selectedLane: _selectedLane,
                                runnerProgress: _runnerController.value,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Poloměr R: ${plan.laneGeometry.radiusMeters.toStringAsFixed(2)} m',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              Text(
                'Předsazení: +${plan.laneGeometry.staggerOffsetMeters.toStringAsFixed(2)} m',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _neonCyan,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLaneSelector(TrackLapStrategyPlan plan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'VÝBĚR DRÁHY (1 AŽ 8)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: Colors.white60,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(8, (index) {
            final laneNum = index + 1;
            final isSelected = laneNum == _selectedLane;
            return CyraFocusableTap(
              selected: isSelected,
              inMutuallyExclusiveGroup: true,
              onTap: () => _onLaneChanged(laneNum),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 38,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? _neonAmber : _cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? _neonAmber
                        : Colors.white.withValues(alpha: 0.15),
                    width: isSelected ? 2 : 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: _neonAmber.withValues(alpha: 0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    '$laneNum',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isSelected ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildCentripetalPhysicsCard(
    TrackLapStrategyPlan plan,
    double maxLateralNewtons,
  ) {
    final penalty = plan.totalCurveTimePenaltySeconds;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.speed, color: _neonCyan, size: 20),
              const SizedBox(width: 8),
              const Text(
                'FYZIKA ZATÁČEK & DOSTŘEDIVÁ SÍLA',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  label: 'ODSTŘEDIVÉ G',
                  value: '${plan.maxCentripetalGForce.toStringAsFixed(2)} g',
                  sub: 'max v zatáčce',
                  color: plan.maxCentripetalGForce > 0.35
                      ? _neonRed
                      : _neonAmber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  label: 'BOČNÍ SÍLA Fc',
                  value: '${maxLateralNewtons.toStringAsFixed(0)} N',
                  sub:
                      'při váze ${UnitPreferencesService.instance.formatWeight(_athleteWeightKg, decimals: 0)}',
                  color: _neonCyan,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  label: 'ZTRÁTA V OBLOUKU',
                  value: '+${penalty.toStringAsFixed(2)} s',
                  sub: 'Greene/Kram model',
                  color: penalty > 0.15 ? _neonGold : _neonGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Explanation badge
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: _neonCyan, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Při rychlosti ${UnitPreferencesService.instance.speedInPreferredUnit(plan.averageSpeedKmh).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit} působí v Dráze $_selectedLane dostředivé zrychlení ${plan.laneGeometry.centripetalAcceleration(plan.sectors.first.avgSpeedMps).toStringAsFixed(2)} m/s². Vnitřní noha musí absorbovat o ${(_selectedLane == 1 ? 16 : 6)}% vyšší vertikálně-laterální impulz než na rovince.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white54,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(fontSize: 9, color: Colors.white38)),
        ],
      ),
    );
  }

  Widget _buildSectorSplitsCard(TrackLapStrategyPlan plan) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.timeline, color: _neonAmber, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'TAKTICKÝ ROZPIS 4 SEKTORŮ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Text(
                'Klepněte pro zobrazení',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...plan.sectors.map((sec) {
            final isSelected = _selectedSectorIndex == sec.sectorIndex;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                button: true,
                selected: isSelected,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() {
                      _selectedSectorIndex =
                          _selectedSectorIndex == sec.sectorIndex
                          ? null
                          : sec.sectorIndex;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF30D158).withValues(alpha: 0.12)
                          : Colors.black26,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF30D158)
                            : Colors.white.withValues(alpha: 0.06),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF30D158)
                                        : Colors.white12,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${sec.sectorIndex}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: isSelected
                                            ? Colors.black
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  sec.sectorName,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Text(
                                  sec.formattedSplit,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: _neonGold,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white10,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${UnitPreferencesService.instance.speedInPreferredUnit(sec.avgSpeedKmh).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _neonCyan,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Battery progress
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value:
                                      sec.anaerobicBatteryRemainingPercent /
                                      100.0,
                                  minHeight: 6,
                                  backgroundColor: Colors.white10,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    sec.anaerobicBatteryRemainingPercent > 50
                                        ? _neonGreen
                                        : (sec.anaerobicBatteryRemainingPercent >
                                                  25
                                              ? _neonAmber
                                              : _neonRed),
                                  ),
                                  semanticsLabel: 'Anaerobic battery remaining',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Kapacita: ${sec.anaerobicBatteryRemainingPercent}%',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white54,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          sec.tacticalCue,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTacticalAnalysisCard(TrackLapStrategyPlan plan) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline, color: _neonGold, size: 20),
              SizedBox(width: 8),
              Text(
                'STRATEGIE DRÁHY & GEOMETRIE',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            plan.laneAdvantageAnalysis,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSimpleParam('Délka rovinky', '84.39 m'),
              _buildSimpleParam('Délka oblouku', '115.61 m'),
              _buildSimpleParam('Šířka dráhy', '1.22 m'),
              _buildSimpleParam('Celkem kol', '${plan.discipline.lapsCount}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleParam(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white38)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildStartSessionButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _neonCyan,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 4,
        ),
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: _cardBg,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: _neonCyan),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Dráhový plán pro ${_selectedDiscipline.title} (Dráha $_selectedLane) byl aktivován.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        },
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.directions_run, size: 22),
            SizedBox(width: 10),
            Text(
              'SPUSTIT DRÁHOVÝ TRÉNINK',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
