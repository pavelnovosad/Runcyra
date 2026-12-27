import '../../services/crash_reporting_service.dart';
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../localization/app_strings.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/haptic_service.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../models/game_mode_athlete.dart';
import '../../services/game_mode_service.dart';
import '../../services/training/training_service.dart';
import '../../services/training/vo2max_estimation_service.dart';
import '../../services/wellness/whoop_biometrics_engine_service.dart';
import '../game_mode/talent_tree_screen.dart';
import '../../theme/app_theme.dart';

// Individual wellness screen imports
import 'altitude_acclimatization_screen.dart';
import 'cgm_glucose_screen.dart';
import 'circadian_optimizer_screen.dart';
import 'cognitive_reflex_screen.dart';
import 'cryo_thermal_recovery_screen.dart';
import 'digital_wellness_screen.dart';
import 'gym_anatomy_atlas_screen.dart';
import 'hrv_breathing_screen.dart';
import 'hrv_trend_analysis_screen.dart';
import 'hydration_optimizer_screen.dart';
import 'leg_stiffness_optimizer_screen.dart';
import 'metabolic_zones_screen.dart';
import 'sensor_fusion_screen.dart';
import 'stroop_test_screen.dart';
import 'sweat_sodium_screen.dart';
import 'vo2_max_estimator_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

class LabModule {
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final String category; // 'physiological', 'neuro', 'biometrics', 'gear'
  final bool isSimulated;
  final Widget Function(BuildContext) builder;

  const LabModule({
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.category,
    this.isSimulated = true,
    required this.builder,
  });
}

Vo2TrendSummary _buildLabsVo2SummaryIsolate(
  ({
    List<TrainingSession> activities,
    DateTime referenceDate,
    Vo2TrendRange range,
    UserProfile? profile,
  })
  args,
) {
  return Vo2MaxEstimationService().buildSummary(
    activities: args.activities,
    referenceDate: args.referenceDate,
    range: args.range,
    profile: args.profile,
  );
}

class ScientificLabsScreen extends StatefulWidget {
  final bool showBackButton;
  const ScientificLabsScreen({super.key, this.showBackButton = true});

  @override
  State<ScientificLabsScreen> createState() => _ScientificLabsScreenState();
}

class _ScientificLabsScreenState extends State<ScientificLabsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  String _searchQueryLower = '';
  List<LabModule>? _cachedFilteredModules;
  String _cachedFilterKey = '';
  String _cachedFilterLocale = '';
  Set<String>? _cachedPinnedRef;
  int _cachedPinnedLen = -1;
  String _selectedCategory =
      'all'; // 'all', 'physiological', 'neuro', 'biometrics', 'gear'
  Set<String> _pinnedModuleTitles = {};
  bool _isArchiveExpanded = false;
  UserProfile? _profile;
  List<TrainingSession> _sessions = const <TrainingSession>[];
  WhoopBiometricsSnapshot? _biometrics;
  Vo2TrendSummary? _vo2Summary;

  @override
  void initState() {
    super.initState();
    _loadPins();
    unawaited(_loadLiveMetrics());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLiveMetrics() async {
    final profileFuture = UserProfileService().getProfile().then<UserProfile?>(
      (v) => v,
      onError: (Object e, StackTrace st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'scientific_labs_screen_error',
          ),
        );
        return null;
      },
    );
    final sessionsFuture = TrainingService().getAllTrainingSessions().then(
      (v) => v,
      onError: (Object e, StackTrace st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'scientific_labs_screen_error',
          ),
        );
        return const <TrainingSession>[];
      },
    );
    final biometricsFuture = WhoopBiometricsEngineService.instance
        .buildLiveSnapshot()
        .then<WhoopBiometricsSnapshot?>(
          (v) => v,
          onError: (Object e, StackTrace st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'scientific_labs_screen_error',
              ),
            );
            return null;
          },
        );

    final profile = await profileFuture;
    final sessions = await sessionsFuture;
    final biometrics = await biometricsFuture;

    Vo2TrendSummary? vo2;
    if (sessions.isNotEmpty) {
      try {
        final args = (
          activities: sessions,
          referenceDate: DateTime.now(),
          range: Vo2TrendRange.quarter,
          profile: profile,
        );
        vo2 = sessions.length >= 10
            ? await compute(_buildLabsVo2SummaryIsolate, args)
            : _buildLabsVo2SummaryIsolate(args);
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'scientific_labs_screen_error',
          ),
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _profile = profile;
      _sessions = sessions;
      _biometrics = biometrics;
      _vo2Summary = vo2;
    });
  }

  Future<void> _loadPins() async {
    final prefs = await SharedPreferences.getInstance();
    final pins = prefs.getStringList('scientific_labs_pinned_titles') ?? [];
    if (mounted) {
      setState(() {
        _pinnedModuleTitles = pins.toSet();
      });
    }
  }

  Future<void> _togglePin(String title) async {
    HapticService.light();
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_pinnedModuleTitles.contains(title)) {
        _pinnedModuleTitles.remove(title);
      } else {
        _pinnedModuleTitles.add(title);
      }
    });
    await prefs.setStringList(
      'scientific_labs_pinned_titles',
      _pinnedModuleTitles.toList(),
    );
  }

  List<LabModule> _getModules(BuildContext context) {
    return [
      LabModule(
        title: 'Altitude Acclimatization',
        description:
            'Evaluate oxygen saturation and adaptation to higher altitudes.',
        icon: Icons.terrain_rounded,
        accent: const Color(0xFFF59E0B),
        category: 'physiological',
        builder: (context) => const AltitudeAcclimatizationScreen(),
      ),
      LabModule(
        title: 'Talent RPG Tree',
        description:
            'Unlock unique physiological, metabolic, and mental passive/active traits.',
        icon: Icons.account_tree_rounded,
        accent: const Color(0xFFFFB703),
        category: 'neuro',
        builder: (context) => const TalentTreeScreenLoader(),
      ),
      LabModule(
        title: 'CGM Glucose Dashboard',
        description:
            'Continuous Glucose Monitor data, stability scoring, and metabolic response.',
        icon: Icons.sensors_rounded,
        accent: const Color(0xFF14B8A6),
        category: 'biometrics',
        builder: (context) => const CgmGlucoseScreen(),
      ),
      LabModule(
        title: 'Circadian Optimizer',
        description:
            'Optimize sleep-wake cycles based on natural light and biometrics.',
        icon: Icons.wb_sunny_rounded,
        accent: const Color(0xFFEAB308),
        category: 'neuro',
        builder: (context) => const CircadianOptimizerScreen(),
      ),
      LabModule(
        title: 'Cognitive Reflex Test',
        description: 'Measure response times and visual processing speed.',
        icon: Icons.bolt_rounded,
        accent: const Color(0xFFFFB100),
        category: 'neuro',
        builder: (context) => const CognitiveReflexScreen(),
      ),
      LabModule(
        title: 'Cryo & Thermal Recovery',
        description:
            'Simulate recovery speed after cold plunges or sauna exposure.',
        icon: Icons.ac_unit_rounded,
        accent: const Color(0xFF0EA5E9),
        category: 'physiological',
        builder: (context) => const CryoThermalRecoveryScreen(),
      ),
      LabModule(
        title: 'Digital Wellness',
        description:
            'Analyze blue-light exposure, screen time, and nervous system strain.',
        icon: Icons.phonelink_setup_rounded,
        accent: const Color(0xFF14B8A6),
        category: 'neuro',
        builder: (context) => const DigitalWellnessScreen(),
      ),
      LabModule(
        title: 'Gym Anatomy Atlas',
        description:
            '3D musculoskeletal anatomy map showing real-time muscle activation.',
        icon: Icons.accessibility_new_rounded,
        accent: const Color(0xFF6366F1),
        category: 'gear',
        builder: (context) => const GymAnatomyAtlasScreen(),
      ),
      LabModule(
        title: 'HRV Resonant Breathing',
        description:
            'Interactive biofeedback pacer to align heart rate with respiration.',
        icon: Icons.bubble_chart_rounded,
        accent: const Color(0xFF00E0FF),
        category: 'neuro',
        builder: (context) => const HrvBreathingScreen(),
      ),
      LabModule(
        title: 'HRV Trend Analysis',
        description:
            'Long-term heart rate variability trend and recovery analysis.',
        icon: Icons.show_chart_rounded,
        accent: const Color(0xFFF43F5E),
        category: 'neuro',
        builder: (context) => const HrvTrendAnalysisScreen(),
      ),
      LabModule(
        title: 'Hydration Optimizer',
        description:
            'Real-time monitoring of fluid loss and electrolyte balance.',
        icon: Icons.opacity_rounded,
        accent: const Color(0xFF3B82F6),
        category: 'biometrics',
        builder: (context) => const HydrationOptimizerScreen(),
      ),
      LabModule(
        title: 'Leg Stiffness Optimizer',
        description:
            'Calculate reactive strength index and leg spring stiffness.',
        icon: Icons.vertical_align_bottom_rounded,
        accent: const Color(0xFFEF4444),
        category: 'gear',
        builder: (context) => const LegStiffnessOptimizerScreen(),
      ),
      LabModule(
        title: 'Metabolic Zones Analyzer',
        description:
            'Delineate Zone 2 and Zone 5 boundaries to optimize fat oxidation.',
        icon: Icons.query_stats_rounded,
        accent: const Color(0xFF10B981),
        category: 'physiological',
        builder: (context) => const MetabolicZonesScreen(),
      ),
      LabModule(
        title: 'Sensor Fusion Engine',
        description:
            'Unify telemetry feeds from continuous sensors into a single bio-signal.',
        icon: Icons.leak_add_rounded,
        accent: const Color(0xFF3B82F6),
        category: 'biometrics',
        builder: (context) => const SensorFusionScreen(),
      ),
      LabModule(
        title: 'Stroop Test',
        description:
            'Interactive cognitive conflict resolution test under stress.',
        icon: Icons.g_translate_rounded,
        accent: const Color(0xFFEF4444),
        category: 'neuro',
        builder: (context) => StroopTestScreen(
          onTestComplete: (score) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Test complete! Score: {score}'.trWith({
                    'score': score,
                  }, context),
                ),
                backgroundColor: const Color(0xFF00E0FF),
              ),
            );
          },
        ),
      ),
      LabModule(
        title: 'Sweat Sodium Lab',
        description: 'Model fluid osmolarity and target sodium replenishment.',
        icon: Icons.opacity_rounded,
        accent: const Color(0xFFEAB308),
        category: 'physiological',
        builder: (context) => const SweatSodiumScreen(),
      ),
      LabModule(
        title: 'VO2 Max Estimator',
        description:
            'Estimate maximum volume of oxygen consumed during intense activity.',
        icon: Icons.speed_rounded,
        accent: const Color(0xFF00E0FF),
        category: 'physiological',
        builder: (context) => const Vo2MaxEstimatorScreen(),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final allModules = _getModules(context);

    // Sort pinned to the top, then alphabetically
    final sortedModules = List<LabModule>.from(allModules)
      ..sort((a, b) {
        final aPinned = _pinnedModuleTitles.contains(a.title);
        final bPinned = _pinnedModuleTitles.contains(b.title);
        if (aPinned && !bPinned) return -1;
        if (!aPinned && bPinned) return 1;
        return a.title.compareTo(b.title);
      });

    // Filter modules (memoized by category, query, pins, and locale)
    final localeCode = Localizations.maybeLocaleOf(context)?.toString() ?? '';
    final filterKey = '$_selectedCategory|$_searchQueryLower';
    final List<LabModule> filteredModules;
    if (_cachedFilteredModules != null &&
        _cachedFilterKey == filterKey &&
        _cachedFilterLocale == localeCode &&
        identical(_cachedPinnedRef, _pinnedModuleTitles) &&
        _cachedPinnedLen == _pinnedModuleTitles.length) {
      filteredModules = _cachedFilteredModules!;
    } else {
      filteredModules = sortedModules.where((module) {
        final matchesCategory =
            _selectedCategory == 'all' || module.category == _selectedCategory;
        if (!matchesCategory) return false;
        if (_searchQueryLower.isEmpty) return true;
        return module.title.toLowerCase().contains(_searchQueryLower) ||
            module.description.toLowerCase().contains(_searchQueryLower);
      }).toList();
      _cachedFilteredModules = filteredModules;
      _cachedFilterKey = filterKey;
      _cachedFilterLocale = localeCode;
      _cachedPinnedRef = _pinnedModuleTitles;
      _cachedPinnedLen = _pinnedModuleTitles.length;
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Apple Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  if (widget.showBackButton) ...[
                    Tooltip(
                      message: 'Back'.tr(context),
                      child: CyraFocusableTap(
                        semanticLabel: 'Back'.tr(context),
                        onTap: () {
                          HapticService.selection();
                          Navigator.pop(context);
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C1C1E),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                              width: 0.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 1,
                          child: Text(
                            'Scientific Labs'.tr(context),
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                        Text(
                          '${filteredModules.length} ${'specialized modules'.tr(context)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.5),
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Apple Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primaryLightGray,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
                ),
                child: Semantics(
                  label: 'Search modules...'.tr(context),
                  textField: true,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      _searchDebounce?.cancel();
                      if (val.isEmpty) {
                        if (_searchQuery.isNotEmpty) {
                          setState(() {
                            _searchQuery = '';
                            _searchQueryLower = '';
                          });
                        }
                        return;
                      }
                      _searchDebounce = Timer(
                        const Duration(milliseconds: 180),
                        () {
                          if (!mounted || val == _searchQuery) return;
                          setState(() {
                            _searchQuery = val;
                            _searchQueryLower = val.toLowerCase();
                          });
                        },
                      );
                    },
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 12,
                      ),
                      hintText: 'Search modules...'.tr(context),
                      hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Colors.white.withValues(alpha: 0.45),
                        size: 18,
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Tooltip(
                            message: 'Clear search'.tr(context),
                            child: CyraFocusableTap(
                              semanticLabel: 'Clear search'.tr(context),
                              onTap: () {
                                HapticService.light();
                                _searchDebounce?.cancel();
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _searchQueryLower = '';
                                });
                              },
                              child: Icon(
                                Icons.cancel_rounded,
                                color: Colors.white.withValues(alpha: 0.5),
                                size: 16,
                              ),
                            ),
                          );
                        },
                      ),
                      suffixIconConstraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ),

            // Horizontal Category Filter
            _buildCategoryFilters(),

            // Grid or 4 Clinical Pillars view
            Expanded(
              child: (_searchQuery.isEmpty && _selectedCategory == 'all')
                  ? _buildPillarsAndArchiveView(allModules, filteredModules)
                  : (filteredModules.isEmpty
                        ? Center(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                'No modules found matching filters.'.tr(
                                  context,
                                ),
                                style: const TextStyle(color: Colors.white38),
                              ),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 0.90,
                                ),
                            itemCount: filteredModules.length,
                            itemBuilder: (context, index) {
                              final module = filteredModules[index];
                              final isPinned = _pinnedModuleTitles.contains(
                                module.title,
                              );
                              return _buildModuleCard(module, isPinned);
                            },
                          )),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillarsAndArchiveView(
    List<LabModule> allModules,
    List<LabModule> filteredModules,
  ) {
    final pinnedModules = allModules
        .where((m) => _pinnedModuleTitles.contains(m.title))
        .toList();

    final hasBio = _biometrics != null && _biometrics!.hasSufficientData;
    final vo2Text =
        _vo2Summary?.hasData == true && _vo2Summary!.currentVo2max != null
        ? '${_vo2Summary!.currentVo2max!.toStringAsFixed(1)} ml/kg'
        : '—';
    final z2Text =
        (_profile != null && _profile!.zoneConfig.hrZones.length >= 2)
        ? '${_profile!.zoneConfig.hrZones[1].maxBpm} bpm'
        : '—';
    final hrvText = hasBio && _biometrics!.todayHrv > 0
        ? '${_biometrics!.todayHrv.round()} ms'
        : '—';
    final rhrText = hasBio && _biometrics!.todayRhr > 0
        ? '${_biometrics!.todayRhr.round()} bpm'
        : '—';
    final sleepMins = _biometrics?.actualSleepMinutes ?? 0;
    final sleepText = hasBio && sleepMins > 0
        ? '${sleepMins ~/ 60}h ${(sleepMins % 60).toString().padLeft(2, '0')}m'
        : '—';

    int? latestGct;
    int? latestPower;
    for (final session in _sessions) {
      latestGct ??= session.groundContactTimeMs;
      latestPower ??= session.avgPower;
      if (latestGct != null && latestPower != null) break;
    }
    final strainText = hasBio && _biometrics!.dayStrain > 0
        ? _biometrics!.dayStrain.toStringAsFixed(1)
        : '—';

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, _isArchiveExpanded ? 14 : 32),
          sliver: SliverList.list(
            children: [
              // Pinned Modules Quick Carousel (if any)
              if (pinnedModules.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.push_pin_rounded,
                        color: Color(0xFFFFB703),
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Připnuté laboratoře'.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFFFFB703),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: pinnedModules.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final module = pinnedModules[index];
                      return SizedBox(
                        width: 160,
                        child: _buildModuleCard(module, true),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Section Title: 4 Clinical Athletic Pillars
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '4 KLINICKÉ PILÍŘE VÝKONU',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Specializovaná sportovní diagnostika',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E22),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.6,
                      ),
                    ),
                    child: Text(
                      (hasBio || _sessions.isNotEmpty)
                          ? 'OSOBNÍ TELEMETRIE'
                          : 'ČEKÁ NA DATA',
                      style: TextStyle(
                        color: (hasBio || _sessions.isNotEmpty)
                            ? const Color(0xFF30D158)
                            : Colors.white54,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Pillar 1: Kardio & Metabolismus
              _buildClinicalPillarCard(
                title: 'Kardio & Metabolismus',
                subtitle:
                    'VO2 Max, ventilační prahy (VT1/VT2) a energetický metabolismus',
                icon: Icons.monitor_heart_rounded,
                accent: const Color(0xFFFF5E3A),
                metrics: [
                  (label: 'VO2 MAX', value: vo2Text),
                  (label: 'TRÉNINKY', value: '${_sessions.length}'),
                  (label: 'Z2 STROP', value: z2Text),
                ],
                actions: [
                  (
                    title: 'VO2 Max Odhadce',
                    icon: Icons.speed_rounded,
                    builder: (ctx) => const Vo2MaxEstimatorScreen(),
                  ),
                  (
                    title: 'Metabolické Zóny',
                    icon: Icons.query_stats_rounded,
                    builder: (ctx) => const MetabolicZonesScreen(),
                  ),
                  (
                    title: 'Aklimatizace na výšku',
                    icon: Icons.terrain_rounded,
                    builder: (ctx) => const AltitudeAcclimatizationScreen(),
                  ),
                ],
              ),

              // Pillar 2: Regenerace & Autonomní NS
              _buildClinicalPillarCard(
                title: 'Regenerace & Autonomní NS',
                subtitle:
                    'Parasympatická rovnováha, dechové biofeedbacky a cirkadiánní rytmus',
                icon: Icons.spa_rounded,
                accent: const Color(0xFF30D158),
                metrics: [
                  (label: 'HRV rMSSD', value: hrvText),
                  (label: 'KLIDOVÝ TEP', value: rhrText),
                  (label: 'SPÁNEK', value: sleepText),
                ],
                actions: [
                  (
                    title: 'HRV Dechové Biofeedback',
                    icon: Icons.self_improvement_rounded,
                    builder: (ctx) => const HrvBreathingScreen(),
                  ),
                  (
                    title: 'HRV Trendy & ANS',
                    icon: Icons.insights_rounded,
                    builder: (ctx) => const HrvTrendAnalysisScreen(),
                  ),
                  (
                    title: 'Cirkadiánní Rytmus',
                    icon: Icons.bedtime_rounded,
                    builder: (ctx) => const CircadianOptimizerScreen(),
                  ),
                ],
              ),

              // Pillar 3: Hydratace & Termoregulace
              _buildClinicalPillarCard(
                title: 'Hydratace & Termoregulace',
                subtitle:
                    'Sodíková ztráta, iontová rovnováha, CGM glukóza a termoregulace',
                icon: Icons.water_drop_rounded,
                accent: const Color(0xFF0A84FF),
                metrics: const [
                  (label: 'SODÍK V POTU', value: '—'),
                  (label: 'ZTRÁTA POTU', value: '—'),
                  (label: 'GLYKÉMIE', value: '—'),
                ],
                actions: [
                  (
                    title: 'Potní Sodíkový Test',
                    icon: Icons.water_drop_rounded,
                    builder: (ctx) => const SweatSodiumScreen(),
                  ),
                  (
                    title: 'Optimalizátor Hydratace',
                    icon: Icons.opacity_rounded,
                    builder: (ctx) => const HydrationOptimizerScreen(),
                  ),
                  (
                    title: 'CGM Glukóza',
                    icon: Icons.sensors_rounded,
                    builder: (ctx) => const CgmGlucoseScreen(),
                  ),
                  (
                    title: 'Kryo & Termo Regenerace',
                    icon: Icons.ac_unit_rounded,
                    builder: (ctx) => const CryoThermalRecoveryScreen(),
                  ),
                ],
              ),

              // Pillar 4: Biomechanika & Svalová dynamika
              _buildClinicalPillarCard(
                title: 'Biomechanika & Svaly',
                subtitle:
                    'Biomechanická dynamika, doba kontaktu se zemí, výkon a denní zátěž',
                icon: Icons.directions_run_rounded,
                accent: const Color(0xFFBF5AF2),
                metrics: [
                  (
                    label: 'KONTAKT SE ZEMÍ',
                    value: latestGct != null ? '$latestGct ms' : '—',
                  ),
                  (
                    label: 'VÝKON (AVG)',
                    value: latestPower != null ? '$latestPower W' : '—',
                  ),
                  (label: 'DENNÍ ZÁTĚŽ', value: strainText),
                ],
                actions: [
                  (
                    title: 'Tuhost nohou (Kleg)',
                    icon: Icons.fitness_center_rounded,
                    builder: (ctx) => const LegStiffnessOptimizerScreen(),
                  ),
                  (
                    title: 'Atlas svalů a posilovny',
                    icon: Icons.accessibility_new_rounded,
                    builder: (ctx) => const GymAnatomyAtlasScreen(),
                  ),
                  (
                    title: 'Senzory a telemetrie',
                    icon: Icons.leak_add_rounded,
                    builder: (ctx) => const SensorFusionScreen(),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Archive Collapsible Header Button
              Material(
                color: Colors.transparent,
                child: Semantics(
                  expanded: _isArchiveExpanded,
                  child: InkWell(
                    onTap: () {
                      HapticService.selection();
                      setState(() {
                        _isArchiveExpanded = !_isArchiveExpanded;
                      });
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLightGray,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.science_outlined,
                              color: Colors.white70,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isArchiveExpanded
                                      ? 'Sbalit vědecký archiv'
                                      : 'Vědecký archiv (${allModules.length} modulů)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 1.5),
                                Text(
                                  _isArchiveExpanded
                                      ? 'Kliknutím skryjete rozšířenou knihovnu'
                                      : 'Experimentální, kognitivní a doplňkové laboratoře',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            _isArchiveExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: Colors.white54,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Expanded Archive Modules Grid
            ],
          ),
        ),
        if (_isArchiveExpanded)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.90,
              ),
              itemCount: allModules.length,
              itemBuilder: (context, index) {
                final module = allModules[index];
                final isPinned = _pinnedModuleTitles.contains(module.title);
                return _buildModuleCard(module, isPinned);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildClinicalPillarCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required List<({String label, String value})> metrics,
    required List<
      ({String title, IconData icon, Widget Function(BuildContext) builder})
    >
    actions,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Center(child: Icon(icon, color: accent, size: 16)),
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
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 11,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Telemetry Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E22),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.05),
                width: 0.6,
              ),
            ),
            child: Row(
              children: [
                for (int i = 0; i < metrics.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metrics[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          metrics[i].value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Action Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: actions.map((act) {
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticService.selection();
                    Navigator.push(
                      context,
                      cyraPageRoute(
                        routeName:
                            '/lab_${act.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
                        title: act.title,
                        builder: act.builder,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.22),
                        width: 0.6,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(act.icon, size: 12, color: accent),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            act.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String key, String label) {
    final isSelected = _selectedCategory == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: CyraFocusableTap(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          setState(() {
            _selectedCategory = key;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : AppTheme.primaryLightGray,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected
                  ? Colors.black
                  : Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters() {
    final categories = [
      (key: 'all', label: 'All'.tr(context)),
      (key: 'physiological', label: 'Diagnostics'.tr(context)),
      (key: 'neuro', label: 'Neuro & Cog'.tr(context)),
      (key: 'biometrics', label: 'Biometrics'.tr(context)),
      (key: 'gear', label: 'Physics & Gear'.tr(context)),
    ];

    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          return _buildCategoryChip(cat.key, cat.label);
        },
      ),
    );
  }

  Widget _buildModuleCard(LabModule module, bool isPinned) {
    return _PressableLabCard(
      onTap: () {
        HapticService.selection();
        Navigator.push(
          context,
          cyraPageRoute(
            routeName:
                '/lab_${module.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
            title: module.title,
            builder: module.builder,
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.primaryLightGray,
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
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: module.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(module.icon, color: module.accent, size: 18),
                ),
                const SizedBox(width: 6),
                if (module.isSimulated)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD60A).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(
                            0xFFFFD60A,
                          ).withValues(alpha: 0.45),
                          width: 0.6,
                        ),
                      ),
                      child: const Text(
                        'Simulace',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFFFD60A),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                Semantics(
                  container: true,
                  button: true,
                  label: isPinned
                      ? '${'Unpin'.tr()}: ${module.title}'
                      : '${'Pin'.tr()}: ${module.title}',
                  excludeSemantics: true,
                  onTap: () => _togglePin(module.title),
                  child: CyraFocusableTap(
                    semanticLabel: isPinned
                        ? '${'Unpin'.tr()}: ${module.title}'
                        : '${'Pin'.tr()}: ${module.title}',
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _togglePin(module.title),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.centerRight,
                      child: Icon(
                        isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        color: isPinned
                            ? const Color(0xFFFFB703)
                            : Colors.white.withValues(alpha: 0.25),
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    module.title.tr(context),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Text(
                      module.description.tr(context),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E22),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    module.category.toUpperCase().tr(context),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      fontFeatures: const <ui.FontFeature>[
                        ui.FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white.withValues(alpha: 0.25),
                  size: 11,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PressableLabCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _PressableLabCard({required this.child, required this.onTap});

  @override
  State<_PressableLabCard> createState() => _PressableLabCardState();
}

class _PressableLabCardState extends State<_PressableLabCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class TalentTreeScreenLoader extends StatefulWidget {
  const TalentTreeScreenLoader({super.key});

  @override
  State<TalentTreeScreenLoader> createState() => _TalentTreeScreenLoaderState();
}

class _TalentTreeScreenLoaderState extends State<TalentTreeScreenLoader> {
  GameModeAthlete? _athlete;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAthlete();
  }

  Future<void> _loadAthlete() async {
    try {
      final athlete = await GameModeService().getAthlete(
        profileName: 'Athlete',
      );
      if (mounted) {
        setState(() {
          _athlete = athlete;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              color: const Color(0xFFFFB703),
              semanticsLabel: 'Loading'.tr(),
            ),
          ),
        ),
      );
    }
    if (_athlete == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Text(
              'Error loading athlete'.tr(context),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      );
    }
    return TalentTreeScreen(athlete: _athlete!);
  }
}
