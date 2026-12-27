import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../theme/app_theme.dart';
import '../../models/user_profile.dart';
import '../../models/equipment_intelligence_models.dart';
import '../../services/training/training_service.dart';
import '../../services/equipment_intelligence_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../theme/app_motion.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class VirtualGearAnalyzerScreen extends StatefulWidget {
  const VirtualGearAnalyzerScreen({super.key});

  @override
  State<VirtualGearAnalyzerScreen> createState() =>
      _VirtualGearAnalyzerScreenState();
}

class _VirtualGearAnalyzerScreenState extends State<VirtualGearAnalyzerScreen>
    with SingleTickerProviderStateMixin {
  // Aero Inputs
  double _headwindSpeed = 15.0; // km/h (0 to 50)
  double _shoeWeightGrams = 250.0; // grams (150 to 350)
  String _clothingProfile = 'SLIM'; // SLIM (Aerodynamic), LOOSE (Loose-fit)

  // Aero Calculations
  double _cdaValue = 0.32; // Drag coefficient Area (m2)
  double _energySavedWatts = 8.5;
  double _runningEconomyImprovement = 1.8; // % VO2 improvement

  // Wind streamline animation controller (pauses automatically when obscured)
  late final AnimationController _windController;
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);
  static final DateFormat _dfLastUsed = DateFormat('dd.MM.yyyy');

  // Locker Data Inputs
  UserProfile? _profile;
  Map<String, EquipmentUsageSummary> _equipmentStats = {};
  EquipmentIntelligenceSnapshot _equipmentSnapshot =
      const EquipmentIntelligenceSnapshot.empty();
  bool _isLoadingLocker = true;

  // Active gear details expansion states
  final Set<String> _expandedEquipmentIds = {};

  // Guidelines display state
  bool _showRotationGuidelines = false;

  // Rotation Simulator & Injury Advisor Inputs
  String? _selectedInjury; // null (none), 'knee', 'achilles', 'ankle', 'hip'
  String? _simulatedShoeAId;
  String? _simulatedShoeBId;
  double _simulatedWeeklyMileage = 40.0; // km/week (10 to 100)

  // Services
  final UserProfileService _profileService = UserProfileService();
  final TrainingService _trainingService = TrainingService();
  final EquipmentIntelligenceService _equipmentIntelligenceService =
      const EquipmentIntelligenceService();

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _windController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );

    _recalculateAeroEconomy(notifyRoot: false);
    _loadLockerData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _windController.stop();
    } else if (!_windController.isAnimating) {
      _windController.repeat();
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _windController.dispose();
    _controlsTick.dispose();
    super.dispose();
  }

  Future<void> _loadLockerData() async {
    if (!mounted) return;
    setState(() {
      _isLoadingLocker = true;
    });
    try {
      final profile = await _profileService.getProfile();
      final sessions = await _trainingService.getAllTrainingSessions();
      final snapshot = _equipmentIntelligenceService.build(
        equipment: profile.equipment,
        sessions: sessions,
        profile: profile,
      );
      if (mounted) {
        setState(() {
          _profile = profile;
          _equipmentStats = snapshot.usageByEquipmentId;
          _equipmentSnapshot = snapshot;
          _isLoadingLocker = false;

          // Pre-populate rotation simulator if active equipment exists
          final activeRunningGear = profile.equipment
              .where(
                (e) =>
                    !e.isRetired &&
                    (e.category == EquipmentCategory.runningShoes ||
                        e.category == EquipmentCategory.spikes),
              )
              .toList();
          if (activeRunningGear.length >= 2) {
            _simulatedShoeAId = activeRunningGear[0].id;
            _simulatedShoeBId = activeRunningGear[1].id;
          } else if (activeRunningGear.isNotEmpty) {
            _simulatedShoeAId = activeRunningGear[0].id;
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading locker data: $e');
      if (mounted) {
        setState(() {
          _isLoadingLocker = false;
        });
      }
    }
  }

  void _recalculateAeroEconomy({bool notifyRoot = true}) {
    void updateValues() {
      // CdA calculations: Slim clothing profile is more aerodynamic
      _cdaValue = _clothingProfile == 'SLIM' ? 0.28 : 0.36;

      // Air resistance power equation: P = 0.5 * rho * CdA * v^3
      // v in m/s = (headwind + running speed of e.g. 12km/h)
      final double totalVelocityMs = (_headwindSpeed + 12.0) / 3.6;
      final double rho = 1.225; // air density kg/m3
      final double powerWatts =
          0.5 * rho * _cdaValue * math.pow(totalVelocityMs, 3);

      // Calculate saved energy relative to loose baseline at max wind
      final double baselinePower =
          0.5 * rho * 0.38 * math.pow(totalVelocityMs, 3);
      _energySavedWatts = (baselinePower - powerWatts).clamp(0.5, 45.0);

      // Running economy: Every 100g lighter shoes saves ~1% oxygen cost (VO2)
      // Reference baseline shoe is 300g
      final double shoeWeightSavingPct =
          (300.0 - _shoeWeightGrams) / 100.0 * 1.0;

      // Aerodynamic efficiency oxygen saving (1 Watt approx = 0.35 mL/kg/min VO2)
      final double aeroSavingPct = _energySavedWatts * 0.15;

      _runningEconomyImprovement = (shoeWeightSavingPct + aeroSavingPct).clamp(
        -1.5,
        6.0,
      );
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: AppSectionScaffold(
        variant: AppBackgroundVariant.gear,
        hueShift: 0.86,
        appBarBottom: const TabBar(
          tabs: [
            Tab(text: 'Aero Simulator', icon: Icon(Icons.wind_power_rounded)),
            Tab(
              text: 'Locker Intelligence',
              icon: Icon(Icons.analytics_rounded),
            ),
          ],
          indicatorColor: _neonCyan,
          labelColor: _neonCyan,
          unselectedLabelColor: _textMuted,
          labelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Aero & Running Economy'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w900,
              fontSize: 20,
              letterSpacing: 0.5,
            ),
          ),
        ),
        body: TabBarView(
          children: [_buildAeroSimulatorTab(), _buildLockerIntelligenceTab()],
        ),
      ),
    );
  }

  Widget _buildAeroSimulatorTab() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header title
            const Text(
              'AERODYNAMICKÝ TUNEL A HMOTNOST VÝSTROJE',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Simulujte vliv odporu vzduchu (CdA) a hmotnosti běžecké obuvi na spotřebu kyslíku. Optimalizujte svoji energetickou účinnost (Running Economy) pro závody.',
              style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 16),

            // 1. Wind Tunnel Visualizer Card
            _buildGlassmorphicCard(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SIMULACE PROUDĚNÍ VĚTRU (AERO TUNEL)',
                        style: TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: _controlsTick,
                        builder: (context, _, _) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _headwindSpeed > 30
                                ? _neonPink.withValues(alpha: 0.1)
                                : _neonCyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _headwindSpeed > 30
                                  ? _neonPink.withValues(alpha: 0.3)
                                  : _neonCyan.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'RYCHLOST VĚTRU: ${_headwindSpeed.toStringAsFixed(0)} KM/H',
                            style: TextStyle(
                              color: _headwindSpeed > 30
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Aerodynamic Streamlines Painter
                  SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          _windController,
                          _controlsTick,
                        ]),
                        builder: (context, _) {
                          final speedScale = 1.0 + (_headwindSpeed * 0.08);
                          final phase =
                              (_windController.value *
                                  math.pi *
                                  2 *
                                  speedScale) %
                              (math.pi * 2);
                          return Semantics(
                            image: true,
                            label:
                                'Aerodynamic streamlines simulation, headwind ${UnitPreferencesService.instance.speedInPreferredUnit(_headwindSpeed).round()} ${UnitPreferencesService.instance.speedUnit}, profile $_clothingProfile',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: _AeroStreamlinesPainter(
                                  windPhase: phase,
                                  headwind: _headwindSpeed,
                                  clothing: _clothingProfile,
                                  colorCyan: _neonCyan,
                                  colorPink: _neonPink,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. Select clothing profile buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildAeroButton(
                  profile: 'SLIM',
                  label: '🦾 Slim-Fit Kombinéza (CdA: 0.28)',
                ),
                _buildAeroButton(
                  profile: 'LOOSE',
                  label: '👕 Volné Oblečení (CdA: 0.36)',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 3. Inputs Sliders
            _buildGlassmorphicCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PARAMETRY HMOTNOSTI A PROTIVĚTRU',
                    style: TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Headwind speed & Shoe weight
                  ValueListenableBuilder<int>(
                    valueListenable: _controlsTick,
                    builder: (context, _, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Rychlost protivětru (${UnitPreferencesService.instance.speedUnit})',
                              style: const TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${UnitPreferencesService.instance.speedInPreferredUnit(_headwindSpeed).toStringAsFixed(0)} ${UnitPreferencesService.instance.speedUnit}',
                              style: const TextStyle(
                                color: _neonPink,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Headwind speed',
                          child: AccessibleAdaptiveSlider(
                            label: 'Headwind speed',
                            semanticFormatterCallback: (double v) =>
                                v == v.roundToDouble()
                                ? '${v.round()}'
                                : v.toStringAsFixed(1),
                            activeColor: _neonPink,
                            inactiveColor: Colors.white.withValues(alpha: 0.05),
                            min: 0.0,
                            max: 50.0,
                            value: _headwindSpeed,
                            onChanged: (val) {
                              _headwindSpeed = val;
                              _recalculateAeroEconomy(notifyRoot: false);
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Hmotnost jedné běžecké boty (g)',
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${_shoeWeightGrams.toStringAsFixed(0)} g',
                              style: const TextStyle(
                                color: _neonGold,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: 'Shoe weight',
                          child: AccessibleAdaptiveSlider(
                            label: 'Shoe weight',
                            semanticFormatterCallback: (double v) =>
                                v.toStringAsFixed(1),
                            activeColor: _neonGold,
                            inactiveColor: Colors.white.withValues(alpha: 0.05),
                            min: 150.0,
                            max: 350.0,
                            value: _shoeWeightGrams,
                            onChanged: (val) {
                              _shoeWeightGrams = val;
                              _recalculateAeroEconomy(notifyRoot: false);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 4. Results metrics
            ValueListenableBuilder<int>(
              valueListenable: _controlsTick,
              builder: (context, _, _) => Row(
                children: [
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ÚSPORA ENERGIE',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_energySavedWatts.toStringAsFixed(1)} W',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Ušetřená práce (aero)',
                            style: TextStyle(color: _neonCyan, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ZLEPŠENÍ VO2 MAX EKIV.',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_runningEconomyImprovement >= 0 ? '+' : ''}${_runningEconomyImprovement.toStringAsFixed(2)} %',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Běžecká ekonomika',
                            style: TextStyle(color: _neonGold, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 5. Scientific Aerodynamic and Material recommendation in Czech
            _buildGlassmorphicCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.biotech_rounded, color: _neonCyan, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'VĚDECKÝ MATERIÁLOVÝ POSUDEK (CZ)',
                        style: TextStyle(
                          color: _neonCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Analýza mechanické a aerodynamické efektivity:',
                    style: TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ValueListenableBuilder<int>(
                    valueListenable: _controlsTick,
                    builder: (context, _, _) => Text(
                      _shoeWeightGrams < 200.0
                          ? 'Vynikající volba obuvi! Hmotnost boty ${_shoeWeightGrams.toStringAsFixed(0)}g (odpovídající karbonovým závodním speciálům) snižuje Tvou celkovou kyslíkovou spotřebu o ${((300.0 - _shoeWeightGrams) / 100.0 * 1.0).toStringAsFixed(1)}% VO2 max ekvivalentu oproti standardní tréninkové botě. Při protivětru ${UnitPreferencesService.instance.speedInPreferredUnit(_headwindSpeed).toStringAsFixed(0)} ${UnitPreferencesService.instance.speedUnit} a slim-fit oblečení dosahuješ celkového energetického zlepšení o ${_runningEconomyImprovement.toStringAsFixed(2)}%. Tato kombinace maximalizuje tuhost odrazu (Energy Return) a je ideální pro pokusy o osobní rekordy.'
                          : 'Standardní hmotnost obuvi. Obuv o hmotnosti ${_shoeWeightGrams.toStringAsFixed(0)}g nabízí výborné tlumení rázů a ochranu kloubů, avšak zvyšuje mechanickou práci dolních končetin o cca ${((_shoeWeightGrams - 200.0) / 100.0 * 1.0).toStringAsFixed(1)}% VO2 max oproti odlehčeným karbonovým modelům. Využijte tuto kombinaci pro dlouhé objemové tréninky na zpevnění šlach a šetřete lehké modely výhradně pro dny závodů.',
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildLockerIntelligenceTab() {
    if (_isLoadingLocker) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40.0),
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading'.tr(),
              valueColor: const AlwaysStoppedAnimation<Color>(_neonCyan),
            ),
          ),
        ),
      );
    }

    final activeEquipment =
        _profile?.equipment.where((e) => !e.isRetired).toList() ?? [];
    final retiredEquipment =
        _profile?.equipment.where((e) => e.isRetired).toList() ?? [];

    if (activeEquipment.isEmpty && retiredEquipment.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: _buildGlassmorphicCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                color: _neonPink,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'LOCKER JE PRÁZDNÝ',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Přidejte si boty a výstroj ve svém Profilu, abyste mohli využívat chytrou analýzu životnosti a doporučení pro rotaci.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final totalTrackedDistance = _equipmentSnapshot.totalTrackedDistanceKm;
    final defaultsCount = _equipmentSnapshot.defaultsCount;
    final gearInRotation = _equipmentSnapshot.gearInRotation;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'CHYTRÁ ANALÝZA A ROTACE VÝSTROJE',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sledujte opotřebení tlumení, životní cykly svých bot a získejte personalizovaná doporučení k rotaci pro prevenci zranění a dekompresi pěny.',
              style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 16),

            // Stats Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                _buildStatMiniCard(
                  label: UnitPreferencesService.instance.isImperial
                      ? 'Nalétané mi'
                      : 'Nalétané km',
                  value: UnitPreferencesService.instance.formatDistance(
                    totalTrackedDistance,
                    decimals: 1,
                  ),
                  icon: Icons.straighten_rounded,
                  accent: _neonCyan,
                ),
                _buildStatMiniCard(
                  label: 'Aktivní výbava',
                  value: '${activeEquipment.length}',
                  icon: Icons.inventory_2_rounded,
                  accent: _neonGold,
                ),
                _buildStatMiniCard(
                  label: 'V rotaci'.tr(),
                  value: '$gearInRotation',
                  icon: Icons.cached_rounded,
                  accent: _neonPink,
                ),
                _buildStatMiniCard(
                  label: 'Výchozí nastavení',
                  value: '$defaultsCount',
                  icon: Icons.star_rounded,
                  accent: const Color(0xFFA855F7),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Warning Signals
            _buildSignalsSection(),
            const SizedBox(height: 16),

            // Injury advisor
            _buildInjuryAdvisorSection(),
            const SizedBox(height: 16),

            // Rotation Simulator
            _buildRotationSimulatorSection(activeEquipment),
            const SizedBox(height: 16),

            // Equipment list header
            Row(
              children: [
                const Icon(
                  Icons.directions_run_rounded,
                  color: _neonCyan,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  '${'AKTIVNÍ BĚŽECKÁ OBUV'} (${activeEquipment.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // List of shoes
            ...activeEquipment.map((item) {
              final stats =
                  _equipmentStats[item.id] ??
                  EquipmentUsageSummary(
                    equipmentId: item.id,
                    linkedDistanceKm: 0,
                    displayDistanceKm: item.totalDistance,
                    activityCount: 0,
                    lastUsedAt: null,
                    activityBreakdown:
                        const <EquipmentActivityBreakdownEntry>[],
                  );
              return _buildLockerItemCard(item, stats);
            }),

            // Retired equipment if exists
            if (retiredEquipment.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(
                    Icons.archive_outlined,
                    color: _textMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${'VYŘAZENÁ VÝSTROJ'} (${retiredEquipment.length})',
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...retiredEquipment.map((item) {
                final stats =
                    _equipmentStats[item.id] ??
                    EquipmentUsageSummary(
                      equipmentId: item.id,
                      linkedDistanceKm: 0,
                      displayDistanceKm: item.totalDistance,
                      activityCount: 0,
                      lastUsedAt: null,
                      activityBreakdown:
                          const <EquipmentActivityBreakdownEntry>[],
                    );
                return _buildLockerItemCard(item, stats);
              }),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStatMiniCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return _buildGlassmorphicCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.2)),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignalsSection() {
    final signals = _equipmentSnapshot.signals;

    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                expanded: _showRotationGuidelines,
                child: IconButton(
                  tooltip: _showRotationGuidelines
                      ? 'Collapse'.tr()
                      : 'Expand'.tr(),
                  icon: Icon(
                    _showRotationGuidelines
                        ? Icons.expand_less
                        : Icons.help_outline_rounded,
                    color: _neonCyan,
                    size: 18,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    setState(() {
                      _showRotationGuidelines = !_showRotationGuidelines;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              CyraFocusableTap(
                expanded: _showRotationGuidelines,
                onTap: () {
                  setState(() {
                    _showRotationGuidelines = !_showRotationGuidelines;
                  });
                },
                child: const Text(
                  'VAROVÁNÍ A DOPORUČENÍ LOCKERU',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),

          if (_showRotationGuidelines) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _neonCyan.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _neonCyan.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildGuidelineItem(
                    icon: Icons.shield_outlined,
                    title: 'Prevence zranění',
                    detail:
                        'Střídání 2+ párů obuvi mění biomechanické zatížení nohy a snižuje riziko běžeckých zranění až o 39%.',
                  ),
                  const SizedBox(height: 8),
                  _buildGuidelineItem(
                    icon: Icons.hourglass_empty_rounded,
                    title: 'Dekomprese pěny',
                    detail:
                        'Běžecké pěny (EVA/PEBAX) potřebují 24–48 hodin na dekompresi buněk po stlačení. Tím se obnoví tlumivost a pružnost.',
                  ),
                  const SizedBox(height: 8),
                  _buildGuidelineItem(
                    icon: Icons.bolt_outlined,
                    title: 'Polarizace obuvi'.tr(),
                    detail:
                        'Kombinujte tlumivé boty na dlouhé běhy s lehkými modely na tempové tréninky a karbonové modely šetřete na závody.',
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          if (signals.isEmpty)
            _buildSignalRow(
              title: 'Locker je stabilní',
              detail:
                  'Všechny vaše boty mají dostatečné tlumení a jsou správně střídány. Pokračujte v nastoleném režimu!',
              accent: _neonCyan,
              icon: Icons.verified_outlined,
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: signals.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final sig = signals[index];
                final toneColor = _signalAccent(sig.tone);
                final toneIcon = _signalIcon(sig.tone);
                return _buildSignalRow(
                  title: sig.title,
                  detail: sig.detail,
                  accent: toneColor,
                  icon: toneIcon,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildGuidelineItem({
    required IconData icon,
    required String title,
    required String detail,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _neonCyan, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 9,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSignalRow({
    required String title,
    required String detail,
    required Color accent,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _signalAccent(EquipmentIntelligenceSignalTone tone) {
    switch (tone) {
      case EquipmentIntelligenceSignalTone.stable:
        return _neonCyan;
      case EquipmentIntelligenceSignalTone.opportunity:
        return const Color(0xFF3B82F6);
      case EquipmentIntelligenceSignalTone.warning:
        return _neonPink;
    }
  }

  IconData _signalIcon(EquipmentIntelligenceSignalTone tone) {
    switch (tone) {
      case EquipmentIntelligenceSignalTone.stable:
        return Icons.verified_outlined;
      case EquipmentIntelligenceSignalTone.opportunity:
        return Icons.autorenew_rounded;
      case EquipmentIntelligenceSignalTone.warning:
        return Icons.warning_amber_rounded;
    }
  }

  Widget _buildInjuryAdvisorSection() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.healing_rounded, color: _neonPink, size: 18),
              SizedBox(width: 8),
              Text(
                'PREVENCE ZRANĚNÍ & KLOUBNÍ ZÁTĚŽ',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Vyberte své aktuální zatížení nebo bolestivou oblast. Locker vám doporučí nejvhodnější obuv pro zmírnění tlaku na klouby a šlachy.',
            style: TextStyle(color: _textMuted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),

          // Injury dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: DropdownButtonHideUnderline(
              child: Semantics(
                label: 'Injury'.tr(),
                child: DropdownButton<String>(
                  value: _selectedInjury,
                  hint: Text(
                    'Žádné zranění (Optimální běh)',
                    style: const TextStyle(color: _textWhite, fontSize: 12),
                  ),
                  dropdownColor: AppTheme.primaryLightGray,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _neonCyan,
                  ),
                  items: [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text(
                        'Žádné zranění (Optimální běh)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: 'knee',
                      child: Text(
                        'Bolest kolene (Knee Strain)'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: 'achilles',
                      child: Text(
                        'Bolest achilovky (Achilles Soreness)'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: 'ankle',
                      child: Text(
                        'Nestabilita kotníku (Ankle Instability)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: 'hip',
                      child: Text(
                        'Tuhost kyčlí (Hip Stiffness)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedInjury = val;
                    });
                  },
                ),
              ),
            ),
          ),

          if (_selectedInjury != null) ...[
            const SizedBox(height: 12),
            _buildInjuryRecommendationCard(),
          ],
        ],
      ),
    );
  }

  Widget _buildInjuryRecommendationCard() {
    final activeShoes =
        _profile?.equipment
            .where(
              (e) =>
                  !e.isRetired &&
                  (e.category == EquipmentCategory.runningShoes ||
                      e.category == EquipmentCategory.spikes),
            )
            .toList() ??
        [];

    if (activeShoes.isEmpty) {
      return const SizedBox.shrink();
    }

    String injuryTitle = '';
    String recommendationText = '';
    final warningShoes = <String>[];
    final recommendedShoes = <String>[];

    // Evaluate shoes based on selected injury
    switch (_selectedInjury) {
      case 'knee':
        injuryTitle = 'Bolest kolene (Knee Strain)'.tr();
        recommendationText =
            'Při bolesti kolen je klíčová vysoká míra tlumení pro pohlcení nárazů z tvrdého povrchu. Vyhněte se botám s plochým a opotřebovaným tlumením.';
        for (final shoe in activeShoes) {
          final stats = _equipmentStats[shoe.id];
          if (stats != null) {
            if (stats.cushioningIntegrity < 0.50) {
              warningShoes.add(shoe.name);
            } else if (stats.cushioningIntegrity >= 0.75) {
              recommendedShoes.add(shoe.name);
            }
          }
        }
        break;
      case 'achilles':
        injuryTitle = 'Bolest achilovky (Achilles Soreness)'.tr();
        recommendationText =
            'Achilovky jsou extrémně namáhány v karbonových botách s vysokou tuhostí desky a při běhu v lehkých botách s nízkým dropem. Doporučujeme boty s klasickým vyšším dropem a měkkou patou.';
        for (final shoe in activeShoes) {
          final stats = _equipmentStats[shoe.id];
          if (stats != null) {
            final isCarbon = stats.isCarbonPlated;
            if (isCarbon || shoe.category == EquipmentCategory.spikes) {
              warningShoes.add(shoe.name);
            } else if (stats.cushioningIntegrity >= 0.65) {
              recommendedShoes.add(shoe.name);
            }
          }
        }
        break;
      case 'ankle':
        injuryTitle = 'Nestabilita kotníku (Ankle Instability)';
        recommendationText =
            'Pro stabilizaci kotníku se vyhněte botám s extrémně vysokou mezipodešví (oversized foam) a měkkou nestabilní platformou. Zvolte spíše pevnější tréninkové modely.';
        for (final shoe in activeShoes) {
          final stats = _equipmentStats[shoe.id];
          if (stats != null) {
            final isCarbon = stats.isCarbonPlated;
            if (isCarbon) {
              warningShoes.add(shoe.name);
            } else {
              recommendedShoes.add(shoe.name);
            }
          }
        }
        break;
      case 'hip':
        injuryTitle = 'Tuhost kyčlí (Hip Stiffness)';
        recommendationText =
            'Při potížích s kyčlemi pomáhá obuv podporující přirozenou koordinaci a odraz, případně modely s vyváženým tlumením. Střídání obuvi je zde zásadní pro změnu biomechanického úhlu odrazu.';
        for (final shoe in activeShoes) {
          final stats = _equipmentStats[shoe.id];
          if (stats != null) {
            if (stats.cushioningIntegrity < 0.40) {
              warningShoes.add(shoe.name);
            } else {
              recommendedShoes.add(shoe.name);
            }
          }
        }
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _neonPink.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _neonPink.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: _neonPink,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '${'Lékařské doporučení pro'}: $injuryTitle',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            recommendationText,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          if (warningShoes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '⚠️ NEDOPORUČENO: ',
                  style: TextStyle(
                    color: _neonPink,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Expanded(
                  child: Text(
                    warningShoes.join(', '),
                    style: const TextStyle(color: _textWhite, fontSize: 9),
                  ),
                ),
              ],
            ),
          ],
          if (recommendedShoes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '✅ VHODNÉ MODELY: ',
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Expanded(
                  child: Text(
                    recommendedShoes.join(', '),
                    style: const TextStyle(color: _textWhite, fontSize: 9),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRotationSimulatorSection(List<EquipmentItem> activeShoes) {
    final runningShoes = activeShoes
        .where(
          (e) =>
              e.category == EquipmentCategory.runningShoes ||
              e.category == EquipmentCategory.spikes,
        )
        .toList();

    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.cached_rounded, color: _neonCyan, size: 18),
              SizedBox(width: 8),
              Text(
                'INTERAKTIVNÍ ROTACE OBUVI (SIMULÁTOR)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Zvolte dva páry běžeckých bot z lockeru a nastavte svůj plánovaný týdenní objem. Zjistěte, jak střídání obou párů prodlouží jejich životnost a sníží riziko zranění.',
            style: TextStyle(color: _textMuted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),

          if (runningShoes.length < 2) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _neonGold.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _neonGold.withValues(alpha: 0.15)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: _neonGold,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pro simulaci rotace musíte mít v lockeru alespoň 2 aktivní běžecké boty. Přidejte si další pár v profilu.',
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              children: [
                // Shoe A Dropdown
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BOTA A'.tr(),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: Semantics(
                            label: 'BOTA A'.tr(),
                            child: DropdownButton<String>(
                              value: _simulatedShoeAId,
                              isExpanded: true,
                              dropdownColor: AppTheme.primaryLightGray,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _neonCyan,
                                size: 16,
                              ),
                              items: runningShoes.map((shoe) {
                                return DropdownMenuItem<String>(
                                  value: shoe.id,
                                  child: Text(
                                    shoe.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setState(() {
                                  _simulatedShoeAId = val;
                                  // Avoid choosing same shoe
                                  if (_simulatedShoeAId == _simulatedShoeBId) {
                                    _simulatedShoeBId = runningShoes
                                        .firstWhere((s) => s.id != val)
                                        .id;
                                  }
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Shoe B Dropdown
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BOTA B'.tr(),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: Semantics(
                            label: 'BOTA B'.tr(),
                            child: DropdownButton<String>(
                              value: _simulatedShoeBId,
                              isExpanded: true,
                              dropdownColor: AppTheme.primaryLightGray,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _neonCyan,
                                size: 16,
                              ),
                              items: runningShoes.map((shoe) {
                                return DropdownMenuItem<String>(
                                  value: shoe.id,
                                  child: Text(
                                    shoe.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setState(() {
                                  _simulatedShoeBId = val;
                                  // Avoid choosing same shoe
                                  if (_simulatedShoeBId == _simulatedShoeAId) {
                                    _simulatedShoeAId = runningShoes
                                        .firstWhere((s) => s.id != val)
                                        .id;
                                  }
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Slider weekly mileage & simulation result
            ValueListenableBuilder<int>(
              valueListenable: _controlsTick,
              builder: (context, _, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Plánovaný týdenní objem (${UnitPreferencesService.instance.distanceUnit})',
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${UnitPreferencesService.instance.formatDistance(_simulatedWeeklyMileage, decimals: 0)}/týden',
                        style: const TextStyle(
                          color: _neonGold,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    label: 'Simulated weekly mileage',
                    child: AccessibleAdaptiveSlider(
                      label: 'Simulated weekly mileage',
                      semanticFormatterCallback: (double v) =>
                          '${v.toStringAsFixed(1)} km',
                      activeColor: _neonGold,
                      inactiveColor: Colors.white.withValues(alpha: 0.05),
                      min: 10.0,
                      max: 100.0,
                      value: _simulatedWeeklyMileage,
                      onChanged: (val) {
                        _simulatedWeeklyMileage = val;
                        _controlsTick.value++;
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildSimulationResultCard(runningShoes),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSimulationResultCard(List<EquipmentItem> runningShoes) {
    if (_simulatedShoeAId == null || _simulatedShoeBId == null) {
      return const SizedBox.shrink();
    }

    final totalLifespanExtension = 700.0 * 0.12 * 2;

    final runsPerWeek = (_simulatedWeeklyMileage / 10.0).clamp(1.0, 10.0);
    final runsPerShoePerWeek = runsPerWeek / 2.0;
    final daysBetweenUse = 7.0 / runsPerShoePerWeek;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _neonCyan.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _neonCyan.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.query_stats_rounded, color: _neonCyan, size: 16),
              SizedBox(width: 6),
              Text(
                'VÝSLEDKY SIMULACE ROTACE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Lifespan extension
          _buildSimResultRow(
            icon: Icons.add_circle_outline_rounded,
            color: _neonCyan,
            title:
                '${'Prodloužení celkové životnosti'}: +${UnitPreferencesService.instance.formatDistance(totalLifespanExtension, decimals: 0)}',
            subtitle:
                'Střídání dává mezipodešvi čas na úplné narovnání a dekompresi pěnových buněk.',
          ),
          const SizedBox(height: 8),

          // Injury reduction
          _buildSimResultRow(
            icon: Icons.shield_outlined,
            color: _neonPink,
            title: '${'Snížení rizika zranění'}: -39%',
            subtitle:
                'Střídání různých konstrukcí obuvi mění tlakový úhel na vaše klouby a šlachy.',
          ),
          const SizedBox(height: 8),

          // Decompression time
          _buildSimResultRow(
            icon: Icons.timer_outlined,
            color: _neonGold,
            title:
                '${'Regenerace materiálu'}: ${daysBetweenUse.toStringAsFixed(1)} ${'dne'.tr()}',
            subtitle:
                'Doporučené minimum je 24 hodin dekomprese. Vaše rotace dává obuvi dostatek času.',
          ),
        ],
      ),
    );
  }

  Widget _buildSimResultRow({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 8.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLockerItemCard(EquipmentItem item, EquipmentUsageSummary stats) {
    final isExpanded = _expandedEquipmentIds.contains(item.id);
    final categoryColor = _getCategoryColor(item.category);
    final health = _buildHealthMeta(item, stats);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isRetired
              ? Colors.white.withValues(alpha: 0.1)
              : categoryColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        children: [
          // Main row
          Semantics(
            expanded: isExpanded,
            child: InkWell(
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedEquipmentIds.remove(item.id);
                  } else {
                    _expandedEquipmentIds.add(item.id);
                  }
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Avatar
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item.category == EquipmentCategory.bike
                                ? Icons.directions_bike_rounded
                                : Icons.directions_run_rounded,
                            color: categoryColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Title & Badges
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (item.isDefault) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _neonCyan.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.star_rounded,
                                            color: _neonCyan,
                                            size: 10,
                                          ),
                                          SizedBox(width: 2),
                                          Text(
                                            'DEFAULT'.tr(),
                                            style: TextStyle(
                                              color: _neonCyan,
                                              fontSize: 7,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (stats.isCarbonPlated) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _neonPink.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.bolt_rounded,
                                            color: _neonPink,
                                            size: 10,
                                          ),
                                          SizedBox(width: 2),
                                          Text(
                                            'CARBON'.tr(),
                                            style: TextStyle(
                                              color: _neonPink,
                                              fontSize: 7,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.brand?.displayName ?? "Custom setup"} • ${UnitPreferencesService.instance.formatDistance(stats.displayDistanceKm, decimals: 1)}',
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Toggle Icon
                        Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: _textMuted,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Health bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: health.progress.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.05),
                        valueColor: AlwaysStoppedAnimation<Color>(health.color),
                        semanticsLabel: health.label,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Health Caption
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          health.label,
                          style: TextStyle(
                            color: health.color,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          health.value,
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),

                    if (item.category == EquipmentCategory.runningShoes ||
                        item.category == EquipmentCategory.spikes) ...[
                      const SizedBox(height: 12),
                      // 4-Phase Lifespan indicator
                      _buildLifespanIndicatorRow(stats.effectiveDistanceKm),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Expanded panel
          if (isExpanded) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.015),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PODROBNÁ TELEMETRIE LOCKERU',
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Detail rows in 2 columns
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailMetric(
                          label: 'Integrita tlumení',
                          value:
                              '${(stats.cushioningIntegrity * 100).toStringAsFixed(0)}%',
                          color: stats.cushioningIntegrity < 0.40
                              ? _neonPink
                              : _neonCyan,
                        ),
                      ),
                      Expanded(
                        child: _buildDetailMetric(
                          label: 'Koeficient únavy pěny',
                          value:
                              '${stats.decayRateModifier.toStringAsFixed(2)}x',
                          color: stats.decayRateModifier > 1.15
                              ? _neonPink
                              : _neonCyan,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailMetric(
                          label:
                              'Efektivní zátěž (${UnitPreferencesService.instance.distanceUnit})',
                          value: UnitPreferencesService.instance.formatDistance(
                            stats.effectiveDistanceKm,
                            decimals: 1,
                          ),
                          color: _neonGold,
                        ),
                      ),
                      Expanded(
                        child: _buildDetailMetric(
                          label: 'Mokré tréninky',
                          value: '${stats.wetRunCount}',
                          color: stats.wetRunCount > 0
                              ? const Color(0xFF3B82F6)
                              : _textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (stats.isCarbonPlated) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildDetailMetric(
                            label: 'Elasticita desky'.tr(),
                            value: stats.carbonPlateIntegrity != null
                                ? '${(stats.carbonPlateIntegrity! * 100).toStringAsFixed(0)}%'
                                : '100%',
                            color: _neonCyan,
                          ),
                        ),
                        Expanded(
                          child: _buildDetailMetric(
                            label: 'Počet tréninků',
                            value: '${stats.activityCount}',
                            color: _textWhite,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildDetailMetric(
                            label: 'Počet tréninků',
                            value: '${stats.activityCount}',
                            color: _textWhite,
                          ),
                        ),
                        Expanded(
                          child: _buildDetailMetric(
                            label: 'Poslední použití',
                            value: stats.lastUsedAt != null
                                ? _dfLastUsed.format(stats.lastUsedAt!)
                                : 'Nikdy'.tr(),
                            color: _textWhite,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],

                  // Activity Type Breakdown
                  if (stats.activityBreakdown.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'ROZDĚLENÍ AKTIVIT',
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: stats.activityBreakdown.map((breakdown) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Text(
                            '${breakdown.label}: ${UnitPreferencesService.instance.formatDistance(breakdown.distanceKm, decimals: 1)}',
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 9,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailMetric({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 8.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildLifespanIndicatorRow(double effectiveDistance) {
    int activeIndex = 0;
    if (effectiveDistance >= 700) {
      activeIndex = 3;
    } else if (effectiveDistance >= 500) {
      activeIndex = 2;
    } else if (effectiveDistance >= 150) {
      activeIndex = 1;
    }

    return Row(
      children: [
        _buildLifespanSegmentIndicator(
          label: 'Záběh',
          range: '0-150',
          isActive: activeIndex == 0,
          color: const Color(0xFF0EA5E9),
        ),
        const SizedBox(width: 4),
        _buildLifespanSegmentIndicator(
          label: 'Optimální',
          range: '150-500',
          isActive: activeIndex == 1,
          color: const Color(0xFF10B981),
        ),
        const SizedBox(width: 4),
        _buildLifespanSegmentIndicator(
          label: 'Opotřebení',
          range: '500-700',
          isActive: activeIndex == 2,
          color: const Color(0xFFF59E0B),
        ),
        const SizedBox(width: 4),
        _buildLifespanSegmentIndicator(
          label: 'Důchod',
          range: '700+',
          isActive: activeIndex == 3,
          color: const Color(0xFFEF4444),
        ),
      ],
    );
  }

  Widget _buildLifespanSegmentIndicator({
    required String label,
    required String range,
    required bool isActive,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          color: isActive
              ? color.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.01),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? color : Colors.white.withValues(alpha: 0.04),
            width: isActive ? 1.2 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 8,
                fontWeight: isActive ? FontWeight.w900 : FontWeight.normal,
                color: isActive ? color : _textMuted,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              range,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 7,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color: isActive
                    ? color.withValues(alpha: 0.8)
                    : _textMuted.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getCategoryColor(EquipmentCategory category) {
    switch (category) {
      case EquipmentCategory.runningShoes:
        return _neonCyan;
      case EquipmentCategory.spikes:
        return _neonPink;
      case EquipmentCategory.bike:
        return _neonGold;
    }
  }

  _LockerHealthMeta _buildHealthMeta(
    EquipmentItem item,
    EquipmentUsageSummary stats,
  ) {
    final isCarbon = stats.isCarbonPlated;
    final threshold =
        isCarbon && item.category == EquipmentCategory.runningShoes
        ? 350.0
        : _recommendedDistanceKm(item.category);
    final distance = stats.displayDistanceKm;
    final progress = stats.wearPercentage / 100.0;

    final units = UnitPreferencesService.instance;
    if (item.category == EquipmentCategory.bike) {
      if (distance >= threshold) {
        return _LockerHealthMeta(
          label: 'Servisní okno',
          value: 'Prověřit servis',
          caption:
              'Kolem ${units.formatDistance(threshold, decimals: 0)} je vhodný čas na revizi řetězu, plášťů a brzd.',
          color: const Color(0xFFEF4444),
          icon: Icons.build_circle_outlined,
          progress: progress,
        );
      }
      return _LockerHealthMeta(
        label: 'Servisní cyklus',
        value:
            '${units.formatDistance((threshold - distance).clamp(0, threshold), decimals: 0)} zbývá',
        caption:
            'Cílový servisní limit je ${units.formatDistance(threshold, decimals: 0)} pro zachování stoprocentní bezpečnosti.',
        color: const Color(0xFF10B981),
        icon: Icons.tune,
        progress: progress,
      );
    }

    if (progress >= 1.0) {
      return _LockerHealthMeta(
        label: 'Limit opotřebení',
        value: 'Zralé na výměnu',
        caption:
            'Překročili jste doporučený limit ${units.formatDistance(threshold, decimals: 0)}. Tlumení je již značně vyčerpané.',
        color: const Color(0xFFEF4444),
        icon: Icons.warning_amber_rounded,
        progress: progress,
      );
    }
    if (progress >= 0.75) {
      return _LockerHealthMeta(
        label: 'Stav tlumení',
        value: 'Blíží se limit',
        caption:
            'Blížíte se k hranici ${units.formatDistance(threshold, decimals: 0)}. Doporučujeme sledovat vlastnosti pěny a začít střídat.',
        color: const Color(0xFFF59E0B),
        icon: Icons.timelapse,
        progress: progress,
      );
    }

    return _LockerHealthMeta(
      label: 'Skvělý stav',
      value: 'V pořádku',
      caption:
          'Struktura a tlumení fungují optimálně v doporučeném limitu ${units.formatDistance(threshold, decimals: 0)}.',
      color: const Color(0xFF10B981),
      icon: Icons.verified_outlined,
      progress: progress,
    );
  }

  double _recommendedDistanceKm(EquipmentCategory category) {
    switch (category) {
      case EquipmentCategory.runningShoes:
        return 700;
      case EquipmentCategory.spikes:
        return 250;
      case EquipmentCategory.bike:
        return 5000;
    }
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildAeroButton({required String profile, required String label}) {
    final bool active = _clothingProfile == profile;
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: active
            ? _neonCyan
            : Colors.white.withValues(alpha: 0.03),
        foregroundColor: active ? const Color(0xFF05070B) : _textWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      onPressed: () {
        setState(() {
          _clothingProfile = profile;
          _recalculateAeroEconomy();
        });
      },
      child: Text(
        label,
        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _LockerHealthMeta {
  final String label;
  final String value;
  final String caption;
  final Color color;
  final IconData icon;
  final double progress;

  const _LockerHealthMeta({
    required this.label,
    required this.value,
    required this.caption,
    required this.color,
    required this.icon,
    required this.progress,
  });
}

class _AeroStreamlinesPainter extends CustomPainter {
  final double windPhase;
  final double headwind;
  final String clothing;
  final Color colorCyan;
  final Color colorPink;

  _AeroStreamlinesPainter({
    required this.windPhase,
    required this.headwind,
    required this.clothing,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);

    // Draw reference lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, height * 0.5),
      Offset(width, height * 0.5),
      linePaint,
    );

    // Draw stylized aerodynamic silhouette of runner in center
    final silPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;

    final silBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final silPath = Path();
    // Head
    silPath.addOval(
      Rect.fromCircle(center: Offset(center.dx, center.dy - 40), radius: 14.0),
    );
    // Stylized leaning body torso (simulating forward posture)
    silPath.moveTo(center.dx - 12, center.dy - 20);
    silPath.quadraticBezierTo(
      center.dx + 25,
      center.dy,
      center.dx - 8,
      center.dy + 45,
    ); // chest & back
    silPath.lineTo(center.dx - 24, center.dy + 35);
    silPath.close();

    canvas.drawPath(silPath, silPaint);
    canvas.drawPath(silPath, silBorder);

    // Streamline count and drawing (cyan flowing lines representing wind)
    final int linesCount = 8;
    final double step = height / (linesCount + 1);

    for (int i = 1; i <= linesCount; i++) {
      final double y = i * step;
      final Path path = Path();
      path.moveTo(0, y);

      final double amp = 4.0 + (headwind * 0.2); // wave amplitude based on wind

      // Generate a flowing wave that "deflects" around the runner silhouette
      for (double x = 0; x <= width; x++) {
        final double relativeX = x / width;
        double deflection = 0.0;

        // Deflect wind lines when they pass close to the runner body (x: 0.35 to 0.65)
        if (x > width * 0.35 && x < width * 0.65) {
          final double distanceToBody = (y - center.dy).abs();
          if (distanceToBody < 50.0) {
            // Deflect wind away from center torso
            final double factor = (50.0 - distanceToBody) / 50.0;
            deflection = y >= center.dy ? 22.0 * factor : -22.0 * factor;

            // Loose-fit clothing has more aerodynamic eddies (turbulences)
            if (clothing == 'LOOSE') {
              deflection += math.sin(x * 0.2 + windPhase * 3) * 3.5;
            }
          }
        }

        final double wave =
            math.sin((relativeX * 3.0 * math.pi) - windPhase) * amp;
        path.lineTo(x, y + wave + deflection);
      }

      final double speedRatio = (headwind / 50.0).clamp(0.1, 1.0);
      final Color streamColor = Color.lerp(colorCyan, colorPink, speedRatio)!;

      final streamPaint = Paint()
        ..color = streamColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;

      final streamGlow = Paint()
        ..color = streamColor.withValues(alpha: 0.11)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;

      canvas.drawPath(path, streamGlow);
      canvas.drawPath(path, streamPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AeroStreamlinesPainter oldDelegate) =>
      oldDelegate.windPhase != windPhase ||
      oldDelegate.headwind != headwind ||
      oldDelegate.clothing != clothing ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPink != colorPink;
}
