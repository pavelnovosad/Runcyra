import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';

/// Represents a biomechanical footwear model
class FootwearModel {
  final String id;
  final String name;
  final String description;
  final double stiffnessMultiplier;
  final double energyEfficiency; // 0.0 to 1.0 (rebound return coefficient)
  final String benefitSummary;
  final Color accentColor;

  const FootwearModel({
    required this.id,
    required this.name,
    required this.description,
    required this.stiffnessMultiplier,
    required this.energyEfficiency,
    required this.benefitSummary,
    required this.accentColor,
  });
}

/// Represents a running surface model
class SurfaceModel {
  final String id;
  final String name;
  final String description;
  final double stiffnessMultiplier;
  final double absorptionCoeff; // energy loss factor
  final String benefitSummary;
  final IconData icon;

  const SurfaceModel({
    required this.id,
    required this.name,
    required this.description,
    required this.stiffnessMultiplier,
    required this.absorptionCoeff,
    required this.benefitSummary,
    required this.icon,
  });
}

/// Represents a reactive plyometric training drill
class PlyoDrill {
  final String id;
  final String name;
  final String description;
  final String physiologicalFocus;
  final String intensity;
  final String runningBenefit;

  const PlyoDrill({
    required this.id,
    required this.name,
    required this.description,
    required this.physiologicalFocus,
    required this.intensity,
    required this.runningBenefit,
  });
}

class LegStiffnessOptimizerScreen extends StatefulWidget {
  const LegStiffnessOptimizerScreen({super.key});

  @override
  State<LegStiffnessOptimizerScreen> createState() =>
      _LegStiffnessOptimizerScreenState();
}

class _LegStiffnessOptimizerScreenState
    extends State<LegStiffnessOptimizerScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Pre-defined Footwear
  static const List<FootwearModel> _footwear = [
    FootwearModel(
      id: 'Carbon',
      name: 'Carbon Super-Shoe',
      description:
          'Závodní obuv s tuhým karbonovým plátem a reaktivní PEBA pěnou. Maximalizuje návratnost energie a zkracuje kontakt se zemí.',
      stiffnessMultiplier: 1.25,
      energyEfficiency: 0.52,
      benefitSummary: 'Tuhost odrazu +25%, Úspora kyslíku ~4%',
      accentColor: Color(0xFFB91C1C),
    ),
    FootwearModel(
      id: 'Cushion',
      name: 'Cushioned Daily Trainer',
      description:
          'Klasická tréninková bota s vysokým tlumením. Chrání klouby před nárazy, avšak pohlcuje část elastického odrazu.',
      stiffnessMultiplier: 0.90,
      energyEfficiency: 0.38,
      benefitSummary: 'Absorbce nárazů, Pomalá mechanická odezva',
      accentColor: Color(0xFF0056CC),
    ),
    FootwearModel(
      id: 'Barefoot',
      name: 'Barefoot / Minimalist',
      description:
          'Téměř nulové tlumení. Nutí svaly lýtka a plosku nohy k aktivnímu předpětí. Buduje silné přirozené šlachy.',
      stiffnessMultiplier: 1.00,
      energyEfficiency: 0.45,
      benefitSummary: 'Aktivní svalové předpětí, Zvýšené nároky na lýtka',
      accentColor: Color(0xFF6D28D9),
    ),
  ];

  // Pre-defined Surfaces
  static const List<SurfaceModel> _surfaces = [
    SurfaceModel(
      id: 'Tartan',
      name: 'Tartanová Dráha',
      description:
          'Profesionální atletický povrch s optimální pružností, který spolupracuje s nohou a vrací odrazovou sílu.',
      stiffnessMultiplier: 1.15,
      absorptionCoeff: 0.05,
      benefitSummary: 'Rychlá a stabilní opora, Perfektní reaktivita',
      icon: Icons.directions_run_rounded,
    ),
    SurfaceModel(
      id: 'Asphalt',
      name: 'Asfalt & Silnice',
      description:
          'Zcela nepružný povrch. Veškerá práce tlumení a odrazu leží čistě na svalově-šlachovém aparátu a obuvi.',
      stiffnessMultiplier: 1.00,
      absorptionCoeff: 0.00,
      benefitSummary: 'Maximální nárazové zatížení kloubů',
      icon: Icons.add_road_rounded,
    ),
    SurfaceModel(
      id: 'Forest',
      name: 'Lesní Cesta / Trail',
      description:
          'Měkká hlína a jehličí přirozeně tlumí nárazy. Ideální pro objemový trénink k ochraně pohybového aparátu.',
      stiffnessMultiplier: 0.85,
      absorptionCoeff: 0.20,
      benefitSummary: 'Nižší svalový stres, Pomalejší odraz',
      icon: Icons.forest_rounded,
    ),
    SurfaceModel(
      id: 'Sand',
      name: 'Hluboký Písek',
      description:
          'Extrémní rozptyl kinetické energie. Svaly musí pracovat na maximum, elastická energie šlach je pohlcena.',
      stiffnessMultiplier: 0.35,
      absorptionCoeff: 0.80,
      benefitSummary: 'Intenzivní svalová aktivace, Nulový recoil',
      icon: Icons.beach_access_rounded,
    ),
  ];

  // Pre-defined Plyometric Drills
  static const List<PlyoDrill> _plyoDrills = [
    PlyoDrill(
      id: 'ankle_bounding',
      name: 'Kotníkové Poskoky (Ankle Bounding)',
      description:
          'Krátké reaktivní poskoky s minimálním ohybem v koleni. Veškerá rotace a odraz vychází z hlezenního kloubu a lýtka.',
      physiologicalFocus: 'Tuhost Achillovy šlachy, předpětí lýtkového svalu',
      intensity: 'Střední',
      runningBenefit: 'Zkracuje GCT na minimum, zvyšuje Leg Stiffness',
    ),
    PlyoDrill(
      id: 'depth_jumps',
      name: 'Hloubkové Výskoky (Depth Jumps)',
      description:
          'Krok z vyvýšené bedny (30-45cm) na zem a okamžitý reaktivní výskok nahoru s cílem strávit na zemi co nejméně času.',
      physiologicalFocus:
          'Mitochondriální nábor vláken typu II, neuromuskulární kooperace',
      intensity: 'Vysoká',
      runningBenefit: 'Maximalizuje index reaktivní síly (RSI) a tuhost nohy',
    ),
    PlyoDrill(
      id: 'soleus_holds',
      name: 'Izometrie na Lýtko (Soleus Holds)',
      description:
          'Výpon na špičce s pokrčeným kolenem (např. o stěnu) pod zátěží. Držení izometrické polohy po dobu 30-45 sekund.',
      physiologicalFocus:
          'Síla hlubokého lýtkového svalu (m. soleus), stabilita klenby',
      intensity: 'Nízká',
      runningBenefit: 'Zpevňuje odrazovou základnu chodidla, prevence achilody',
    ),
  ];

  // Sliders and active values
  double _cadence = 180.0; // steps per minute (SPM)
  double _gctMs = 220.0; // Ground Contact Time (ms)
  double _bodyMass = 75.0; // kg

  late FootwearModel _selectedFootwear;
  late SurfaceModel _selectedSurface;

  // Animation controller for stride loop
  late AnimationController _strideController;
  // Kinetic energy particles emission list
  final List<_KineticParticle> _particles = [];
  final math.Random _random = math.Random();

  // Biomechanical calculated outputs
  double _fMax = 0.0;
  double _deltaY = 0.0;
  double _kLeg = 0.0;
  double _energyJoules = 0.0;
  double _wattsSaved = 0.0;
  double _rsi = 0.0;

  // Custom Colors matching premium cyber-medical dark theme
  static const Color _neonPink = Color(0xFFB91C1C);
  static const Color _neonCyan = Color(0xFF0056CC);
  static const Color _neonPurple = Color(0xFF6D28D9);
  static const Color _cardBg = AppTheme.shellSurface;
  static const Color _textWhite = AppTheme.shellText;
  static const Color _textMuted = AppTheme.shellMuted;
  final bool _isPaused = false;
  final ValueNotifier<int> _metricsTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedFootwear = _footwear.first;
    _selectedSurface = _surfaces.first;

    // Standard 60 FPS animation loop driving CustomPainters
    _strideController =
        AnimationController(
          vsync: this,
          duration: Duration(milliseconds: (60000 / _cadence).round()),
        )..addListener(() {
          _updateParticles();
          _checkAndTriggerTakeoffParticles();
        });

    _computeBiomechanics();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_isPaused &&
          !AppMotion.reduced(context) &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          !_strideController.isAnimating) {
        _strideController.repeat();
      }
    } else if (_strideController.isAnimating) {
      _strideController.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isPaused ||
        AppMotion.reduced(context) ||
        ModalRoute.of(context)?.isCurrent == false) {
      _strideController.stop();
    } else if (!_strideController.isAnimating) {
      _strideController.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _strideController.dispose();
    _metricsTick.dispose();
    super.dispose();
  }

  // Recalculates Morin's spring-mass biomechanics without calling setState.
  void _computeBiomechanics() {
    final double mass = _bodyMass;
    final double g = 9.81;
    final double spm = _cadence;
    final double gct = _gctMs / 1000.0;

    // Duration of a single step
    final double tStep = 60.0 / spm;

    // Flight time (s)
    double tFlight = tStep - gct;
    if (tFlight < 0.01) {
      tFlight = 0.01; // Avoid negative/zero bounds
    }
    // Peak vertical ground reaction force (N)
    // Fmax = m * g * (pi / 2) * (tFlight / tGct + 1)
    double fMax = mass * g * (math.pi / 2.0) * (tFlight / gct + 1.0);
    _fMax = fMax;

    // Vertical displacement of Center of Mass (m)
    // Delta y = - (fMax * tGct^2) / (pi^2 * mass) + g * tGct^2 / 8
    double dy =
        -(fMax * gct * gct) / (math.pi * math.pi * mass) +
        (g * gct * gct) / 8.0;
    dy = dy.abs(); // Vertical compression displacement
    _deltaY = dy;

    // Leg Stiffness k_leg (kN/m)
    double kLeg = fMax / (dy * 1000.0);
    if (kLeg.isNaN || kLeg.isInfinite || kLeg < 2.0) {
      kLeg = 2.0;
    } else if (kLeg > 45.0) {
      kLeg = 45.0;
    }
    _kLeg = kLeg;

    // Apply shoe and surface stiffness modifiers
    double effectiveK =
        kLeg *
        _selectedFootwear.stiffnessMultiplier *
        _selectedSurface.stiffnessMultiplier;
    if (effectiveK.isNaN || effectiveK.isInfinite || effectiveK < 1.0) {
      effectiveK = 1.0;
    }

    // Stored Elastic Recoil Energy (Joules per stride)
    // E = 0.5 * kLeg * dy^2
    _energyJoules = 0.5 * (effectiveK * 1000.0) * dy * dy;

    // Metabolic Watts Saved
    final double fStride = spm / 120.0; // Stride frequency (left + right steps)
    final double efficiency =
        _selectedFootwear.energyEfficiency *
        (1.0 - _selectedSurface.absorptionCoeff);
    _wattsSaved = _energyJoules * fStride * efficiency;

    // Reactive Strength Index
    _rsi = tFlight / gct;
  }

  void _recalculateBiomechanics() {
    setState(_computeBiomechanics);
  }

  // Visual kinetic particle updates
  void _updateParticles() {
    for (int i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.x += p.vx;
      p.y += p.vy;
      p.vy += 0.15; // subtle gravity pulls recoil sparks down
      p.life -= 0.035; // fade out over time
      if (p.life <= 0) {
        _particles.removeAt(i);
      }
    }
  }

  // Launches particle burst when foot leaves the ground
  double _lastVal = 0.0;
  void _checkAndTriggerTakeoffParticles() {
    final double curVal = _strideController.value;
    final double dutyFactor = (_gctMs / 1000.0) / (60.0 / _cadence);

    // Stagger transition around takeoff point
    if (_lastVal < dutyFactor && curVal >= dutyFactor) {
      // Launch 25 glowing kinetic neon sparks
      final Color sparkColor = _selectedFootwear.accentColor;
      for (int i = 0; i < 20; i++) {
        final double angle = -math.pi / 2 + (_random.nextDouble() - 0.5) * 1.2;
        final double speed = 3.0 + _random.nextDouble() * 5.0;
        _particles.add(
          _KineticParticle(
            x: 100.0, // center on foot touchdown contact point
            y: 190.0,
            vx: math.cos(angle) * speed,
            vy: math.sin(angle) * speed,
            color: sparkColor,
            life: 0.6 + _random.nextDouble() * 0.4,
            size: 2.0 + _random.nextDouble() * 3.0,
          ),
        );
      }
      // Avoid firing continuous 2.5–3.5 Hz haptics on every animation stride cycle.
    }
    _lastVal = curVal;
  }

  // Logs reactive workout and awards XP
  void _logPlyoWorkout(PlyoDrill drill) {
    HapticService.heavy();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.shellSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: AppTheme.shellBorder),
          ),
          title: Row(
            children: const [
              Icon(Icons.bolt_rounded, color: _neonPink, size: 28),
              SizedBox(width: 8),
              Text(
                'ODRAZOVÝ TRÉNINK ZAPSANÝ',
                style: TextStyle(
                  color: _textWhite,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Úspěšně jste dokončili a zapsali cvičení:',
                style: const TextStyle(color: _textMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                drill.name,
                style: const TextStyle(
                  color: _textWhite,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                drill.description,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
              const Divider(color: AppTheme.shellBorder, height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ODKAZ NA REGENERACI'.tr(),
                    style: TextStyle(color: _textMuted, fontSize: 10),
                  ),
                  Text(
                    '+150 XP (Agility & Strength)'.tr(),
                    style: const TextStyle(
                      color: _neonCyan,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'SKVĚLÉ',
                style: TextStyle(color: _neonCyan, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Custom premium app bar
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Back'.tr(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: _textWhite,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'STRIDE RECOIL & STIFFNESS'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Insights'.tr(),
                    icon: const Icon(
                      Icons.psychology_alt_rounded,
                      color: _textWhite,
                      size: 22,
                    ),
                    onPressed: () {
                      // Open informational bottom sheet
                    },
                  ),
                ],
              ),
            ),

            // Scrollable cockpit content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SimulatedLabBanner(),
                    const SizedBox(height: 12),
                    // 2. Twin Interactive Painters: Stride Spring and EMG
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left side: Stride kinetic Spring painter
                        Expanded(flex: 5, child: _buildSpringMassCard()),
                        const SizedBox(width: 12),
                        // Right side: Real-time EMG wave painter
                        Expanded(flex: 5, child: _buildEmgCard()),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3. Mathematical Numerical Telemetry Dashboard
                    _buildBiomechanicalStatsGrid(),
                    const SizedBox(height: 16),

                    // 4. Footwear & Surface Coupling Selectors
                    _buildFootwearSelector(),
                    const SizedBox(height: 12),
                    _buildSurfaceSelector(),
                    const SizedBox(height: 16),

                    // 5. Biomechanical Tuning Sliders
                    _buildSlidersCard(),
                    const SizedBox(height: 16),

                    // 6. Gamified Reactive Plyometric Drills
                    _buildPlyoDrillsDeck(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Spring-mass visualization card
  Widget _buildSpringMassCard() {
    final double dutyFactor = (_gctMs / 1000.0) / (60.0 / _cadence);
    return Container(
      height: 240,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _strideController,
              builder: (context, child) {
                return RepaintBoundary(
                  child: Semantics(
                    image: true,
                    label:
                        'Leg spring stiffness simulation, duty factor ${(dutyFactor * 100).round()}%',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _LegSpringPainter(
                          animationVal: _strideController.value,
                          dutyFactor: dutyFactor,
                          deltaY: _deltaY,
                          particles: _particles,
                          accentColor: _selectedFootwear.accentColor,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white10),
              ),
              child: const Text(
                'PRUŽINOVÝ MODEL',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // EMG muscular firing waves card
  Widget _buildEmgCard() {
    return Container(
      height: 240,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _strideController,
              builder: (context, child) {
                return RepaintBoundary(
                  child: Semantics(
                    image: true,
                    label: 'Muscle EMG activation waveforms chart',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _MuscleEmgPainter(
                          animationVal: _strideController.value,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white10),
              ),
              child: const Text(
                'AKTIVITA SVALŮ',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Grid displaying live calculated biomechanical numbers
  Widget _buildBiomechanicalStatsGrid() {
    // Determine colors based on thresholds
    final Color stiffnessColor = _kLeg > 14.0
        ? _neonPink
        : (_kLeg > 8.0 ? _neonCyan : Colors.orangeAccent);
    final Color recoilColor = _energyJoules > 12.0 ? _neonPink : _neonCyan;
    final Color rsiColor = _rsi > 1.2
        ? _neonPink
        : (_rsi > 0.8 ? _neonCyan : Colors.orangeAccent);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'BIOMECHANICKÉ METRIKY',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _neonCyan.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _neonCyan.withValues(alpha: 0.2)),
                ),
                child: Text(
                  'ÚSPORA: ${_wattsSaved.toStringAsFixed(1)} W',
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: AppTheme.shellBorder, height: 20),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.7,
            children: [
              _buildMiniMetric(
                'LEGS STIFFNESS',
                '${_kLeg.toStringAsFixed(1)} kN/m',
                'Tuhost svalové pružiny',
                stiffnessColor,
              ),
              _buildMiniMetric(
                'ELASTICKÁ ENERGIE',
                '${_energyJoules.toStringAsFixed(1)} J',
                'Akumulovaný recoil',
                recoilColor,
              ),
              _buildMiniMetric(
                'REAKTIVNÍ INDEX (RSI)',
                _rsi.toStringAsFixed(2),
                'Poměr letu a kontaktu',
                rsiColor,
              ),
              _buildMiniMetric(
                'SÍLA DOPADU',
                '${(_fMax / 9.81 / _bodyMass).toStringAsFixed(1)} G',
                'Maximální reakční síla',
                _textWhite,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: _textMuted, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Zkrácením kontaktu se zemí (GCT) a udržením vysoké kadence se zvyšuje tuhost odrazu, což vám ušetří metabolický výkon a vrací více kinetické energie ze šlach.',
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 10,
                      height: 1.35,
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

  Widget _buildMiniMetric(
    String label,
    String value,
    String subtitle,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: _textMuted, fontSize: 8),
          ),
        ],
      ),
    );
  }

  // Dropdown card for footwear selector
  Widget _buildFootwearSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VOLBA BĚŽECKÉ OBUVI:',
            style: TextStyle(
              color: _neonPink,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          DropdownButtonHideUnderline(
            child: Semantics(
              label: 'Volba běžecké obuvi',
              child: DropdownButton<FootwearModel>(
                dropdownColor: AppTheme.shellSurface,
                value: _selectedFootwear,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _neonPink,
                ),
                isExpanded: true,
                items: _footwear.map((shoe) {
                  return DropdownMenuItem<FootwearModel>(
                    value: shoe,
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: shoe.accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          shoe.name,
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedFootwear = val;
                      _recalculateBiomechanics();
                    });
                    HapticService.selection();
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _selectedFootwear.description,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'FYZIKÁLNÍ MODIFIKACE: ${_selectedFootwear.benefitSummary}',
            style: TextStyle(
              color: _selectedFootwear.accentColor,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Dropdown card for running surface selector
  Widget _buildSurfaceSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VOLBA TRÉNINKOVÉHO POVRCHU:',
            style: TextStyle(
              color: _neonPurple,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          DropdownButtonHideUnderline(
            child: Semantics(
              label: 'Volba tréninkového povrchu',
              child: DropdownButton<SurfaceModel>(
                dropdownColor: AppTheme.shellSurface,
                value: _selectedSurface,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _neonPurple,
                ),
                isExpanded: true,
                items: _surfaces.map((surf) {
                  return DropdownMenuItem<SurfaceModel>(
                    value: surf,
                    child: Row(
                      children: [
                        Icon(surf.icon, color: _neonPurple, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          surf.name,
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedSurface = val;
                      _recalculateBiomechanics();
                    });
                    HapticService.selection();
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _selectedSurface.description,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ODRAZOVÁ KOOPERACE: ${_selectedSurface.benefitSummary}',
            style: const TextStyle(
              color: _neonPurple,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Sliders panel card for manual kinetic tuning
  Widget _buildSlidersCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'BIOMECHANICKÉ LADĚNÍ PARAMETRŮ BĚHU',
            style: TextStyle(
              color: _textWhite,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 16),

          // 1. Cadence (SPM)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'KADENCE KROKŮ',
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
              Text(
                '${_cadence.round()} SPM',
                style: const TextStyle(
                  color: _neonCyan,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _neonCyan,
              thumbColor: _neonCyan,
              inactiveTrackColor: AppTheme.shellSurfaceAlt,
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: _metricsTick,
              builder: (context, _, _) => Semantics(
                label: 'Running cadence',
                child: Slider(
                  semanticFormatterCallback: (double v) => '${v.round()} SPM',
                  value: _cadence,
                  min: 150.0,
                  max: 210.0,
                  onChanged: (val) {
                    _cadence = val;
                    _computeBiomechanics();
                    _metricsTick.value++;
                  },
                  onChangeEnd: (val) {
                    _strideController.duration = Duration(
                      milliseconds: (60000 / _cadence).round(),
                    );
                    if (!_isPaused &&
                        !_strideController.isAnimating &&
                        !AppMotion.reduced(context)) {
                      _strideController.repeat();
                    }
                    setState(() {});
                  },
                ),
              ),
            ),
          ),

          // 2. Ground Contact Time (ms)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'DOBA KONTAKTU SE ZEMÍ (GCT)',
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
              Text(
                '${_gctMs.round()} ms',
                style: const TextStyle(
                  color: _neonPink,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _neonPink,
              thumbColor: _neonPink,
              inactiveTrackColor: AppTheme.shellSurfaceAlt,
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: _metricsTick,
              builder: (context, _, _) => Semantics(
                label: 'Ground contact time',
                child: Slider(
                  semanticFormatterCallback: (double v) => '${v.round()} ms',
                  value: _gctMs,
                  min: 140.0,
                  max: 300.0,
                  onChanged: (val) {
                    _gctMs = val;
                    _computeBiomechanics();
                    _metricsTick.value++;
                  },
                  onChangeEnd: (_) => setState(() {}),
                ),
              ),
            ),
          ),

          // 3. Body Weight (kg)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'HMOTNOST BĚŽCE',
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
              Text(
                UnitPreferencesService.instance.formatWeight(
                  _bodyMass,
                  decimals: 0,
                ),
                style: const TextStyle(
                  color: _neonPurple,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _neonPurple,
              thumbColor: _neonPurple,
              inactiveTrackColor: AppTheme.shellSurfaceAlt,
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: _metricsTick,
              builder: (context, _, _) => Semantics(
                label: 'Body mass',
                child: Slider(
                  semanticFormatterCallback: (double v) => v.toStringAsFixed(1),
                  value: _bodyMass,
                  min: 50.0,
                  max: 110.0,
                  onChanged: (val) {
                    _bodyMass = val;
                    _computeBiomechanics();
                    _metricsTick.value++;
                  },
                  onChangeEnd: (_) => setState(() {}),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // List of reactive plyometric drills
  Widget _buildPlyoDrillsDeck() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PLYOMETRICKÉ ZPEVŇOVACÍ DRILLY',
                style: TextStyle(
                  color: _textWhite,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                Icons.fitness_center_rounded,
                color: _selectedFootwear.accentColor,
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Zapsáním splněného cvičení podpoříte leg stiffness a získáte RPG XP pro svou postavu.',
            style: TextStyle(color: _textMuted, fontSize: 10),
          ),
          const SizedBox(height: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _plyoDrills.length,
            separatorBuilder: (context, idx) =>
                const Divider(color: AppTheme.shellBorder, height: 24),
            itemBuilder: (context, idx) {
              final drill = _plyoDrills[idx];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        drill.name,
                        style: const TextStyle(
                          color: _textWhite,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedFootwear.accentColor.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          drill.intensity.toUpperCase(),
                          style: TextStyle(
                            color: _selectedFootwear.accentColor,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    drill.description,
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'PŘÍNOS: ${drill.runningBenefit}',
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () => _logPlyoWorkout(drill),
                    icon: Icon(
                      Icons.check_circle_outline,
                      color: _selectedFootwear.accentColor,
                      size: 16,
                    ),
                    label: const Text(
                      'ZAPISAT DRILL A ZÍSKAT +150 XP',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.shellBackground,
                      elevation: 0,
                      side: BorderSide(
                        color: _selectedFootwear.accentColor.withValues(
                          alpha: 0.45,
                        ),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size(double.infinity, 36),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Simple kinetic recoil particle representation
class _KineticParticle {
  double x;
  double y;
  double vx;
  double vy;
  Color color;
  double life;
  double size;

  _KineticParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.life,
    required this.size,
  });
}

/// CustomPainter rendering a 2D line-mass spring model at 60 FPS
class _LegSpringPainter extends CustomPainter {
  final double animationVal;
  final double dutyFactor;
  final double deltaY;
  final List<_KineticParticle> particles;
  final Color accentColor;

  _LegSpringPainter({
    required this.animationVal,
    required this.dutyFactor,
    required this.deltaY,
    required this.particles,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw glowing grid deck surface
    final Paint gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.0;

    // Draw ground level at y = 190.0
    final double groundY = 190.0;
    canvas.drawLine(Offset(0, groundY), Offset(size.width, groundY), gridPaint);
    for (double x = 10.0; x < size.width; x += 25.0) {
      canvas.drawLine(
        Offset(x, groundY),
        Offset(x - 20, size.height),
        gridPaint,
      );
    }

    // Determine biomechanical stance/flight parameters
    final bool isStance = animationVal < dutyFactor;

    // Draw active kinetic particles
    for (final p in particles) {
      final Paint pPaint = Paint()
        ..color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(p.x + size.width / 2.0 - 100.0, p.y),
        p.size,
        pPaint,
      );
    }

    // Spring center position calculations
    final double centerX = size.width / 2.0;
    double hipY = 50.0;
    double footY = groundY;
    double compressionOffset = 0.0;

    if (isStance) {
      // Stance phase relative factor (0.0 to 1.0)
      final double stanceProgress = animationVal / dutyFactor;
      // Straction/compression amplitude (bell shape over stance time)
      compressionOffset = deltaY * 130.0 * math.sin(stanceProgress * math.pi);
      // Compression caps at maximum displacement bounds
      if (compressionOffset > 80.0) {
        compressionOffset = 80.0;
      }

      hipY = 50.0 + compressionOffset;
      footY = groundY; // foot is planted on the ground
    } else {
      // Flight phase relative factor (0.0 to 1.0)
      final double flightProgress =
          (animationVal - dutyFactor) / (1.0 - dutyFactor);
      // Foot flies in parabola
      footY = groundY - 45.0 * math.sin(flightProgress * math.pi);
      hipY = 50.0; // hip levels off in the air
    }

    // 2. Draw stored energy aura field around spring
    if (isStance && compressionOffset > 5.0) {
      final double forceRatio = compressionOffset / 80.0;
      final Paint glowPaint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                accentColor.withValues(alpha: 0.35 * forceRatio),
                accentColor.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(centerX, (hipY + footY) / 2),
                radius: 60.0,
              ),
            )
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(centerX, (hipY + footY) / 2), 60.0, glowPaint);
    }

    // 3. Draw Hip joint pivot (glowing dot)
    final Paint hipPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final Paint hipGlow = Paint()..color = accentColor.withValues(alpha: 0.22);

    canvas.drawCircle(Offset(centerX, hipY), 15.0, hipGlow);
    hipGlow.color = accentColor.withValues(alpha: 0.40);
    canvas.drawCircle(Offset(centerX, hipY), 10.0, hipGlow);
    canvas.drawCircle(Offset(centerX, hipY), 6.0, hipPaint);

    // 4. Draw spring helical coils (zigzag line)
    final int coils = 9;
    final double springTop = hipY + 12.0;
    final double springBottom = footY - 8.0;
    final double springHeight = springBottom - springTop;

    final Path springPath = Path();
    springPath.moveTo(centerX, springTop);

    for (int i = 0; i <= coils; i++) {
      final double progress = i / coils;
      final double y = springTop + springHeight * progress;
      double x = centerX;
      if (i > 0 && i < coils) {
        x = centerX + (i.isOdd ? -15.0 : 15.0);
      }
      springPath.lineTo(x, y);
    }
    springPath.lineTo(centerX, springBottom);

    final Paint springLine = Paint()
      ..color = isStance ? accentColor : Colors.white60
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint springGlow = Paint()
      ..color = isStance ? accentColor.withValues(alpha: 0.22) : Colors.white12
      ..strokeWidth = 9.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(springPath, springGlow);
    canvas.drawPath(springPath, springLine);

    // 5. Draw foot (planted or airborne)
    final Paint footPaint = Paint()
      ..color = isStance ? accentColor : Colors.white70
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final double footBackX = centerX - 18.0;
    final double footFrontX = centerX + 18.0;
    canvas.drawLine(
      Offset(footBackX, footY),
      Offset(footFrontX, footY),
      footPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _LegSpringPainter oldDelegate) {
    return oldDelegate.animationVal != animationVal ||
        oldDelegate.dutyFactor != dutyFactor ||
        oldDelegate.deltaY != deltaY ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.particles.length != particles.length;
  }
}

/// CustomPainter rendering 4 EMG muscle firing channels at 60 FPS
class _MuscleEmgPainter extends CustomPainter {
  final double animationVal;

  _MuscleEmgPainter({required this.animationVal});

  static final Paint _gridLinePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.04)
    ..strokeWidth = 1.0;

  static final Paint _waveLinePaint = Paint()..style = PaintingStyle.stroke;
  static final Paint _waveGlowPaint = Paint()
    ..strokeWidth = 4.5
    ..style = PaintingStyle.stroke;

  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  static TextPainter _cachedText(
    String key,
    String text,
    Color color,
    double size,
    FontWeight weight,
    double letterSpacing,
  ) {
    return _labelCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: size,
            fontWeight: weight,
            letterSpacing: letterSpacing,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double channelHeight = size.height / 4.0;

    // Draw 4 grids
    for (int i = 1; i < 4; i++) {
      final double y = channelHeight * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _gridLinePaint);
    }

    // Firing phases definition
    // 0: Gluteus (fires early stance around animationVal 0.0 to 0.25)
    // 1: Quadriceps (fires mid stance around animationVal 0.15 to 0.45)
    // 2: Hamstrings (fires late swing / flight transition 0.70 to 1.0)
    // 3: Calves / Achilles (fires propulsion late stance 0.35 to 0.60)
    _drawEmgChannel(
      canvas,
      size,
      0,
      'GLUTEUS',
      const Color(0xFFFFCC00),
      0.0,
      0.25,
    );
    _drawEmgChannel(
      canvas,
      size,
      1,
      'QUADRICEPS',
      const Color(0xFF5AC8FA),
      0.15,
      0.45,
    );
    _drawEmgChannel(
      canvas,
      size,
      2,
      'HAMSTRINGS',
      const Color(0xFFBD00FF),
      0.70,
      1.00,
    );
    _drawEmgChannel(
      canvas,
      size,
      3,
      'CALVES (ACHILLES)',
      const Color(0xFFFF007F),
      0.35,
      0.60,
    );
  }

  void _drawEmgChannel(
    Canvas canvas,
    Size size,
    int index,
    String label,
    Color color,
    double fireStart,
    double fireEnd,
  ) {
    final double channelHeight = size.height / 4.0;
    final double yCenter = channelHeight * index + channelHeight / 2.0;

    // Check if currently firing in this phase of stride
    final bool isFiring = animationVal >= fireStart && animationVal <= fireEnd;

    // Label styling (cached to avoid per-frame TextPainter layout)
    final labelPainter = _cachedText(
      '$label:$isFiring',
      label,
      isFiring ? color : Colors.white24,
      7.5,
      FontWeight.bold,
      0.5,
    );
    labelPainter.paint(canvas, Offset(8.0, channelHeight * index + 4.0));

    // Firing tag
    if (isFiring) {
      final firingPainter = _cachedText(
        'FIRING:${color.toARGB32()}',
        'FIRING',
        color,
        6.5,
        FontWeight.w900,
        0.0,
      );
      firingPainter.paint(
        canvas,
        Offset(size.width - 45.0, channelHeight * index + 4.0),
      );
    }

    // Draw active neon raw signal wave (sinusoidal offset oscillogram)
    final Path wavePath = Path();
    final double waveWidth = size.width;

    wavePath.moveTo(0, yCenter);
    for (double x = 0; x < waveWidth; x += 2.0) {
      // Core oscillation
      final double progress = x / waveWidth;
      // Wave bursts when firing, drops to flat baseline static noise when resting
      double amplitude = isFiring ? 12.0 : 1.5;
      if (isFiring) {
        // Bell curve envelope for the EMG burst
        final double normalizedProgress =
            (animationVal - fireStart) / (fireEnd - fireStart);
        amplitude = amplitude * math.sin(normalizedProgress * math.pi);
      }

      // Real-time oscillation using spatial high-frequency sine waves
      final double angle =
          progress * 6.0 * math.pi + (animationVal * 32.0 * math.pi);
      final double y =
          yCenter +
          math.sin(angle) * amplitude * (0.8 + 0.4 * math.cos(angle * 3.5));
      wavePath.lineTo(x, y);
    }

    _waveLinePaint
      ..color = isFiring ? color : Colors.white12
      ..strokeWidth = isFiring ? 1.8 : 0.8;

    if (isFiring) {
      _waveGlowPaint.color = color.withValues(alpha: 0.4);
      canvas.drawPath(wavePath, _waveGlowPaint);
    }
    canvas.drawPath(wavePath, _waveLinePaint);
  }

  @override
  bool shouldRepaint(covariant _MuscleEmgPainter oldDelegate) =>
      oldDelegate.animationVal != animationVal;
}
