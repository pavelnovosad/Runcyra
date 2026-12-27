import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/accessible_visual_encoding.dart';

import '../../models/running_biomechanics_models.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/biomechanics/foot_strike_heatmap_painter.dart';

class BiomechanicsLabScreen extends StatefulWidget {
  final RunningGaitMetrics? initialMetrics;

  const BiomechanicsLabScreen({super.key, this.initialMetrics});

  @override
  State<BiomechanicsLabScreen> createState() => _BiomechanicsLabScreenState();
}

class _BiomechanicsLabScreenState extends State<BiomechanicsLabScreen> {
  static const Color _bgDark = Colors.black;
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _cardSubtle = Color(0xFF1E1E22);
  static const Color _accentSky = Color(0xFF38BDF8);
  static const Color _accentOrange = Color(0xFFFF5E3A);
  static const Color _accentGreen = Color(0xFF30D158);
  static const Color _accentAmber = Color(0xFFFF9F0A);
  static const Color _accentPurple = Color(0xFFA855F7);

  late List<RunningGaitMetrics> _presets;
  late RunningGaitMetrics _currentMetrics;

  int _footViewMode = 0; // 0 = Dual, 1 = Left, 2 = Right
  String? _selectedZoneKey;

  @override
  void initState() {
    super.initState();
    _presets = RunningGaitMetrics.defaultPresets;
    _currentMetrics = widget.initialMetrics ?? _presets.first;
  }

  void _onSelectPreset(RunningGaitMetrics metrics) {
    HapticService.selection();
    setState(() {
      _currentMetrics = metrics;
      _selectedZoneKey = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Zpět',
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _accentSky.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _accentSky.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.directions_run_rounded,
                    color: _accentSky,
                    size: 14,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'BIOMECHANICS LAB',
                    style: TextStyle(
                      color: _accentSky,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                child: const Text(
                  'Laboratoř Běžecké Dynamiky',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    letterSpacing: -0.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Preset Profile Selector
              _buildPresetSelector(),

              const SizedBox(height: 16),

              // 2. Efficiency Score & Strike Archetype Banner
              _buildEfficiencyHeroCard(),

              const SizedBox(height: 16),

              // 3. Interactive Plantar Pressure Heatmap Card
              _buildHeatmapCard(),

              const SizedBox(height: 16),

              // 4. L/R Ground Contact Balance Gauge
              _buildBalanceSymmetryCard(),

              const SizedBox(height: 16),

              // 5. 6-Factor Biomechanical Telemetry Grid
              _buildTelemetryGrid(),

              const SizedBox(height: 16),

              // 6. Clinical Strain & Overstride Assessment
              _buildInjuryAssessmentCard(),

              const SizedBox(height: 16),

              // 7. Corrective Technique Drills Carousel
              _buildCorrectiveDrillsCard(),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetSelector() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final p = _presets[i];
          final isSelected = p.id == _currentMetrics.id;

          return ChoiceChip(
            label: Text(
              p.athleteName,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF8E8E93),
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                fontSize: 12,
              ),
            ),
            selected: isSelected,
            selectedColor: _accentSky.withValues(alpha: 0.20),
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isSelected
                    ? _accentSky
                    : Colors.white.withValues(alpha: 0.08),
                width: 0.8,
              ),
            ),
            onSelected: (_) => _onSelectPreset(p),
          );
        },
      ),
    );
  }

  Widget _buildEfficiencyHeroCard() {
    final score = _currentMetrics.efficiencyScore;
    final scoreColor = score >= 90
        ? _accentGreen
        : score >= 75
        ? _accentAmber
        : _accentOrange;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          // Circular Score Badge
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cardSubtle,
              border: Border.all(color: scoreColor, width: 2.5),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    score.toStringAsFixed(1),
                    style: TextStyle(
                      color: scoreColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const Text(
                    'INDEX',
                    style: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 16),

          // Details & Archetype
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'BĚŽECKÁ EFEKTIVITA',
                      style: TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scoreColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: scoreColor.withValues(alpha: 0.3),
                          width: 0.6,
                        ),
                      ),
                      child: Text(
                        score >= 90 ? 'ELITNÍ EKONOMIKA' : 'SOLIDNÍ',
                        style: TextStyle(
                          color: scoreColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _currentMetrics.footStrike.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _currentMetrics.footStrike.description,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeatmapCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.grain_rounded, color: _accentSky, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'PLANTÁRNÍ TLAKOVÁ HEATMAPA',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              // Foot toggle (Dual / Left / Right)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.06),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  children: [
                    _buildToggleChip('Obě', 0),
                    _buildToggleChip('L', 1),
                    _buildToggleChip('P', 2),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Foot Sole Canvas
          Center(
            child: SizedBox(
              height: 270,
              width: double.infinity,
              child: Semantics(
                image: true,
                label:
                    'Foot strike pressure heatmap, '
                    '${_footViewMode == 1
                        ? 'left foot'
                        : _footViewMode == 2
                        ? 'right foot'
                        : 'both feet'}',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: FootStrikeHeatmapPainter(
                      leftPressure: _currentMetrics.leftPressure,
                      rightPressure: _currentMetrics.rightPressure,
                      isLeftFootOnly: _footViewMode == 1,
                      isRightFootOnly: _footViewMode == 2,
                      selectedZoneKey: _selectedZoneKey,
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Non-color pressure tier legend (SC 1.4.1)
          const Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              AccessibleLegendItem(
                swatch: VisualGlyphBadge(
                  shape: VisualGlyphShape.circle,
                  color: Color(0xFF0284C7),
                  size: 10,
                ),
                label: 'Low (1 ring)',
              ),
              AccessibleLegendItem(
                swatch: VisualGlyphBadge(
                  shape: VisualGlyphShape.ring,
                  color: Color(0xFFFBBF24),
                  size: 11,
                ),
                label: 'Moderate (2 rings)',
              ),
              AccessibleLegendItem(
                swatch: VisualGlyphBadge(
                  shape: VisualGlyphShape.triangle,
                  color: Color(0xFFEF4444),
                  size: 10,
                ),
                label: 'High (3 rings)',
              ),
              AccessibleLegendItem(
                swatch: VisualGlyphBadge(
                  shape: VisualGlyphShape.diamond,
                  color: Color(0xFFFF007A),
                  size: 10,
                ),
                label: 'Peak',
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Interactive zone chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _buildZoneInspectChip('hallux', 'Palec (Odraz)'),
              _buildZoneInspectChip('medialBall', 'Záprstí palce'),
              _buildZoneInspectChip('lateralForefoot', 'Malíková hrana'),
              _buildZoneInspectChip('midfootArch', 'Klenba'),
              _buildZoneInspectChip('heelLateral', 'Vnější pata'),
              _buildZoneInspectChip('heelMedial', 'Vnitřní pata'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToggleChip(String label, int mode) {
    final isSelected = _footViewMode == mode;
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _footViewMode = mode);
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? _accentSky : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.black : const Color(0xFF8E8E93),
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildZoneInspectChip(String key, String label) {
    final isSelected = _selectedZoneKey == key;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() {
            _selectedZoneKey = isSelected ? null : key;
          });
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? _accentSky.withValues(alpha: 0.20)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? _accentSky
                  : Colors.white.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? _accentSky : const Color(0xFF8E8E93),
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceSymmetryCard() {
    final left = _currentMetrics.leftBalancePercent;
    final right = _currentMetrics.rightBalancePercent;
    final isSymmetric = _currentMetrics.isSymmetric;
    final statusColor = isSymmetric ? _accentGreen : _accentAmber;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.balance_rounded, color: _accentAmber, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'ROVNOVÁHA KONTAKTU (L / P)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.35),
                    width: 0.6,
                  ),
                ),
                child: Text(
                  isSymmetric ? 'SYMETRICKÝ BĚH' : 'ZVÝŠENÁ ASYMETRIE',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Horizontal Balance Gauge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'LEVÁ: ${left.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'PRAVÁ: ${right.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  Expanded(
                    flex: (left * 10).round(),
                    child: Container(color: _accentSky),
                  ),
                  Container(width: 2, color: Colors.black),
                  Expanded(
                    flex: (right * 10).round(),
                    child: Container(color: _accentPurple),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Ideální stav: 49.5% - 50.5% (Odchylka: ${_currentMetrics.asymmetryDeltaPercent.toStringAsFixed(1)}%)',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 10.5,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'BIOMECHANICKÉ METRIKY POHYBU',
          style: TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _buildMetricTile(
              label: 'KROKOVÁ KADENCE',
              value: '${_currentMetrics.cadenceSpm} SPM',
              note: _currentMetrics.cadenceSpm >= 175
                  ? 'Optimální frekvence'
                  : 'Nízká kadence',
              accent: _accentSky,
              icon: Icons.speed_rounded,
            ),
            _buildMetricTile(
              label: 'DOBA KONTAKTU (GCT)',
              value: '${_currentMetrics.groundContactTimeMs.round()} ms',
              note: _currentMetrics.gctRating,
              accent: _accentAmber,
              icon: Icons.timer_outlined,
            ),
            _buildMetricTile(
              label: 'VERTIKÁLNÍ OSCILACE',
              value: '${_currentMetrics.verticalOscillationCm} cm',
              note: _currentMetrics.verticalOscillationCm < 8.0
                  ? 'Kompaktní krok'
                  : 'Vysoký výskok',
              accent: _accentPurple,
              icon: Icons.height_rounded,
            ),
            _buildMetricTile(
              label: 'VERTIKÁLNÍ POMĚR',
              value: '${_currentMetrics.verticalRatioPercent}%',
              note: _currentMetrics.verticalRatioRating,
              accent: _accentGreen,
              icon: Icons.trending_up_rounded,
            ),
            _buildMetricTile(
              label: 'DÉLKA KROKU',
              value: '${_currentMetrics.strideLengthM} m',
              note: 'Při kadenci ${_currentMetrics.cadenceSpm} spm',
              accent: _accentSky,
              icon: Icons.straighten_rounded,
            ),
            _buildMetricTile(
              label: 'OVERSTRIDE BRŽDĚNÍ',
              value: '${_currentMetrics.overstrideBrakingIndex} / 10',
              note: _currentMetrics.overstrideBrakingIndex < 2.5
                  ? 'Bez brzdného rázu'
                  : 'Zvýšený brzdný náraz',
              accent: _currentMetrics.overstrideBrakingIndex < 2.5
                  ? _accentGreen
                  : _accentAmber,
              icon: Icons.report_problem_outlined,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String note,
    required Color accent,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              Icon(icon, color: accent, size: 16),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          Text(
            note,
            style: TextStyle(
              color: accent,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildInjuryAssessmentCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.health_and_safety_rounded,
                color: _accentGreen,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'KLINICKÝ PŘEHLED ZATÍŽENÍ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _currentMetrics.injuryRiskSummary,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCorrectiveDrillsCard() {
    final drills = _currentMetrics.correctiveDrills;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.fitness_center_rounded,
                color: _accentOrange,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'KOREKČNÍ BĚŽECKÁ CVIČENÍ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...drills.map((drill) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: _accentOrange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      drill,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
