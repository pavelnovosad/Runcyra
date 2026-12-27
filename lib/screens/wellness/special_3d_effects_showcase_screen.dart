import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../../widgets/effects/effects.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

/// Interactive showcase and testing studio for all special 3D animations and spatial effects.
class Special3DEffectsShowcaseScreen extends StatefulWidget {
  const Special3DEffectsShowcaseScreen({super.key});

  @override
  State<Special3DEffectsShowcaseScreen> createState() =>
      _Special3DEffectsShowcaseScreenState();
}

class _Special3DEffectsShowcaseScreenState
    extends State<Special3DEffectsShowcaseScreen> {
  int _selectedTabIndex = 0;

  // Spatial 3D Engine state
  Spatial3DModelType _selectedModel = Spatial3DModelType.athleticsStadium;
  bool _autoRotate = true;
  bool _showGrid = true;
  bool _showNodes = true;
  final GlobalKey<Spatial3DEngineViewState> _engineKey = GlobalKey();

  // 3D Portal state
  final ValueNotifier<double> _portalSpeedNotifier = ValueNotifier<double>(1.0);

  // 3D Hologram beam state
  Color _hologramColor = const Color(0xFF00D1FA);
  bool _hologramGlitch = false;

  // 3D Runner state
  final ValueNotifier<double> _runnerCadenceNotifier = ValueNotifier<double>(
    180.0,
  );
  bool _showGrfVector = true;

  // 3D Foot Strike state
  FootStrikeType _showcaseStrikeType = FootStrikeType.midfootStrike;
  final ValueNotifier<double> _showcasePronationNotifier =
      ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _portalSpeedNotifier.dispose();
    _runnerCadenceNotifier.dispose();
    _showcasePronationNotifier.dispose();
    super.dispose();
  }

  // 3D Trophy Showcase state
  TrophyDesign _showcaseTrophyDesign = TrophyDesign.championshipCup;
  TrophyMaterial _showcaseTrophyMaterial = TrophyMaterial.gold24K;

  // 3D Elevation Ribbon state
  int _showcaseElevationPreset = 0;

  final List<String> _tabs = [
    '3D Engine',
    '3D Runner Rig',
    '3D Podium',
    '3D Tilt Cards',
    '3D Coverflow',
    '3D Hologram',
    '3D Portal & Flips',
    '3D Foot Strike',
    '3D Trophy Room',
    '3D Elevation',
    '3D Muscle Anatomy',
    '3D Slipstream',
    '3D Start Blocks',
    '3D Stadium Track',
    '3D Cardio Matrix',
    '3D Exploded Shoe',
    '3D Jump Arc',
    '3D Implement Aero',
    '3D Hurdle Trajectory',
    '3D Relay Handover',
    '3D Pole Vault Dynamics',
    '3D Discus Vortex',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            _buildTabBar(),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 80),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: SingleChildScrollView(
                  key: ValueKey<int>(_selectedTabIndex),
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 12.0,
                  ),
                  child: _buildActiveTabContent(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back'.tr(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Color(0xFF1C1C1E),
              size: 20.0,
            ),
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 4.0),
          Container(
            padding: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0056CC), Color(0xFF6D28D9)],
              ),
              borderRadius: BorderRadius.circular(10.0),
            ),
            child: const Icon(
              Icons.view_in_ar,
              color: Colors.white,
              size: 20.0,
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 1,
                  child: Text(
                    '3D SPATIAL STUDIO'.tr(),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 16.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                Text(
                  'Hardware-accelerated 3D effects & shaders'.tr(),
                  style: const TextStyle(
                    color: Color(0xFF52525B),
                    fontSize: 11.0,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            decoration: BoxDecoration(
              color: const Color(0xFF0056CC).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6.0),
              border: Border.all(
                color: const Color(0xFF0056CC).withValues(alpha: 0.35),
              ),
            ),
            child: const Text(
              '60+ FPS',
              style: TextStyle(
                color: Color(0xFF0056CC),
                fontSize: 10.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      height: 44.0,
      margin: const EdgeInsets.symmetric(vertical: 4.0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        child: Row(
          children: List.generate(_tabs.length, (index) {
            final bool isSelected = _selectedTabIndex == index;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: ChoiceChip(
                label: Text(_tabs[index].tr()),
                selected: isSelected,
                selectedColor: const Color(0xFF0056CC).withValues(alpha: 0.14),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: isSelected
                      ? const Color(0xFF0056CC)
                      : const Color(0xFF1C1C1E),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 12.0,
                ),
                side: BorderSide(
                  color: isSelected
                      ? const Color(0xFF0056CC)
                      : Colors.black.withValues(alpha: 0.08),
                ),
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _selectedTabIndex = index;
                    });
                    HapticService.selection();
                  }
                },
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildActiveTabContent() {
    switch (_tabs[_selectedTabIndex]) {
      case '3D Engine':
        return _buildEngineTab();
      case '3D Runner Rig':
        return _buildRunnerRigTab();
      case '3D Foot Strike':
        return _buildFootStrikeTab();
      case '3D Trophy Room':
        return _buildTrophyRoomTab();
      case '3D Elevation':
        return _buildElevationTab();
      case '3D Podium':
        return _buildPodiumTab();
      case '3D Tilt Cards':
        return _buildTiltCardsTab();
      case '3D Coverflow':
        return _buildCoverflowTab();
      case '3D Hologram':
        return _buildHologramTab();
      case '3D Portal & Flips':
        return _buildPortalAndFlipsTab();
      case '3D Muscle Anatomy':
        return _buildMuscleAnatomyTab();
      case '3D Slipstream':
        return _buildSlipstreamTab();
      case '3D Start Blocks':
        return _buildStartBlocksTab();
      case '3D Stadium Track':
        return _buildStadiumTrackTab();
      case '3D Cardio Matrix':
        return _buildCardioMatrixTab();
      case '3D Exploded Shoe':
        return _buildExplodedShoeTab();
      case '3D Jump Arc':
        return _buildJumpArcTab();
      case '3D Implement Aero':
        return _buildImplementAeroTab();
      case '3D Hurdle Trajectory':
        return _buildHurdleTrajectoryTab();
      case '3D Relay Handover':
        return _buildRelayExchangeTab();
      case '3D Pole Vault Dynamics':
        return _buildPoleVaultTab();
      case '3D Discus Vortex':
        return _buildDiscusVortexTab();
      default:
        return const SizedBox();
    }
  }

  // -------------------------------------------------------------
  // TAB 1: 3D ENGINE
  // -------------------------------------------------------------
  Widget _buildEngineTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: 'Mathematical 3D Projection Engine'.tr(),
          subtitle:
              'Drag to rotate in 3D • Pinch to zoom • Real perspective math'
                  .tr(),
          child: Column(
            children: [
              // 3D Viewport
              Container(
                height: 320.0,
                decoration: BoxDecoration(
                  color: AppTheme.shellSurfaceAlt,
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(
                    color: const Color(0xFF00D1FA).withValues(alpha: 0.3),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16.0),
                  child: Spatial3DEngineView(
                    key: _engineKey,
                    modelType: _selectedModel,
                    autoRotate: _autoRotate,
                    showGrid: _showGrid,
                    showNodes: _showNodes,
                    height: 320.0,
                    primaryColor: const Color(0xFF00D1FA),
                    accentColor: const Color(0xFF10B981),
                  ),
                ),
              ),
              const SizedBox(height: 12.0),

              // Camera preset buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionButton(
                    icon: Icons.refresh,
                    label: 'Reset'.tr(),
                    onTap: () => _engineKey.currentState?.resetCamera(),
                  ),
                  _buildActionButton(
                    icon: Icons.view_in_ar,
                    label: 'Isometric'.tr(),
                    onTap: () => _engineKey.currentState?.setIsometricView(),
                  ),
                  _buildActionButton(
                    icon: Icons.vertical_align_top,
                    label: 'Top-down'.tr(),
                    onTap: () => _engineKey.currentState?.setTopView(),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),

              // Model selector chips
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                alignment: WrapAlignment.center,
                children: [
                  _buildModelChip(
                    'Stadium'.tr(),
                    Spatial3DModelType.athleticsStadium,
                  ),
                  _buildModelChip(
                    'DNA Helix'.tr(),
                    Spatial3DModelType.dnaHelix,
                  ),
                  _buildModelChip(
                    'Quantum Orb'.tr(),
                    Spatial3DModelType.quantumSphere,
                  ),
                  _buildModelChip(
                    'Particle Vortex'.tr(),
                    Spatial3DModelType.particleVortex,
                  ),
                  _buildModelChip(
                    'Wind Tunnel'.tr(),
                    Spatial3DModelType.aerodynamicWindTunnel,
                  ),
                ],
              ),
              const SizedBox(height: 12.0),

              // Feature toggles
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildToggle(
                    'Auto-spin'.tr(),
                    _autoRotate,
                    (v) => setState(() => _autoRotate = v),
                  ),
                  _buildToggle(
                    'Grid'.tr(),
                    _showGrid,
                    (v) => setState(() => _showGrid = v),
                  ),
                  _buildToggle(
                    'Nodes'.tr(),
                    _showNodes,
                    (v) => setState(() => _showNodes = v),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModelChip(String label, Spatial3DModelType type) {
    final bool isSel = _selectedModel == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSel,
      selectedColor: const Color(0xFF047857).withValues(alpha: 0.14),
      backgroundColor: AppTheme.shellSurfaceAlt,
      labelStyle: TextStyle(
        color: isSel ? const Color(0xFF047857) : AppTheme.shellText,
        fontSize: 11.0,
        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
      ),
      side: BorderSide(
        color: isSel ? const Color(0xFF047857) : AppTheme.hairline,
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedModel = type;
          });
          HapticService.light();
        }
      },
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 14.0),
      label: Text(label, style: const TextStyle(fontSize: 11.0)),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.shellSurfaceAlt,
        foregroundColor: AppTheme.shellText,
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.0),
          side: const BorderSide(color: AppTheme.hairline),
        ),
      ),
    );
  }

  Widget _buildToggle(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11.0),
        ),
        const SizedBox(width: 4.0),
        Semantics(
          label: label,
          child: Switch.adaptive(
            value: value,
            activeTrackColor: const Color(0xFF00D1FA).withValues(alpha: 0.5),
            activeThumbColor: const Color(0xFF00D1FA),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 2: 3D RUNNER RIG
  // -------------------------------------------------------------
  Widget _buildRunnerRigTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Articulated Biomechanical Runner'.tr(),
          subtitle:
              'Drag to orbit 3D camera • Scrub stride phase • Real-time GRF vectors'
                  .tr(),
          child: ValueListenableBuilder<double>(
            valueListenable: _runnerCadenceNotifier,
            builder: (context, runnerCadence, _) => Column(
              children: [
                Spatial3DRunnerRig(
                  height: 340.0,
                  cadence: runnerCadence,
                  showGrfVector: _showGrfVector,
                  primaryColor: const Color(0xFF00D1FA),
                  accentColor: const Color(0xFF10B981),
                ),
                const SizedBox(height: 12.0),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cadence: ${runnerCadence.toInt()} SPM'.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 12.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    _buildToggle(
                      'GRF Vector'.tr(),
                      _showGrfVector,
                      (v) => setState(() => _showGrfVector = v),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6.0,
                    ),
                  ),
                  child: Semantics(
                    label: 'Runner cadence',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          '${v.round()} SPM',
                      value: runnerCadence,
                      min: 140.0,
                      max: 210.0,
                      divisions: 14,
                      activeColor: const Color(0xFF00D1FA),
                      onChanged: (v) => _runnerCadenceNotifier.value = v,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D FOOT STRIKE & SHOE SOLE HEATMAP
  // -------------------------------------------------------------
  Widget _buildFootStrikeTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Shoe Sole & Strike Biomechanics'.tr(),
          subtitle:
              'Dynamic pressure heatmap • Pronation roll • Stance phase & GRF vector'
                  .tr(),
          child: ValueListenableBuilder<double>(
            valueListenable: _showcasePronationNotifier,
            builder: (context, pronationAngle, _) => Column(
              children: [
                Spatial3DFootStrikeMap(
                  height: 360.0,
                  strikeType: _showcaseStrikeType,
                  pronationAngleDeg: pronationAngle,
                  cadenceBpm: 180,
                  contactTimeMs: 208,
                  onStrikeTypeChanged: (type) {
                    setState(() => _showcaseStrikeType = type);
                  },
                ),
                const SizedBox(height: 16.0),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pronation Angle: ${pronationAngle.toStringAsFixed(1)}°'
                          .tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 12.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      pronationAngle < -3
                          ? 'Supination'.tr()
                          : pronationAngle > 3
                          ? 'Overpronation'.tr()
                          : 'Neutral'.tr(),
                      style: TextStyle(
                        color: pronationAngle.abs() <= 3
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B),
                        fontSize: 12.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Semantics(
                  label: 'Pronation angle',
                  child: Slider(
                    semanticFormatterCallback: (double v) =>
                        '${v.toStringAsFixed(1)}°',
                    value: pronationAngle,
                    min: -15.0,
                    max: 15.0,
                    divisions: 30,
                    activeColor: const Color(0xFF0055CC),
                    inactiveColor: const Color(0xFFE5E5EA),
                    onChanged: (val) => _showcasePronationNotifier.value = val,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D TROPHY & MEDAL SHOWCASE
  // -------------------------------------------------------------
  Widget _buildTrophyRoomTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Metallic Trophy & Medal Room'.tr(),
          subtitle:
              'Phong specular shading • Floor reflection • Dazzling celebration sparkles'
                  .tr(),
          child: Column(
            children: [
              Spatial3DTrophyShowcase(
                height: 420.0,
                design: _showcaseTrophyDesign,
                material: _showcaseTrophyMaterial,
                athleteName: 'PAVEL NOVOSAD',
                eventTitle: '100M DIAMOND LEAGUE',
                achievement: '9.84s (PB)',
              ),
              const SizedBox(height: 12.0),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  ...TrophyDesign.values.map((d) {
                    final isSel = _showcaseTrophyDesign == d;
                    return ChoiceChip(
                      label: Text(d.name.toUpperCase()),
                      selected: isSel,
                      onSelected: (_) =>
                          setState(() => _showcaseTrophyDesign = d),
                    );
                  }),
                  ...TrophyMaterial.values.map((m) {
                    final isSel = _showcaseTrophyMaterial == m;
                    return ChoiceChip(
                      label: Text(m.name.toUpperCase()),
                      selected: isSel,
                      onSelected: (_) =>
                          setState(() => _showcaseTrophyMaterial = m),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D ELEVATION RIBBON
  // -------------------------------------------------------------
  Widget _buildElevationTab() {
    final (title, distKm, gainM, points) = switch (_showcaseElevationPreset) {
      1 => (
        'BERLIN MARATHON (FLAT COURSE)',
        42.2,
        45.0,
        const [
          ElevationPoint(distanceKm: 0.0, elevationMeters: 38, label: 'START'),
          ElevationPoint(distanceKm: 10.0, elevationMeters: 42),
          ElevationPoint(distanceKm: 21.1, elevationMeters: 44, label: 'HALF'),
          ElevationPoint(distanceKm: 30.0, elevationMeters: 40),
          ElevationPoint(
            distanceKm: 42.2,
            elevationMeters: 39,
            label: 'FINISH',
          ),
        ],
      ),
      2 => (
        'MONT VENTOUX CLIMB',
        21.5,
        1610.0,
        const [
          ElevationPoint(
            distanceKm: 0.0,
            elevationMeters: 300,
            label: 'BEDOIN',
          ),
          ElevationPoint(distanceKm: 5.5, elevationMeters: 520),
          ElevationPoint(
            distanceKm: 10.0,
            elevationMeters: 980,
            label: 'FOREST',
          ),
          ElevationPoint(
            distanceKm: 15.2,
            elevationMeters: 1440,
            label: 'CHALET',
          ),
          ElevationPoint(
            distanceKm: 21.5,
            elevationMeters: 1910,
            label: 'SUMMIT',
          ),
        ],
      ),
      _ => ('ALPINE 10K TRAIL CHALLENGE', 10.0, 345.0, null),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Course Elevation & Terrain Ribbon'.tr(),
          subtitle:
              '3D ribbon extrusion • Grade % heat-map • Real-time runner telemetry'
                  .tr(),
          child: Column(
            children: [
              Spatial3DElevationRibbon(
                key: ValueKey('elevation_preset_$_showcaseElevationPreset'),
                height: 380.0,
                courseTitle: title,
                totalDistanceKm: distKm,
                totalGainMeters: gainM,
                points: points,
              ),
              const SizedBox(height: 12.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Alpine 10K'),
                    selected: _showcaseElevationPreset == 0,
                    onSelected: (_) =>
                        setState(() => _showcaseElevationPreset = 0),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Berlin 42K'),
                    selected: _showcaseElevationPreset == 1,
                    onSelected: (_) =>
                        setState(() => _showcaseElevationPreset = 1),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Ventoux Climb'),
                    selected: _showcaseElevationPreset == 2,
                    onSelected: (_) =>
                        setState(() => _showcaseElevationPreset = 2),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildLegendPill('Flat / Downhill', const Color(0xFF10B981)),
                  _buildLegendPill('Climb (2-5%)', const Color(0xFFF59E0B)),
                  _buildLegendPill('Steep (>6%)', const Color(0xFFEF4444)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendPill(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label.tr(),
          style: const TextStyle(color: AppTheme.shellMuted, fontSize: 10.0),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D PODIUM & CELEBRATION
  // -------------------------------------------------------------
  Widget _buildPodiumTab() {
    return Column(
      children: [
        _buildSectionCard(
          title: '3D Celebratory Winner Podium'.tr(),
          subtitle:
              'Stepped 3D isometric pedestals • Floating medals • Confetti fountain'
                  .tr(),
          child: const Spatial3DPodium(
            height: 340.0,
            first: PodiumPlace(
              rank: 1,
              athleteName: 'Jakub Miller',
              performanceTime: '10.12s • PB',
              avatarInitials: 'JM',
            ),
            second: PodiumPlace(
              rank: 2,
              athleteName: 'Lukas Steiner',
              performanceTime: '10.19s',
              avatarInitials: 'LS',
            ),
            third: PodiumPlace(
              rank: 3,
              athleteName: 'Tomas Novak',
              performanceTime: '10.24s',
              avatarInitials: 'TN',
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 4: 3D TILT CARDS & AUDIO ORB
  // -------------------------------------------------------------
  Widget _buildTiltCardsTab() {
    return Column(
      children: [
        _buildSectionCard(
          title: '3D Parallax & Holographic Card'.tr(),
          subtitle:
              'Drag or touch card to tilt in 3D • Dynamic glare & multi-depth'
                  .tr(),
          child: Center(
            child: Spatial3DTiltCard(
              width: 310.0,
              height: 200.0,
              elevation: 24.0,
              enableHolographicShine: false,
              shadowColor: const Color(0xFF00D1FA).withValues(alpha: 0.35),
              layers: [
                // Floating badge layer in depth Z: +30
                Spatial3DLayer(
                  depth: 25.0,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF5252),
                          borderRadius: BorderRadius.circular(12.0),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFFFF5252,
                              ).withValues(alpha: 0.6),
                              blurRadius: 12.0,
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt, color: Colors.white, size: 12.0),
                            SizedBox(width: 4.0),
                            Text(
                              'ELITE PRO',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Floating athlete stats in depth Z: +15
                Spatial3DLayer(
                  depth: 16.0,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(18.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: _buildMiniStat('VO2 MAX', '68.4')),
                          const SizedBox(width: 8.0),
                          Flexible(child: _buildMiniStat('LACTATE', '1.8 mM')),
                          const SizedBox(width: 8.0),
                          Flexible(child: _buildMiniStat('PACE', '3:12 /km')),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.all(18.0),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppTheme.shellSurfaceAlt,
                      AppTheme.shellSurface,
                      AppTheme.shellBackground,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44.0,
                          height: 44.0,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF00D1FA),
                              width: 2.0,
                            ),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00D1FA), Color(0xFF6366F1)],
                            ),
                          ),
                          child: const Icon(
                            Icons.directions_run_rounded,
                            color: Colors.white,
                            size: 26.0,
                          ),
                        ),
                        const SizedBox(width: 12.0),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ATHLETE PASSPORT'.tr(),
                                style: const TextStyle(
                                  color: Color(0xFF0056CC),
                                  fontSize: 13.0,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const Text(
                                'Olympic Bio-Passport ID #9921',
                                style: TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 10.0,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16.0),
        _buildSectionCard(
          title: '3D Bio-Harmonic Audio Orb'.tr(),
          subtitle:
              'Spherical harmonic surface waves reactive to cadence / audio'
                  .tr(),
          child: const Center(
            child: Spatial3DAudioOrb(
              bpm: 170.0,
              height: 200.0,
              primaryColor: Color(0xFF00D1FA),
              accentColor: Color(0xFFFF2E93),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 9.0,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.0,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 3: 3D COVERFLOW
  // -------------------------------------------------------------
  Widget _buildCoverflowTab() {
    final List<Map<String, dynamic>> items = [
      {
        'title': '400m Olympic Arena',
        'sub': 'Track Oval Geometry',
        'icon': Icons.stadium,
        'color': const Color(0xFF00D1FA),
      },
      {
        'title': 'VO2 Max Threshold',
        'sub': 'Aerobic Metabolic Flux',
        'icon': Icons.speed,
        'color': const Color(0xFF10B981),
      },
      {
        'title': 'IRMS Carbon Isotope',
        'sub': 'WADA Endogenous Delta',
        'icon': Icons.biotech,
        'color': const Color(0xFFF59E0B),
      },
      {
        'title': 'Cardiac Velocity',
        'sub': 'Aortic Pulse Wave Velocity',
        'icon': Icons.favorite,
        'color': const Color(0xFFFF5252),
      },
      {
        'title': 'Sleep Architecture',
        'sub': 'Circadian NREM Deep Stage',
        'icon': Icons.bedtime,
        'color': const Color(0xFF8B5CF6),
      },
    ];

    return Column(
      children: [
        _buildSectionCard(
          title: '3D Cylindrical Coverflow'.tr(),
          subtitle:
              'Curved perspective deck with floor reflections & magnetic snap'
                  .tr(),
          child: Spatial3DCoverflow(
            itemCount: items.length,
            itemWidth: 230.0,
            itemHeight: 280.0,
            viewportFraction: 0.62,
            itemBuilder: (context, index, isCurrent) {
              final item = items[index];
              final Color color = item['color'] as Color;

              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.35),
                      AppTheme.primaryLightGray,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(
                    color: isCurrent ? color : color.withValues(alpha: 0.3),
                    width: isCurrent ? 2.0 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: isCurrent ? 0.3 : 0.1),
                      blurRadius: isCurrent ? 20.0 : 8.0,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(item['icon'] as IconData, size: 48.0, color: color),
                    const SizedBox(height: 16.0),
                    Text(
                      item['title'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.0,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Text(
                      item['sub'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 10.0,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 4: 3D HOLOGRAM BEAM
  // -------------------------------------------------------------
  Widget _buildHologramTab() {
    return Column(
      children: [
        _buildSectionCard(
          title: 'Volumetric Holographic Beam'.tr(),
          subtitle:
              'Sci-Fi light cone projector, scanlines & levitating 3D trophy'
                  .tr(),
          child: Column(
            children: [
              Center(
                child: Hologram3DBeam(
                  beamColor: _hologramColor,
                  width: 260.0,
                  height: 310.0,
                  enableGlitch: _hologramGlitch,
                  child: Container(
                    padding: const EdgeInsets.all(22.0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: _hologramColor, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: _hologramColor.withValues(alpha: 0.6),
                          blurRadius: 24.0,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.emoji_events,
                      size: 64.0,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              // Color selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildColorDot(const Color(0xFF00D1FA)),
                  _buildColorDot(const Color(0xFF10B981)),
                  _buildColorDot(const Color(0xFFF59E0B)),
                  _buildColorDot(const Color(0xFF8B5CF6)),
                  _buildColorDot(const Color(0xFFFF5252)),
                ],
              ),
              const SizedBox(height: 8.0),
              _buildToggle(
                'Digital Glitch FX'.tr(),
                _hologramGlitch,
                (v) => setState(() => _hologramGlitch = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildColorDot(Color col) {
    final bool isSel = _hologramColor == col;
    return CyraFocusableTap(
      semanticLabel:
          'Hologram color #${col.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
      selected: isSel,
      excludeSemantics: true,
      onTap: () {
        setState(() => _hologramColor = col);
        HapticService.light();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6.0),
        width: 28.0,
        height: 28.0,
        decoration: BoxDecoration(
          color: col,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSel ? Colors.white : Colors.transparent,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(color: col.withValues(alpha: 0.5), blurRadius: 8.0),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 5: 3D PORTAL & FLIP CARDS
  // -------------------------------------------------------------
  Widget _buildPortalAndFlipsTab() {
    return Column(
      children: [
        // Hyperspace sprint tunnel
        _buildSectionCard(
          title: '3D Hyperspace Sprint Tunnel'.tr(),
          subtitle: 'Infinite perspective corridor • Velocity slider control'
              .tr(),
          child: ValueListenableBuilder<double>(
            valueListenable: _portalSpeedNotifier,
            builder: (context, portalSpeed, _) => Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16.0),
                  child: Matrix3DPortal(
                    height: 220.0,
                    speed: portalSpeed,
                    primaryColor: const Color(0xFF00D1FA),
                    accentColor: const Color(0xFFFF5252),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          'SPEED: ${(portalSpeed * 100).toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                            fontSize: 12.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8.0),
                Semantics(
                  label: 'Portal speed',
                  child: AccessibleAdaptiveSlider(
                    label: 'Portal speed',
                    semanticFormatterCallback: (double v) =>
                        v == v.roundToDouble()
                        ? '${v.round()}'
                        : v.toStringAsFixed(1),
                    value: portalSpeed,
                    min: 0.2,
                    max: 3.5,
                    divisions: 33,
                    activeColor: const Color(0xFF00D1FA),
                    onChanged: (v) => _portalSpeedNotifier.value = v,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16.0),

        // 3D Flip Card
        _buildSectionCard(
          title: 'Perspective 3D Card Flip'.tr(),
          subtitle: 'Tap to flip with true backface culling & shadow lift'.tr(),
          child: Center(
            child: SizedBox(
              width: 280.0,
              height: 150.0,
              child: FlipCard3D(
                front: _buildFlipCardSide(
                  title: 'TOUCH TO FLIP (FRONT)'.tr(),
                  sub: 'Aerobic Performance Attestation',
                  icon: Icons.touch_app,
                  color: const Color(0xFF10B981),
                ),
                back: _buildFlipCardSide(
                  title: 'VERIFIED METRICS (BACK)'.tr(),
                  sub: 'PQC Quantum Signature Validated',
                  icon: Icons.verified,
                  color: const Color(0xFF8B5CF6),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFlipCardSide({
    required String title,
    required String sub,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.5),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.10), AppTheme.shellSurfaceAlt],
        ),
      ),
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Icon(icon, color: color, size: 38.0),
          const SizedBox(width: 14.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.0,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  sub,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D MUSCLE ANATOMY & FATIGUE
  // -------------------------------------------------------------
  Widget _buildMuscleAnatomyTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Muscular Stress & Recovery Hologram'.tr(),
          subtitle:
              'Thermal fatigue load • Anterior / Posterior view • Tap to inspect DOMS'
                  .tr(),
          child: const Spatial3DMuscleAnatomy(height: 400.0),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D SLIPSTREAM & AERODYNAMIC TUNNEL
  // -------------------------------------------------------------
  Widget _buildSlipstreamTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Aerodynamic Wind Tunnel & Slipstream'.tr(),
          subtitle:
              '3D streamlines • Boundary layer deflection • Drafting pocket savings'
                  .tr(),
          child: const Spatial3DSlipstreamTunnel(height: 390.0),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB: 3D START BLOCKS & REACTION TIME
  // -------------------------------------------------------------
  Widget _buildStartBlocksTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Olympic Sprint Blocks & Launch Rig'.tr(),
          subtitle:
              'Pedal angle adjustment • Load cell sensors • Test reaction launch'
                  .tr(),
          child: const Spatial3DStartBlockRig(height: 390.0),
        ),
      ],
    );
  }

  Widget _buildStadiumTrackTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Olympic Stadium & Lane Tactics Radar'.tr(),
          subtitle:
              '8 concentric lanes • Centrifugal curve physics • Floodlight arena'
                  .tr(),
          child: const Spatial3DStadiumTrack(height: 390.0),
        ),
      ],
    );
  }

  Widget _buildCardioMatrixTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Beating Heart Chamber & Cardiac Matrix'.tr(),
          subtitle:
              'Systolic deformation • 5 Training Zones • ATP mitochondrial swarm'
                  .tr(),
          child: const Spatial3DCardioMatrix(height: 390.0),
        ),
      ],
    );
  }

  Widget _buildExplodedShoeTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Exploded Sprint Spike & Carbon Flyplate'.tr(),
          subtitle:
              'Vertical layer teardown • Bending rigidity flex • Ceramic spike matrix'
                  .tr(),
          child: const Spatial3DExplodedShoe(height: 400.0),
        ),
      ],
    );
  }

  Widget _buildJumpArcTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Parabolic Flight Arc & Bar Clearance'.tr(),
          subtitle:
              'Kinematic ballistic trajectory • High Jump & Pole Vault • Energy transfer'
                  .tr(),
          child: const Spatial3DJumpTrajectory(height: 390.0),
        ),
      ],
    );
  }

  Widget _buildImplementAeroTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Implement Aerodynamics & Wind Tunnel'.tr(),
          subtitle:
              'Javelin, Discus & Shot Put • Streamline Flow • Lift & Drag Vectors • TR 38 Physics'
                  .tr(),
          child: const Spatial3DJavelinAero(height: 420.0),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 19: 3D HURDLE TRAJECTORY
  // -------------------------------------------------------------
  Widget _buildHurdleTrajectoryTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Hurdle Clearance Kinematics'.tr(),
          subtitle:
              'Official World Athletics 110mH/100mH/400mH bar clearance, CoM trajectory & split limbs'
                  .tr(),
          child: const Spatial3DHurdleKinematics(height: 420.0),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 20: 3D RELAY HANDOVER
  // -------------------------------------------------------------
  Widget _buildRelayExchangeTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Relay Exchange Zone & Handover'.tr(),
          subtitle:
              'World Athletics 30m zone, blind pass reach, check-mark kinematics & pass legality'
                  .tr(),
          child: const Spatial3DRelayExchange(height: 420.0),
        ),
      ],
    );
  }

  Widget _buildPoleVaultTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Pole Vault Kinematics & Strain'.tr(),
          subtitle:
              'Energy conversion, flexible fiberglass deformation heatmap, C-rockback & bar clearance'
                  .tr(),
          child: const Spatial3DPoleVaultMechanics(height: 420.0),
        ),
      ],
    );
  }

  Widget _buildDiscusVortexTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionCard(
          title: '3D Discus Throw & Rotational Vortex'.tr(),
          subtitle:
              'World Athletics 2.5m circle, safety netting cage, 34.92° sector & gyroscopic spin wake'
                  .tr(),
          child: const Spatial3DDiscusThrowVortex(height: 420.0),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(color: AppTheme.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16.0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 15.0,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2.0),
          Text(
            subtitle,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 11.0),
          ),
          const SizedBox(height: 14.0),
          child,
        ],
      ),
    );
  }
}
