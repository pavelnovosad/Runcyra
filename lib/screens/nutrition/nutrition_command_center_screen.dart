import '../../widgets/common/apple_metric_score_card.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/nutrition_command_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/nutrition_command_service.dart';
import '../../services/nutrition/smart_hydration_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import 'glucose_command_center_screen.dart';

class NutritionCommandCenterScreen extends StatefulWidget {
  const NutritionCommandCenterScreen({super.key, required this.onOpenLog});

  final VoidCallback onOpenLog;

  @override
  State<NutritionCommandCenterScreen> createState() =>
      _NutritionCommandCenterScreenState();
}

class _NutritionCommandCenterScreenState
    extends State<NutritionCommandCenterScreen> {
  final NutritionCommandService _service = NutritionCommandService();

  NutritionCommandSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(forceRefresh: forceRefresh);
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.fuelScore ?? 0);

    return AppSectionScaffold(
      variant: AppBackgroundVariant.nutrition,
      hueShift: 0.18,
      onRefresh: () => _load(forceRefresh: true),
      body: SafeArea(
        child: _isLoading
            ? const CyraSkeletonList(count: 5)
            : RefreshIndicator(
                onRefresh: () => _load(forceRefresh: true),
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 16),
                    if (snapshot != null) ...[
                      _buildHero(snapshot, accent),
                      const SizedBox(height: 18),
                      _buildQuickActions(),
                      const SizedBox(height: 18),
                      _buildMetrics(snapshot),
                      const SizedBox(height: 18),
                      _buildTimingGrid(snapshot),
                      const SizedBox(height: 18),
                      _buildCompliance(snapshot),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        _ghostButton(
          icon: Icons.arrow_back_rounded,
          label: 'Back'.tr(),
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        Flexible(
          child: Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'Nutrition Dashboard'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const Spacer(),
        CyraRefreshButton(
          onRefresh: () => _load(forceRefresh: true),
          visualSize: 36,
        ),
      ],
    );
  }

  Widget _buildHero(NutritionCommandSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF131A29).withValues(alpha: 0.85),
            const Color(0xFF0C101D).withValues(alpha: 0.95),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: accent.withValues(alpha: 0.05),
            blurRadius: 20,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Denní palivo & hydratace',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  snapshot.fuelSummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.68),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _infoChip(
                      icon: Icons.restaurant_rounded,
                      label: '${snapshot.todayMealsCount} ${'jídel zapsáno'}',
                    ),
                    _infoChip(
                      icon: Icons.water_drop_rounded,
                      label:
                          '${(snapshot.todayHydrationMl / 1000).toStringAsFixed(1)} L ${'dnes'.tr()}',
                    ),
                    _infoChip(
                      icon: Icons.schedule_rounded,
                      label:
                          '${snapshot.hydrationRunwayHours.toStringAsFixed(1)}h ${'runway'.tr()}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.fuelScore, snapshot.fuelLabel, accent),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  HapticService.selection();
                  widget.onOpenLog();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(
                  'Zapsat jídlo',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticService.selection();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: '/glucose_command_center_screen',
                      ),
                      builder: (_) => const GlucoseCommandCenterScreen(),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.monitor_heart_rounded,
                  size: 18,
                  color: Color(0xFF38BDF8),
                ),
                label: Text(
                  'Glykémie',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
                  backgroundColor: const Color(
                    0xFF131722,
                  ).withValues(alpha: 0.85),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _openClimateHydrationModal,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF131722).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.water_drop_rounded,
                      color: Color(0xFF007AFF),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Klimatická hydratace & Carb Loading (ACSM)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openClimateHydrationModal() {
    HapticService.selection();
    const hydrationService = SmartHydrationService();
    double tempC = 25.0;
    double humidityPct = 55.0;
    double durationMin = 60.0;
    double weightKg = 70.0;
    double targetRaceKm = 21.0975;
    int activeTabIndex = 0;

    showCyraModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final hydrationPlan = hydrationService.calculateHydrationPlan(
              bodyWeightKg: weightKg,
              estimatedDuration: Duration(minutes: durationMin.round()),
              averageSpeedKmh: 11.5,
              ambientTemperatureC: tempC,
              relativeHumidityPercent: humidityPct,
            );

            final carbPlan = hydrationService.calculateCarbLoadingPlan(
              bodyWeightKg: weightKg,
              raceDistanceKm: targetRaceKm,
            );

            final heatRisk = hydrationPlan.heatRisk;
            final Color riskColor = switch (heatRisk) {
              HeatIndexRisk.normal => const Color(0xFF34C759),
              HeatIndexRisk.caution => const Color(0xFFFFD60A),
              HeatIndexRisk.extremeCaution => const Color(0xFFFF9F0A),
              HeatIndexRisk.danger => const Color(0xFFFF453A),
            };

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.water_drop_rounded,
                                color: Color(0xFF007AFF),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: const Text(
                                  'Klimatická hydratace & Nutriční plán',
                                  style: TextStyle(
                                    color: AppTheme.shellText,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Zavřít hydrataci',
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.shellMuted,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                HapticService.light();
                                setModalState(() => activeTabIndex = 0);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: activeTabIndex == 0
                                      ? const Color(
                                          0xFF007AFF,
                                        ).withValues(alpha: 0.14)
                                      : AppTheme.shellBackground,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: activeTabIndex == 0
                                        ? const Color(0xFF007AFF)
                                        : AppTheme.shellBorder,
                                  ),
                                ),
                                child: Text(
                                  'Klima & Elektrolyty',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: activeTabIndex == 0
                                        ? const Color(0xFF007AFF)
                                        : AppTheme.shellText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                HapticService.light();
                                setModalState(() => activeTabIndex = 1);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: activeTabIndex == 1
                                      ? const Color(
                                          0xFFB45309,
                                        ).withValues(alpha: 0.14)
                                      : AppTheme.shellBackground,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: activeTabIndex == 1
                                        ? const Color(0xFFB45309)
                                        : AppTheme.shellBorder,
                                  ),
                                ),
                                child: Text(
                                  'Superkompenzace Sacharidů',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: activeTabIndex == 1
                                        ? const Color(0xFFB45309)
                                        : AppTheme.shellText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        children: activeTabIndex == 0
                            ? [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: riskColor.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: riskColor.withValues(alpha: 0.30),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.thermostat_rounded,
                                        color: riskColor,
                                        size: 28,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'POCIŤOVÁ TEPLOTA: ${UnitPreferencesService.instance.formatTemperature(hydrationPlan.effectiveTemperatureC, decimals: 1)}',
                                              style: TextStyle(
                                                color: riskColor,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              heatRisk.guidance,
                                              style: const TextStyle(
                                                color: AppTheme.shellMuted,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Teplota prostředí:',
                                      style: TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      UnitPreferencesService.instance
                                          .formatTemperature(
                                            tempC,
                                            decimals: 0,
                                          ),
                                      style: const TextStyle(
                                        color: Color(0xFF007AFF),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Ambient temperature',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        '${v.toStringAsFixed(1)}°',
                                    value: tempC,
                                    min: 10.0,
                                    max: 42.0,
                                    divisions: 32,
                                    activeColor: const Color(0xFF007AFF),
                                    onChanged: (v) =>
                                        setModalState(() => tempC = v),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Relativní vlhkost vzduchu:',
                                      style: TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      '${humidityPct.toStringAsFixed(0)} %',
                                      style: const TextStyle(
                                        color: Color(0xFF007AFF),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Relative humidity',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        v <= 1.0
                                        ? '${(v * 100).round()}%'
                                        : '${v.round()}%',
                                    value: humidityPct,
                                    min: 20.0,
                                    max: 95.0,
                                    divisions: 75,
                                    activeColor: const Color(0xFF007AFF),
                                    onChanged: (v) =>
                                        setModalState(() => humidityPct = v),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Plánovaná délka tréninku:',
                                      style: TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      '${durationMin.toStringAsFixed(0)} minut',
                                      style: const TextStyle(
                                        color: Color(0xFF007AFF),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Planned workout duration',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        '${v.round()} min',
                                    value: durationMin,
                                    min: 20.0,
                                    max: 180.0,
                                    divisions: 32,
                                    activeColor: const Color(0xFF007AFF),
                                    onChanged: (v) =>
                                        setModalState(() => durationMin = v),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          _buildHydrationMetric(
                                            'POTIVÝ VÝDEJ',
                                            '${hydrationPlan.sweatRateMlPerHour.round()} ml/h',
                                            const Color(0xFF007AFF),
                                          ),
                                          _buildHydrationMetric(
                                            'POTŘEBA TEKUTIN',
                                            '${hydrationPlan.totalFluidRequiredMl.round()} ml',
                                            const Color(0xFFB45309),
                                          ),
                                          _buildHydrationMetric(
                                            'ZTRÁTA SODÍKU',
                                            '${hydrationPlan.totalSodiumLossMg.round()} mg',
                                            const Color(0xFFAF52DE),
                                          ),
                                        ],
                                      ),
                                      const Divider(
                                        color: AppTheme.hairline,
                                        height: 20,
                                      ),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.timer_outlined,
                                            color: Color(0xFF007AFF),
                                            size: 16,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Doporučený doušek: ${hydrationPlan.sipVolumeMl.round()} ml každých ${hydrationPlan.drinkingIntervalMinutes} min',
                                              style: const TextStyle(
                                                color: AppTheme.shellText,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (final tip in hydrationPlan.actionableTips)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline,
                                          color: Color(0xFF16A34A),
                                          size: 14,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            tip,
                                            style: const TextStyle(
                                              color: AppTheme.shellMuted,
                                              fontSize: 10.5,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ]
                            : [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFB45309,
                                    ).withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFB45309,
                                      ).withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: const [
                                          Icon(
                                            Icons.bolt,
                                            color: Color(0xFFB45309),
                                            size: 20,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'GLYKOGENOVÁ SUPERKOMPENZACE (ISSN)',
                                            style: TextStyle(
                                              color: Color(0xFFB45309),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      const Text(
                                        'Předzávodní protokol naplnění glykogenových zásob jater a svalů pro eliminaci energetické krize (tzv. zdi).',
                                        style: TextStyle(
                                          color: AppTheme.shellMuted,
                                          fontSize: 10,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Cílový závod:',
                                  style: TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    for (final dist in [
                                      (5.0, '5 km'),
                                      (10.0, '10 km'),
                                      (21.0975, 'Půlmaraton'),
                                      (42.195, 'Maraton'),
                                    ])
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: InkWell(
                                            onTap: () {
                                              HapticService.light();
                                              setModalState(
                                                () => targetRaceKm = dist.$1,
                                              );
                                            },
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 7,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: targetRaceKm == dist.$1
                                                    ? const Color(
                                                        0xFFB45309,
                                                      ).withValues(alpha: 0.14)
                                                    : AppTheme.shellBackground,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: targetRaceKm == dist.$1
                                                      ? const Color(0xFFB45309)
                                                      : AppTheme.shellBorder,
                                                ),
                                              ),
                                              child: Text(
                                                dist.$2,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: targetRaceKm == dist.$1
                                                      ? const Color(0xFFB45309)
                                                      : AppTheme.shellText,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Tělesná hmotnost běžce:',
                                      style: TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      UnitPreferencesService.instance
                                          .formatWeight(weightKg, decimals: 0),
                                      style: const TextStyle(
                                        color: Color(0xFFB45309),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Athlete body weight',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        v.toStringAsFixed(1),
                                    value: weightKg,
                                    min: 45.0,
                                    max: 110.0,
                                    divisions: 65,
                                    activeColor: const Color(0xFFB45309),
                                    onChanged: (v) =>
                                        setModalState(() => weightKg = v),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildHydrationMetric(
                                        'DENNÍ CÍL SACHARIDŮ',
                                        '${carbPlan.dailyCarbsGrams.round()} g',
                                        const Color(0xFFB45309),
                                      ),
                                      _buildHydrationMetric(
                                        'DÁVKA NA KG',
                                        '${carbPlan.carbsPerKgBodyWeight.toStringAsFixed(1)} g/kg',
                                        const Color(0xFF007AFF),
                                      ),
                                      _buildHydrationMetric(
                                        'DÉLKA PROTOKOLU',
                                        '${carbPlan.loadingDurationDays} ${carbPlan.loadingDurationDays == 1 ? 'den' : 'dny'}',
                                        const Color(0xFFAF52DE),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'DOPORUČENÉ SACHARIDOVÉ ZDROJE:',
                                  style: TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final source
                                    in carbPlan.recommendedSources)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.restaurant,
                                          color: Color(0xFFB45309),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            source,
                                            style: const TextStyle(
                                              color: AppTheme.shellText,
                                              fontSize: 10.5,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                const Text(
                                  'STRATEGICKÁ PRAVIDLA:',
                                  style: TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final reminder
                                    in carbPlan.strategicReminders)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.info_outline,
                                          color: Color(0xFF007AFF),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            reminder,
                                            style: const TextStyle(
                                              color: AppTheme.shellMuted,
                                              fontSize: 10.5,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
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
          },
        );
      },
    );
  }

  Widget _buildHydrationMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 8,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildMetrics(NutritionCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Fuel system',
          'This is designed to be more useful than a normal food diary because it converts logs into operating signals.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            glow: metric.accent.withValues(alpha: 0.12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      metric.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      metric.status,
                      style: TextStyle(
                        color: metric.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      metric.value,
                      style: AppType.metricLarge().copyWith(
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    if (metric.unit.isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          metric.unit,
                          style: AppType.metricSmall(color: metric.accent),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: metric.progress,
                    minHeight: 8,
                    color: metric.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
                    semanticsLabel: metric.label,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  metric.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimingGrid(NutritionCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Timing coverage',
          'This is where the app becomes obviously better: not just what you ate, but whether you supported the right windows.',
        ),
        const SizedBox(height: 12),
        ...snapshot.timingWindows.map(
          (window) => CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            glow: window.accent.withValues(alpha: 0.1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: window.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    window.covered
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    color: window.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        window.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        window.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.74),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        window.detail,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.60),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompliance(NutritionCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Weekly compliance board',
          'This turns nutrition into repeatable execution. Weekly lanes make drift visible before it becomes fatigue.',
        ),
        const SizedBox(height: 12),
        ...snapshot.complianceLanes.map(
          (lane) => CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            glow: lane.accent.withValues(alpha: 0.1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      lane.label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${lane.current}/${lane.target}',
                      style: TextStyle(
                        color: lane.accent,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: lane.progress,
                    minHeight: 8,
                    color: lane.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
                    semanticsLabel:
                        '${lane.label}: ${lane.current}/${lane.target}',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  lane.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF7A7A80), width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppTheme.shellText, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.75), size: 13),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreOrb(int score, String label, Color accent) {
    return AppleScoreOrb(score: score, label: label, accent: accent, size: 118);
  }

  Color _accentFor(int score) {
    if (score >= 80) return const Color(0xFF22C55E);
    if (score >= 65) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }
}
