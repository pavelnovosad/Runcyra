import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../models/user_profile.dart';
import '../../models/training_session.dart';
import '../../models/user_zones.dart';
import '../../services/training/training_service.dart';
import '../../services/training/zone_auto_calibration_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class ZoneCalibrationScreen extends StatefulWidget {
  final UserProfile? profile;
  final List<TrainingSession>? sessions;
  final Future<void> Function(UserZoneConfig)? onSave;

  const ZoneCalibrationScreen({
    super.key,
    this.profile,
    this.sessions,
    this.onSave,
  });

  @override
  State<ZoneCalibrationScreen> createState() => _ZoneCalibrationScreenState();
}

class _ZoneCalibrationScreenState extends State<ZoneCalibrationScreen> {
  bool _isLoading = true;
  UserProfile? _profile;
  UserZoneConfig? _estimatedConfig;
  UserZoneConfig? _calculatedConfig;

  // Overview Interactive Dashboard State
  String _activeMetric = 'HR'; // HR | PACE | POWER
  int _selectedZoneIndex = 1; // 0 to 4 (default Zone 2)

  // Manual Calculators State
  String _selectedTest = 'KARVONEN'; // KARVONEN | LTHR | COOPER | FTP
  double _cooperDistance = 2500.0; // meters (1000 to 5000)
  double _maxHR = 190.0; // bpm (100 to 220)
  double _restingHR = 60.0; // bpm (30 to 100)
  double _lthrHR = 165.0; // bpm (100 to 200)
  double _ftpPower = 250.0; // watts (50 to 500)

  final UserProfileService _profileService = UserProfileService();
  final TrainingService _trainingService = TrainingService();
  final ZoneAutoCalibrationService _calibrationService =
      const ZoneAutoCalibrationService();
  final ValueNotifier<int> _slidersTick = ValueNotifier<int>(0);

  // Color theme constants
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _slidersTick.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final profileFuture = widget.profile != null
          ? Future<UserProfile>.value(widget.profile!)
          : _profileService.getProfile();
      final sessionsFuture = widget.sessions != null
          ? Future<List<TrainingSession>>.value(widget.sessions!)
          : _trainingService.getAllTrainingSessions();
      final results = await Future.wait<Object>([
        profileFuture,
        sessionsFuture,
      ]);
      final profile = results[0] as UserProfile;
      final sessions = results[1] as List<TrainingSession>;
      final estimated = _calibrationService.estimateConfigFromHistory(
        sessions: sessions,
        currentConfig: profile.zoneConfig,
      );

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _estimatedConfig = estimated;
        _isLoading = false;

        // Initialize calculator inputs with current configuration
        _maxHR = profile.zoneConfig.maxHeartRate.toDouble();
        _restingHR = profile.zoneConfig.restingHeartRate.toDouble();

        // Pick LTHR estimate
        _lthrHR = (profile.zoneConfig.maxHeartRate * 0.88).roundToDouble();
      });
    } catch (e) {
      debugPrint('Error loading calibration data: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _saveConfig(UserZoneConfig config) async {
    if (_profile == null) return;
    setState(() {
      _isLoading = true;
    });
    try {
      if (widget.onSave != null) {
        await widget.onSave!(config);
      } else {
        final updatedProfile = _profile!.copyWith(zoneConfig: config);
        await _profileService.saveProfile(updatedProfile);
      }
      final updatedProfile = _profile!.copyWith(zoneConfig: config);
      setState(() {
        _profile = updatedProfile;
        _isLoading = false;
      });
      HapticService.success();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚡ ${'Saved'.tr()}'),
          backgroundColor: _neonCyan,
        ),
      );
    } catch (e) {
      debugPrint('Error saving zone configuration: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _calculateManualZones() {
    if (_profile == null) return;
    HapticService.selection();
    final current = _profile!.zoneConfig;

    UserZoneConfig computed;
    if (_selectedTest == 'KARVONEN') {
      final hrr = _maxHR - _restingHR;
      final hrZones = [
        HRZone(
          1,
          'Recovery',
          (_restingHR + hrr * 0.50).round(),
          (_restingHR + hrr * 0.60).round(),
          const Color(0xFF2196F3),
        ),
        HRZone(
          2,
          'Endurance',
          (_restingHR + hrr * 0.60).round(),
          (_restingHR + hrr * 0.70).round(),
          const Color(0xFF4CAF50),
        ),
        HRZone(
          3,
          'Tempo',
          (_restingHR + hrr * 0.70).round(),
          (_restingHR + hrr * 0.80).round(),
          const Color(0xFFFF9800),
        ),
        HRZone(
          4,
          'Threshold',
          (_restingHR + hrr * 0.80).round(),
          (_restingHR + hrr * 0.90).round(),
          const Color(0xFFF44336),
        ),
        HRZone(
          5,
          'VO2 Max',
          (_restingHR + hrr * 0.90).round(),
          _maxHR.round(),
          const Color(0xFF9C27B0),
        ),
      ];
      computed = current.copyWith(
        maxHeartRate: _maxHR.round(),
        restingHeartRate: _restingHR.round(),
        hrZones: hrZones,
      );
    } else if (_selectedTest == 'LTHR') {
      final hrZones = [
        HRZone(
          1,
          'Recovery',
          0,
          (_lthrHR * 0.85).round(),
          const Color(0xFF2196F3),
        ),
        HRZone(
          2,
          'Endurance',
          (_lthrHR * 0.85).round(),
          (_lthrHR * 0.89).round(),
          const Color(0xFF4CAF50),
        ),
        HRZone(
          3,
          'Tempo',
          (_lthrHR * 0.90).round(),
          (_lthrHR * 0.94).round(),
          const Color(0xFFFF9800),
        ),
        HRZone(
          4,
          'Threshold',
          (_lthrHR * 0.95).round(),
          _lthrHR.round(),
          const Color(0xFFF44336),
        ),
        HRZone(
          5,
          'VO2 Max',
          _lthrHR.round(),
          (_lthrHR * 1.15).round(),
          const Color(0xFF9C27B0),
        ),
      ];
      computed = current.copyWith(hrZones: hrZones);
    } else if (_selectedTest == 'COOPER') {
      final double distKm = math.max(0.1, _cooperDistance / 1000.0);
      final double minutes5k = (12.0 / distKm) * 5.0; // extrapolated 5K time
      final double vdot =
          85.89 - 1.91 * minutes5k + 0.012 * math.pow(minutes5k, 2);
      final double thresholdPace = (620.0 - (vdot - 30.0) * 8.5).clamp(
        150.0,
        470.0,
      );

      final List<PaceZone> paceZones = [
        PaceZone(
          1,
          'Recovery',
          thresholdPace * 1.50,
          thresholdPace * 1.25,
          const Color(0xFF2196F3),
        ),
        PaceZone(
          2,
          'Easy',
          thresholdPace * 1.25,
          thresholdPace * 1.12,
          const Color(0xFF4CAF50),
        ),
        PaceZone(
          3,
          'Tempo',
          thresholdPace * 1.12,
          thresholdPace * 1.02,
          const Color(0xFFFF9800),
        ),
        PaceZone(
          4,
          'Threshold',
          thresholdPace * 1.02,
          thresholdPace * 0.92,
          const Color(0xFFF44336),
        ),
        PaceZone(
          5,
          'VO2 Max',
          thresholdPace * 0.92,
          thresholdPace * 0.75,
          const Color(0xFF9C27B0),
        ),
      ];
      computed = current.copyWith(paceZones: paceZones);
    } else {
      // FTP
      final List<PowerZone> cyclingPowerZones = [
        PowerZone(
          1,
          'Active Recovery',
          0,
          (_ftpPower * 0.55).round(),
          const Color(0xFF2196F3),
        ),
        PowerZone(
          2,
          'Endurance',
          (_ftpPower * 0.56).round(),
          (_ftpPower * 0.75).round(),
          const Color(0xFF4CAF50),
        ),
        PowerZone(
          3,
          'Tempo',
          (_ftpPower * 0.76).round(),
          (_ftpPower * 0.90).round(),
          const Color(0xFFFF9800),
        ),
        PowerZone(
          4,
          'Threshold',
          (_ftpPower * 0.91).round(),
          (_ftpPower * 1.05).round(),
          const Color(0xFFF44336),
        ),
        PowerZone(
          5,
          'VO2 Max+',
          (_ftpPower * 1.06).round(),
          (_ftpPower * 1.50).round(),
          const Color(0xFF9C27B0),
        ),
      ];
      computed = current.copyWith(cyclingPowerZones: cyclingPowerZones);
    }

    setState(() {
      _calculatedConfig = computed;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _profile == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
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

    return DefaultTabController(
      length: 3,
      child: AppSectionScaffold(
        variant: AppBackgroundVariant.stats,
        hueShift: 0.55,
        extendBodyBehindAppBar: false,
        appBarBottom: TabBar(
          onTap: (_) => HapticService.selection(),
          tabs: [
            Tab(
              text: 'Overview'.tr(),
              icon: const Icon(Icons.analytics_rounded),
            ),
            Tab(
              text: 'Manual Test Calculators'.tr(),
              icon: const Icon(Icons.calculate_rounded),
            ),
            Tab(
              text: 'History Estimator'.tr(),
              icon: const Icon(Icons.history_toggle_off_rounded),
            ),
          ],
          indicatorColor: _neonCyan,
          labelColor: _neonCyan,
          unselectedLabelColor: _textMuted,
          labelStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Training Zone Calibration Center'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w900,
              fontSize: 16,
              letterSpacing: 0.5,
            ),
          ),
        ),
        body: TabBarView(
          children: [
            _buildOverviewTab(),
            _buildManualCalculatorsTab(),
            _buildHistoryEstimatorTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final zoneConfig = _profile!.zoneConfig;
    final langCode = Localizations.localeOf(context).languageCode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Auto-Adapt Toggle Card
          CyraCard(
            elevation: CyraElevation.e2,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Auto-Adapt to Training Data'.tr().toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'If enabled, zones are automatically updated based on your peak heart rate and paces from workouts.'
                                .tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 10,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: 'Auto-Adapt to Training Data'.tr(),
                      child: Switch.adaptive(
                        value: zoneConfig.autoCalibrate,
                        activeThumbColor: _neonCyan,
                        activeTrackColor: _neonCyan.withValues(alpha: 0.3),
                        onChanged: (val) async {
                          HapticService.light();
                          UserZoneConfig nextConfig;
                          if (val && _estimatedConfig != null) {
                            // Apply estimated config automatically
                            nextConfig = _estimatedConfig!.copyWith(
                              autoCalibrate: true,
                            );
                          } else {
                            nextConfig = zoneConfig.copyWith(
                              autoCalibrate: false,
                            );
                          }
                          await _saveConfig(nextConfig);
                        },
                      ),
                    ),
                  ],
                ),
                if (zoneConfig.autoCalibrate) ...[
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        color: _neonCyan,
                        size: 14,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Auto-Adaptive: Active'.tr(),
                        style: TextStyle(
                          color: _neonCyan,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Metric Selector Toggles
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMetricToggle('HR', 'Heart Rate'.tr()),
              const SizedBox(width: 8),
              _buildMetricToggle('PACE', 'Pace'.tr()),
              const SizedBox(width: 8),
              _buildMetricToggle('POWER', 'Power'.tr()),
            ],
          ),
          const SizedBox(height: 20),

          // Tachometer Dial Display
          Center(
            child: _ZoneTachometer(
              config: zoneConfig,
              metric: _activeMetric,
              selectedZoneIndex: _selectedZoneIndex,
              onZoneSelected: (index) {
                setState(() {
                  _selectedZoneIndex = index;
                });
              },
            ),
          ),
          const SizedBox(height: 24),

          // Zone Selector ChoiceChips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (index) {
              final isSelected = _selectedZoneIndex == index;
              final Color zoneColor = _getZoneColor(
                zoneConfig,
                _activeMetric,
                index,
              );
              return ChoiceChip(
                label: Text('Z${index + 1}'),
                selected: isSelected,
                selectedColor: zoneColor.withValues(alpha: 0.15),
                backgroundColor: Colors.white.withValues(alpha: 0.02),
                labelStyle: TextStyle(
                  color: isSelected ? zoneColor : _textMuted,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSelected
                        ? zoneColor.withValues(alpha: 0.5)
                        : Colors.white10,
                    width: 1.5,
                  ),
                ),
                onSelected: (selected) {
                  if (selected) {
                    HapticService.selection();
                    setState(() {
                      _selectedZoneIndex = index;
                    });
                  }
                },
              );
            }),
          ),
          const SizedBox(height: 20),

          // Dynamic Zone Detailed card
          _buildZoneDetailsCard(langCode),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMetricToggle(String metric, String label) {
    final active = _activeMetric == metric;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (val) {
        if (val) {
          HapticService.selection();
          setState(() {
            _activeMetric = metric;
            _selectedZoneIndex = 1; // reset to Zone 2 by default
          });
        }
      },
      selectedColor: _getMetricColor(metric).withValues(alpha: 0.2),
      backgroundColor: Colors.white.withValues(alpha: 0.03),
      labelStyle: TextStyle(
        color: active ? _getMetricColor(metric) : _textMuted,
        fontWeight: FontWeight.bold,
        fontSize: 11,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active
              ? _getMetricColor(metric).withValues(alpha: 0.4)
              : Colors.white10,
        ),
      ),
    );
  }

  Color _getMetricColor(String metric) {
    if (metric == 'HR') return _neonPink;
    if (metric == 'PACE') return _neonCyan;
    return _neonGold;
  }

  Color _getZoneColor(UserZoneConfig config, String metric, int index) {
    if (metric == 'HR') {
      return config.hrZones.length > index
          ? config.hrZones[index].color
          : Colors.grey;
    } else if (metric == 'PACE') {
      return config.paceZones.length > index
          ? config.paceZones[index].color
          : Colors.grey;
    } else {
      return config.cyclingPowerZones.length > index
          ? config.cyclingPowerZones[index].color
          : Colors.grey;
    }
  }

  Widget _buildZoneDetailsCard(String langCode) {
    final detail = _getZoneDetail(_activeMetric, _selectedZoneIndex, langCode);
    return TweenAnimationBuilder<double>(
      key: ValueKey('${_activeMetric}_$_selectedZoneIndex'),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      builder: (context, animValue, child) {
        return Opacity(
          opacity: animValue,
          child: Transform.translate(
            offset: Offset(0.0, (1.0 - animValue) * 12.0),
            child: CyraCard(
              elevation: CyraElevation.e2,
              glow: detail.color.withValues(alpha: 0.15),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: detail.color,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            detail.name.toUpperCase(),
                            style: TextStyle(
                              color: detail.color,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        detail.range,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 10),
                  Text(
                    'BENEFITS & PHYSIOLOGY'.tr().toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail.benefits,
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'RECOMMENDED WORKOUTS'.tr().toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail.workouts,
                    style: TextStyle(
                      color: detail.color.withValues(alpha: 0.95),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  _ZoneDetail _getZoneDetail(String metric, int index, String langCode) {
    final config = _profile!.zoneConfig;
    if (metric == 'HR') {
      final hz = config.hrZones.length > index
          ? config.hrZones[index]
          : HRZone(index + 1, 'Zone', 0, 0, Colors.grey);
      final csBenefits = [
        "Aktivní regenerace. Zlepšuje prokrvení svalů a urychluje odplavování metabolitů bez únavy.",
        "Aerobní vytrvalost. Zvyšuje hustotu mitochondrií, zlepšuje spalování tuků jako zdroje energie.",
        "Tempo zóna. Zvyšuje kapacitu glykogenu a trénuje tempo pro delší silniční závody.",
        "Laktátový práh (LTHR). Posouvá práh zakyselení, trénuje toleranci na laktát ve svalech.",
        "VO2 Max / Anaerobní kapacita. Maximalizuje spotřebu kyslíku, buduje špičkovou rychlost a sílu.",
      ];
      final deBenefits = [
        "Aktive Regeneration. Verbessert die Durchblutung und beschleunigt den Abbau von Stoffwechselprodukten.",
        "Grundlagenausdauer. Erhöht die Mitochondriendichte und verbessert die Fettverbrennung.",
        "Tempo-Zone. Verbessert die Glykogenkapazität und trainiert das Tempo für längere Straßenläufe.",
        "Laktatschwelle (LTHR). Verschiebt die Übersäuerungsschwelle und trainiert die Laktattoleranz.",
        "VO2 Max / Anaerobe Kapazität. Maximiert die Sauerstoffaufnahme, baut Höchstgeschwindigkeit auf.",
      ];
      final enBenefits = [
        "Active recovery. Promotes blood flow and speeds up clearance of metabolites without fatigue.",
        "Aerobic endurance. Increases mitochondrial density and optimizes fat oxidation.",
        "Tempo zone. Enhances glycogen storage capacity and trains pacing for longer road races.",
        "Lactate threshold (LTHR). Shifts the accumulation threshold and trains muscle lactate tolerance.",
        "VO2 Max / Anaerobic capacity. Maximizes oxygen uptake, builds peak racing speed and power.",
      ];
      final benefits = langCode == 'cs'
          ? csBenefits[index]
          : (langCode == 'de' ? deBenefits[index] : enBenefits[index]);

      final csWorkouts = [
        "Lehký klus, chůze, uvolňovací jízda na kole.",
        "Dlouhé souvislé běhy (LSD), lehký vytrvalostní běh.",
        "Tempové běhy (např. 2x 15 min), steady state trénink.",
        "Intervaly na laktátovém prahu (např. 4x 5 min s pauzou 2 min).",
        "Krátké intenzivní intervaly (např. 400m / 800m opakování).",
      ];
      final deWorkouts = [
        "Leichtes Traben, Gehen, lockeres Radfahren.",
        "Lange langsame Läufe (LSD), leichter Ausdauerlauf.",
        "Tempoläufe (z. B. 2x 15 Min), Steady-State-Training.",
        "Intervalle an der Laktatschwelle (z. B. 4x 5 Min mit 2 Min Pause).",
        "Kurze intensive Intervalle (z. B. 400m- / 800m-Wiederholungen).",
      ];
      final enWorkouts = [
        "Easy jog, walking, recovery bike spinning.",
        "Long slow distance (LSD) runs, easy endurance running.",
        "Tempo runs (e.g. 2x 15 min), steady state training.",
        "Lactate threshold intervals (e.g. 4x 5 min with 2 min recovery).",
        "Short high-intensity intervals (e.g. 400m / 800m repeats).",
      ];
      final workouts = langCode == 'cs'
          ? csWorkouts[index]
          : (langCode == 'de' ? deWorkouts[index] : enWorkouts[index]);

      return _ZoneDetail(
        name: hz.name,
        range: hz.hrRange,
        benefits: benefits,
        workouts: workouts,
        color: hz.color,
      );
    } else if (metric == 'PACE') {
      final pz = config.paceZones.length > index
          ? config.paceZones[index]
          : PaceZone(index + 1, 'Zone', 0, 0, Colors.grey);
      final csBenefits = [
        "Regenerační zóna. Velmi pomalé tempo zaměřené čistě na zotavení po těžkých dnech.",
        "Základní vytrvalost. Rozvíjí aerobní kapacitu a schopnost spalovat tuky při běhu.",
        "Tempová zóna. Trénuje běžce na tempo maratonu / půlmaratonu.",
        "Prahová zóna (Tempo/Práh). Zvyšuje rychlostní vytrvalost a posouvá laktátový práh.",
        "VO2 Max intervaly. Maximální úsilí pro zvýšení kardiovaskulární kapacity.",
      ];
      final deBenefits = [
        "Regenerationszone. Sehr langsames Tempo zur Erholung nach harten Tagen.",
        "Grundlagenausdauer. Entwickelt die aerobe Kapazität und Fettverbrennung.",
        "Tempo-Zone. Trainiert den Läufer auf das Marathon- / Halbmarathontempo.",
        "Schwellenwert-Zone. Erhöht die Tempohärte und verschiebt die Laktatschwelle.",
        "VO2-Max-Intervalle. Maximaler Einsatz zur Steigerung der kardiovaskulären Kapazität.",
      ];
      final enBenefits = [
        "Recovery zone. Very slow pacing focused entirely on recovery after high stress days.",
        "Base endurance. Develops aerobic capacity and fat adaptation during running.",
        "Tempo zone. Prepares runners for half-marathon and marathon pacing.",
        "Threshold zone. Improves speed endurance and elevates the lactate threshold.",
        "VO2 Max intervals. Maximal efforts to expand cardiovascular and aerobic ceiling.",
      ];
      final benefits = langCode == 'cs'
          ? csBenefits[index]
          : (langCode == 'de' ? deBenefits[index] : enBenefits[index]);

      final csWorkouts = [
        "Regenerační běhy, klusání pro radost.",
        "Obecná vytrvalost, dlouhé víkendové běhy.",
        "Běhy v maratonském tempu, tempová vytrvalost.",
        "Prahové běhy, tempové úseky (např. 3x 2 km).",
        "Rychlé opakované intervaly (např. 10x 400m).",
      ];
      final deWorkouts = [
        "Regenerative Läufe, lockeres Traben.",
        "Grundlagenläufe, lange Wochenendläufe.",
        "Läufe im Marathontempo, Tempodauerlauf.",
        "Schwellenläufe, Tempointervalle (z. B. 3x 2 km).",
        "Schnelle Wiederholungsintervalle (z. B. 10x 400m).",
      ];
      final enWorkouts = [
        "Recovery runs, casual jogging.",
        "General aerobic runs, long weekend runs.",
        "Marathon pace workouts, steady state runs.",
        "Threshold runs, tempo intervals (e.g. 3x 2 km).",
        "Fast repetition intervals (e.g. 10x 400m).",
      ];
      final workouts = langCode == 'cs'
          ? csWorkouts[index]
          : (langCode == 'de' ? deWorkouts[index] : enWorkouts[index]);

      return _ZoneDetail(
        name: pz.name,
        range: pz.paceRange,
        benefits: benefits,
        workouts: workouts,
        color: pz.color,
      );
    } else {
      final pw = config.cyclingPowerZones.length > index
          ? config.cyclingPowerZones[index]
          : PowerZone(index + 1, 'Zone', 0, 0, Colors.grey);
      final csBenefits = [
        "Aktivní regenerace. Velmi lehký tlak do pedálů pro vyplavení únavy.",
        "Vytrvalostní síla. Základ pro dlouhé hodiny v sedle a spalování tuků.",
        "Tempo výkon. Budování tempového výkonu a schopnosti snášet zátěž.",
        "Laktátový výkon (FTP). Zvyšování FTP výkonu pro časovky a kopce.",
        "VO2 Max výkon. Rozvoj maximálního anaerobního a aerobního výkonu.",
      ];
      final deBenefits = [
        "Aktive Erholung. Sehr leichter Druck auf die Pedale zum Abbau von Müdigkeit.",
        "Ausdauerkraft. Basis für lange Stunden im Sattel und Fettverbrennung.",
        "Tempolast. Aufbau der Tempoleistung und Belastungsverträglichkeit.",
        "Laktatleistung (FTP). Steigerung der FTP-Leistung für Zeitfahren und Berge.",
        "VO2-Max-Leistung. Entwicklung der maximalen anaeroben und aeroben Leistung.",
      ];
      final enBenefits = [
        "Active recovery. Very low resistance pedaling to flush lactic acid and fatigue.",
        "Endurance strength. The foundation for multi-hour rides and fat oxidation.",
        "Tempo output. Building sweet-spot and tempo capacity for sustained efforts.",
        "Lactate threshold (FTP). Raising FTP output for time trials and steep climbs.",
        "VO2 Max output. Expanding maximal aerobic power and high-end power capacity.",
      ];
      final benefits = langCode == 'cs'
          ? csBenefits[index]
          : (langCode == 'de' ? deBenefits[index] : enBenefits[index]);

      final csWorkouts = [
        "Lehké vyjetí, kadenční šlapání s nízkým odporem.",
        "Vytrvalostní vyjížďky, kopce v nízké intenzitě.",
        "Intervaly v tempu (např. 2x 20 min).",
        "Intervaly na úrovni FTP (např. 2x 10 min nebo sweet spot).",
        "Krátké výjezdy v maximálním úsilí (např. 5x 3 min).",
      ];
      final deWorkouts = [
        "Leichtes Ausrollen, Trittfrequenztraining mit geringem Widerstand.",
        "Ausdauerfahrten, Anstiege in niedriger Intensität.",
        "Intervalle im Tempo (z. B. 2x 20 Min).",
        "Intervalle an der FTP-Grenze (z. B. 2x 10 Min oder Sweet-Spot).",
        "Kurze Anstiege mit maximalem Einsatz (z. B. 5x 3 Min).",
      ];
      final enWorkouts = [
        "Easy recovery spin, high cadence low resistance.",
        "Base endurance rides, low-stress climbing.",
        "Tempo intervals (e.g. 2x 20 min).",
        "FTP/Threshold intervals (e.g. 2x 10 min, sweet spot).",
        "Short maximal VO2 Max repeats (e.g. 5x 3 min).",
      ];
      final workouts = langCode == 'cs'
          ? csWorkouts[index]
          : (langCode == 'de' ? deWorkouts[index] : enWorkouts[index]);

      return _ZoneDetail(
        name: pw.name,
        range: pw.powerRange,
        benefits: benefits,
        workouts: workouts,
        color: pw.color,
      );
    }
  }

  Widget _buildManualCalculatorsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Selector Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildTestChip('KARVONEN', 'Karvonen HRR'.tr()),
                const SizedBox(width: 8),
                _buildTestChip('LTHR', 'LTHR (Joe Friel)'.tr()),
                const SizedBox(width: 8),
                _buildTestChip('COOPER', 'Cooper 12-Min Test'.tr()),
                const SizedBox(width: 8),
                _buildTestChip('FTP', 'FTP (Power)'.tr()),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Inputs card
          CyraCard(
            elevation: CyraElevation.e2,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Threshold Parameter'.tr().toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter the test result value below to calibrate your zones.'
                      .tr(),
                  style: const TextStyle(color: _textMuted, fontSize: 10),
                ),
                const SizedBox(height: 20),

                // Render dynamic inputs
                ValueListenableBuilder<int>(
                  valueListenable: _slidersTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_selectedTest == 'KARVONEN') ...[
                        _buildSliderInput(
                          label: 'Max Heart Rate (HRmax)'.tr(),
                          value: _maxHR,
                          min: 100,
                          max: 220,
                          unit: 'bpm',
                          color: _neonPink,
                          onChanged: (v) {
                            _maxHR = v;
                            _slidersTick.value++;
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildSliderInput(
                          label: 'Resting Heart Rate (HRrest)'.tr(),
                          value: _restingHR,
                          min: 30,
                          max: 100,
                          unit: 'bpm',
                          color: _neonCyan,
                          onChanged: (v) {
                            _restingHR = v;
                            _slidersTick.value++;
                          },
                        ),
                      ] else if (_selectedTest == 'LTHR') ...[
                        _buildSliderInput(
                          label: 'Lactate Threshold HR (LTHR)'.tr(),
                          value: _lthrHR,
                          min: 100,
                          max: 200,
                          unit: 'bpm',
                          color: _neonPink,
                          onChanged: (v) {
                            _lthrHR = v;
                            _slidersTick.value++;
                          },
                        ),
                      ] else if (_selectedTest == 'COOPER') ...[
                        _buildSliderInput(
                          label: '12-Minute Distance'.tr(),
                          value: _cooperDistance,
                          min: 1000,
                          max: 5000,
                          unit: 'm',
                          color: _neonCyan,
                          onChanged: (v) {
                            _cooperDistance = v;
                            _slidersTick.value++;
                          },
                        ),
                      ] else ...[
                        // FTP
                        _buildSliderInput(
                          label: 'Functional Threshold Power (FTP)'.tr(),
                          value: _ftpPower,
                          min: 50,
                          max: 500,
                          unit: 'W',
                          color: _neonGold,
                          onChanged: (v) {
                            _ftpPower = v;
                            _slidersTick.value++;
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _calculateManualZones,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _neonCyan.withValues(alpha: 0.15),
                    foregroundColor: _neonCyan,
                    side: const BorderSide(color: _neonCyan),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  child: Text(
                    'Calculate Zones'.tr().toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Comparison / Result View if calculated
          if (_calculatedConfig != null) ...[
            _buildComparisonCard(),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  Widget _buildTestChip(String key, String label) {
    final active = _selectedTest == key;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (val) {
        if (val) {
          HapticService.selection();
          setState(() {
            _selectedTest = key;
            _calculatedConfig = null;
          });
        }
      },
      selectedColor: _neonCyan.withValues(alpha: 0.2),
      backgroundColor: Colors.white.withValues(alpha: 0.03),
      labelStyle: TextStyle(
        color: active ? _neonCyan : _textMuted,
        fontWeight: FontWeight.bold,
        fontSize: 11,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active ? _neonCyan.withValues(alpha: 0.4) : Colors.white10,
        ),
      ),
    );
  }

  Widget _buildSliderInput({
    required String label,
    required double value,
    required double min,
    required double max,
    required String unit,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: _textWhite,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${value.toStringAsFixed(0)} $unit',
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Semantics(
          label: 'Zone threshold value',
          child: AccessibleAdaptiveSlider(
            label: 'Zone threshold value',
            semanticFormatterCallback: (double v) =>
                v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
            activeColor: color,
            inactiveColor: Colors.white.withValues(alpha: 0.05),
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonCard() {
    final current = _profile!.zoneConfig;
    final calc = _calculatedConfig!;

    List<_ComparisonRow> rows = [];
    if (_selectedTest == 'KARVONEN' || _selectedTest == 'LTHR') {
      for (int i = 0; i < calc.hrZones.length; i++) {
        final curZone = current.hrZones.length > i ? current.hrZones[i] : null;
        final newZone = calc.hrZones[i];
        rows.add(
          _ComparisonRow(
            name: newZone.name,
            color: newZone.color,
            currentVal: curZone?.hrRange ?? '--',
            newVal: newZone.hrRange,
          ),
        );
      }
    } else if (_selectedTest == 'COOPER') {
      for (int i = 0; i < calc.paceZones.length; i++) {
        final curZone = current.paceZones.length > i
            ? current.paceZones[i]
            : null;
        final newZone = calc.paceZones[i];
        rows.add(
          _ComparisonRow(
            name: newZone.name,
            color: newZone.color,
            currentVal: curZone?.paceRange ?? '--',
            newVal: newZone.paceRange,
          ),
        );
      }
    } else {
      for (int i = 0; i < calc.cyclingPowerZones.length; i++) {
        final curZone = current.cyclingPowerZones.length > i
            ? current.cyclingPowerZones[i]
            : null;
        final newZone = calc.cyclingPowerZones[i];
        rows.add(
          _ComparisonRow(
            name: newZone.name,
            color: newZone.color,
            currentVal: curZone?.powerRange ?? '--',
            newVal: newZone.powerRange,
          ),
        );
      }
    }

    return CyraCard(
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'CALCULATED COMPARISON'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            role: SemanticsRole.table,
            container: true,
            explicitChildNodes: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  role: SemanticsRole.row,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Semantics(
                          role: SemanticsRole.columnHeader,
                          container: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Zone'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 7,
                        child: Semantics(
                          role: SemanticsRole.columnHeader,
                          container: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Current Zones'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 7,
                        child: Semantics(
                          role: SemanticsRole.columnHeader,
                          container: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Calculated Zones'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ...rows.map(
                  (r) => Semantics(
                    role: SemanticsRole.row,
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Semantics(
                            role: SemanticsRole.cell,
                            container: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6.0,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: r.color,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r.name,
                                      style: const TextStyle(
                                        color: _textWhite,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 7,
                          child: Semantics(
                            role: SemanticsRole.cell,
                            container: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6.0,
                              ),
                              child: Text(
                                r.currentVal,
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 10,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 7,
                          child: Semantics(
                            role: SemanticsRole.cell,
                            container: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6.0,
                              ),
                              child: Text(
                                r.newVal,
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CyraButton(
            label: 'Save & Apply'.tr().toUpperCase(),
            accent: _neonCyan,
            expand: true,
            onPressed: () => _saveConfig(calc),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryEstimatorTab() {
    if (_estimatedConfig == null) {
      return Center(
        child: Text(
          'No activity stream available yet'.tr(),
          style: const TextStyle(color: _textMuted, fontSize: 12),
        ),
      );
    }

    final cur = _profile!.zoneConfig;
    final est = _estimatedConfig!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header info
          Text(
            'HISTORICAL PROGRESS ESTIMATES'.tr(),
            style: TextStyle(
              color: _neonCyan,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The app analyzed your real training activity over the last 30 days and derived the following key parameters for your training zones.'
                .tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),

          // Peak Stats comparison cards
          _buildEstimateValueRow(
            label: 'Estimated Max HR',
            currentVal: '${cur.maxHeartRate} bpm',
            estimatedVal: '${est.maxHeartRate} bpm',
            color: _neonPink,
          ),
          const SizedBox(height: 12),
          _buildEstimateValueRow(
            label: 'Estimated Resting HR',
            currentVal: '${cur.restingHeartRate} bpm',
            estimatedVal: '${est.restingHeartRate} bpm',
            color: _neonCyan,
          ),
          const SizedBox(height: 12),
          _buildEstimateValueRow(
            label: 'Estimated LTHR',
            currentVal: '${(cur.maxHeartRate * 0.90).round()} bpm',
            estimatedVal: '${(est.maxHeartRate * 0.90).round()} bpm',
            color: _neonPurple,
          ),
          const SizedBox(height: 16),

          // Calibrate Button
          CyraCard(
            elevation: CyraElevation.e2,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Estimated from past 30 days'.tr().toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Do you want to apply these parameters and completely reconfigure your heart rate, pace and power zones based on real data?'
                      .tr(),
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 10,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
                CyraButton(
                  label: 'Recalibrate Now'.tr().toUpperCase(),
                  accent: _neonCyan,
                  expand: true,
                  onPressed: () => _saveConfig(est),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstimateValueRow({
    required String label,
    required String currentVal,
    required String estimatedVal,
    required Color color,
  }) {
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label.tr(),
            style: const TextStyle(
              color: _textWhite,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          Row(
            children: [
              Text(
                currentVal,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.arrow_forward_rounded,
                color: _textMuted,
                size: 14,
              ),
              const SizedBox(width: 12),
              Text(
                estimatedVal,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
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

class _ComparisonRow {
  final String name;
  final Color color;
  final String currentVal;
  final String newVal;
  const _ComparisonRow({
    required this.name,
    required this.color,
    required this.currentVal,
    required this.newVal,
  });
}

class _ZoneDetail {
  final String name;
  final String range;
  final String benefits;
  final String workouts;
  final Color color;

  const _ZoneDetail({
    required this.name,
    required this.range,
    required this.benefits,
    required this.workouts,
    required this.color,
  });
}

class _ZoneTachometer extends StatefulWidget {
  final UserZoneConfig config;
  final String metric;
  final int selectedZoneIndex;
  final ValueChanged<int> onZoneSelected;

  const _ZoneTachometer({
    required this.config,
    required this.metric,
    required this.selectedZoneIndex,
    required this.onZoneSelected,
  });

  @override
  State<_ZoneTachometer> createState() => _ZoneTachometerState();
}

class _ZoneTachometerState extends State<_ZoneTachometer> {
  bool _tachometerFocused = false;

  @override
  Widget build(BuildContext context) {
    const double size = 200.0;
    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_tachometerFocused != focused && mounted) {
          setState(() => _tachometerFocused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): DirectionalFocusIntent(
          TraversalDirection.left,
        ),
        SingleActivator(LogicalKeyboardKey.arrowRight): DirectionalFocusIntent(
          TraversalDirection.right,
        ),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
          onInvoke: (intent) {
            final step = intent.direction == TraversalDirection.right ? 1 : -1;
            HapticService.selection();
            widget.onZoneSelected(
              (widget.selectedZoneIndex + step).clamp(0, 4),
            );
            return null;
          },
        ),
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            HapticService.selection();
            widget.onZoneSelected((widget.selectedZoneIndex + 1) % 5);
            return null;
          },
        ),
      },
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: _tachometerFocused
              ? Border.all(color: const Color(0xFF0055CC), width: 2.5)
              : null,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final renderBox = context.findRenderObject() as RenderBox?;
            if (renderBox != null) {
              final localPos = details.localPosition;
              final w = renderBox.size.width;
              final h = renderBox.size.height;
              final center = Offset(w / 2, h / 2);
              final dx = localPos.dx - center.dx;
              final dy = localPos.dy - center.dy;
              double angle = math.atan2(dy, dx);
              double degrees = angle * 180 / math.pi;
              if (degrees < 0) {
                degrees += 360;
              }
              double normalized = degrees - 150;
              if (normalized < 0) {
                normalized += 360;
              }
              if (normalized <= 240) {
                int tappedIndex = (normalized / 48).floor();
                if (tappedIndex >= 0 && tappedIndex < 5) {
                  HapticService.selection();
                  widget.onZoneSelected(tappedIndex);
                }
              }
            }
          },
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: widget.selectedZoneIndex.toDouble()),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (context, animatedZoneIndex, child) {
              return RepaintBoundary(
                child: Semantics(
                  image: true,
                  label:
                      'Training zone tachometer chart: ${widget.metric} zone ${widget.selectedZoneIndex + 1}',
                  child: CustomPaint(
                    size: const Size(size, size),
                    painter: _ZoneTachometerPainter(
                      config: widget.config,
                      metric: widget.metric,
                      animatedZoneIndex: animatedZoneIndex,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ZoneTachometerPainter extends CustomPainter {
  final UserZoneConfig config;
  final String metric;
  final double animatedZoneIndex;

  _ZoneTachometerPainter({
    required this.config,
    required this.metric,
    required this.animatedZoneIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    // Draw the 5 arcs
    const double startAngleRad = 150 * math.pi / 180;
    const double sweepAngleRad = 48 * math.pi / 180;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12.0;

    for (int i = 0; i < 5; i++) {
      final isSelected = animatedZoneIndex.round() == i;
      final color = _getZoneColor(i);
      paint.color = isSelected ? color : color.withValues(alpha: 0.25);
      paint.strokeWidth = isSelected ? 16.0 : 10.0;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngleRad + i * sweepAngleRad + 0.02,
        sweepAngleRad - 0.04,
        false,
        paint,
      );
    }

    // Draw the center hub
    final hubPaint = Paint()
      ..color = AppTheme.primaryLightGray
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 18, hubPaint);

    final hubBorderPaint = Paint()
      ..color = _getZoneColor(animatedZoneIndex.round()).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(center, 18, hubBorderPaint);

    // Draw the pointer needle
    final double targetAngleDeg = 150 + animatedZoneIndex * 48 + 24;
    final double targetAngleRad = targetAngleDeg * math.pi / 180;

    final needlePaint = Paint()
      ..color = _getZoneColor(animatedZoneIndex.round())
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.0;

    final needleLength = radius - 15;
    final needleEnd = Offset(
      center.dx + needleLength * math.cos(targetAngleRad),
      center.dy + needleLength * math.sin(targetAngleRad),
    );
    canvas.drawLine(center, needleEnd, needlePaint);

    // Draw text inside the hub
    final textPainter = _cachedTextPainter(
      'Z${animatedZoneIndex.round() + 1}',
      TextStyle(
        color: _getZoneColor(animatedZoneIndex.round()),
        fontSize: 10,
        fontWeight: FontWeight.bold,
        fontFamily: 'Roboto',
      ),
    );
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );

    // Draw active value in the center bottom
    final activeValue = _getActiveValue(animatedZoneIndex.round());
    final valuePainter = _cachedTextPainter(
      activeValue,
      const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w900,
        fontFamily: 'Roboto',
      ),
    );
    valuePainter.paint(
      canvas,
      Offset(center.dx - valuePainter.width / 2, center.dy + 35),
    );

    // Label below value
    final labelPainter = _cachedTextPainter(
      metric == 'HR'
          ? 'bpm'
          : (metric == 'PACE' ? UnitPreferencesService.instance.paceUnit : 'W'),
      const TextStyle(
        color: Colors.white54,
        fontSize: 9,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
    labelPainter.paint(
      canvas,
      Offset(center.dx - labelPainter.width / 2, center.dy + 52),
    );
  }

  static final Map<String, TextPainter> _textPainterCache =
      <String, TextPainter>{};

  static TextPainter _cachedTextPainter(String text, TextStyle style) {
    final key =
        '$text|${style.color?.toARGB32()}|${style.fontSize}|${style.fontWeight?.value}|${style.letterSpacing}|${style.fontFamily}';
    final existing = _textPainterCache[key];
    if (existing != null) return existing;
    if (_textPainterCache.length > 96) {
      _textPainterCache.clear();
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    _textPainterCache[key] = tp;
    return tp;
  }

  Color _getZoneColor(int index) {
    if (metric == 'HR') {
      return config.hrZones.length > index
          ? config.hrZones[index].color
          : Colors.grey;
    } else if (metric == 'PACE') {
      return config.paceZones.length > index
          ? config.paceZones[index].color
          : Colors.grey;
    } else {
      return config.cyclingPowerZones.length > index
          ? config.cyclingPowerZones[index].color
          : Colors.grey;
    }
  }

  String _getActiveValue(int index) {
    if (metric == 'HR') {
      return config.hrZones.length > index
          ? config.hrZones[index].hrRange
          : '--';
    } else if (metric == 'PACE') {
      return config.paceZones.length > index
          ? config.paceZones[index].paceRange
          : '--';
    } else {
      return config.cyclingPowerZones.length > index
          ? config.cyclingPowerZones[index].powerRange
          : '--';
    }
  }

  @override
  bool shouldRepaint(covariant _ZoneTachometerPainter oldDelegate) {
    return oldDelegate.config != config ||
        oldDelegate.metric != metric ||
        oldDelegate.animatedZoneIndex != animatedZoneIndex;
  }
}
