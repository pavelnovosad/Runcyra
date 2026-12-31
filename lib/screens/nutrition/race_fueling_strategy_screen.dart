import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../models/nutrition/race_fueling_strategy.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/race_fueling_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import 'recipe_hub_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_route_title.dart';

class RaceFuelingStrategyScreen extends StatefulWidget {
  final double distanceKm;
  final Duration targetDuration;
  final double bodyWeightKg;
  final double ambientTempC;
  final String? raceName;

  const RaceFuelingStrategyScreen({
    super.key,
    this.distanceKm = 21.1,
    this.targetDuration = const Duration(hours: 1, minutes: 45),
    this.bodyWeightKg = 70.0,
    this.ambientTempC = 20.0,
    this.raceName,
  });

  @override
  State<RaceFuelingStrategyScreen> createState() =>
      _RaceFuelingStrategyScreenState();
}

class _RaceFuelingStrategyScreenState extends State<RaceFuelingStrategyScreen> {
  final RaceFuelingService _fuelingService = RaceFuelingService.instance;
  late RaceFuelingStrategy _strategy;

  bool _highSodiumSweater = false;
  bool _sensitiveStomach = false;
  late double _ambientTempC;

  @override
  void initState() {
    super.initState();
    _ambientTempC = widget.ambientTempC;
    _recalculate();
  }

  void _recalculate() {
    _strategy = _fuelingService.generateStrategy(
      distanceKm: widget.distanceKm,
      targetDuration: widget.targetDuration,
      bodyWeightKg: widget.bodyWeightKg,
      ambientTempC: _ambientTempC,
      highSodiumSweater: _highSodiumSweater,
      sensitiveStomach: _sensitiveStomach,
      customRaceName: widget.raceName,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      routeTitle: 'Race Fueling Strategy',
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // AppBar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    CyraFocusableTap(
                      semanticLabel: 'Back'.tr(context),
                      onTap: () {
                        HapticService.selection();
                        Navigator.pop(context);
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.08),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Color(0xFF1C1C1E),
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 1,
                            child: Text(
                              _strategy.raceName,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          Text(
                            'Fueling plan & hydration itinerary'.tr(context),
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(
                            0xFFFF9F0A,
                          ).withValues(alpha: 0.35),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            color: AppTheme.accessibleAmber,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatDuration(widget.targetDuration),
                            style: const TextStyle(
                              color: AppTheme.accessibleAmber,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 1. Souhrnný deck klíčových nutričních metrik
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: _buildMacroSummaryGrid(),
              ),
            ),

            // 2. Přizpůsobení fyziologie (citlivý žaludek / vyšší solení / teplota)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildPhysiologyControlsCard(),
              ),
            ),

            // 3. Předzávodní protokol nakarbování & Propojení s Recipe Hubem
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: _buildPreRaceCarboLoadingCard(),
              ),
            ),

            // 4. Chronologický závodní itinerář
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SemanticHeading(
                      level: 2,
                      child: Text(
                        'RACE AID STATION ITINERARY'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Text(
                      '{count} stops'
                          .tr(context)
                          .replaceAll(
                            '{count}',
                            '${_strategy.checkpoints.length}',
                          ),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final cp = _strategy.checkpoints[index];
                final isLast = index == _strategy.checkpoints.length - 1;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildTimelineItem(cp, isLast),
                );
              }, childCount: _strategy.checkpoints.length),
            ),

            // 5. Taktické rady a prevence krizí
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: _buildTacticalTipsCard(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroSummaryGrid() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5E3A).withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.electric_meter_rounded,
                  color: AppTheme.resolveLightStatusTone(
                    const Color(0xFFFF5E3A),
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    isNonText: true,
                  ),
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              SemanticHeading(
                level: 2,
                child: Text(
                  'METABOLIC FUEL LOAD'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  title: 'Total gels'.tr(context),
                  value: '${_strategy.totalGelsCount}x',
                  subtitle: '${_strategy.totalCarbsGrams.round()}g carbs',
                  accent: const Color(0xFFFF9F0A),
                  icon: Icons.bolt_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  title: 'Intake/hr'.tr(context),
                  value: '${_strategy.carbsPerHourGrams.round()} g/h',
                  subtitle: 'SGLT1 + GLUT5',
                  accent: const Color(0xFFFF5E3A),
                  icon: Icons.speed_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  title: 'Hydration/hr'.tr(context),
                  value: '${_strategy.fluidPerHourMl.round()} ml',
                  subtitle: 'Total {l} L'
                      .tr(context)
                      .replaceAll(
                        '{l}',
                        (_strategy.totalFluidMl / 1000.0).toStringAsFixed(1),
                      ),
                  accent: const Color(0xFF38BDF8),
                  icon: Icons.water_drop_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  title: 'Sodium/hr'.tr(context),
                  value: '${_strategy.sodiumPerHourMg.round()} mg',
                  subtitle: 'Cramp prevention'.tr(context),
                  accent: const Color(0xFF30D158),
                  icon: Icons.grain_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required String subtitle,
    required Color accent,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: AppTheme.resolveLightStatusTone(
                  accent,
                  surface: AppTheme.shellBackground,
                  isNonText: true,
                ),
                size: 14,
              ),
              const SizedBox(width: 5),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 17,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
              letterSpacing: -0.3,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhysiologyControlsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'COURSE PHYSIOLOGY CALIBRATION'.tr(context),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildFilterChip(
                  label: 'Salty sweater'.tr(context),
                  active: _highSodiumSweater,
                  onTap: () {
                    HapticService.selection();
                    setState(() {
                      _highSodiumSweater = !_highSodiumSweater;
                      _recalculate();
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildFilterChip(
                  label: 'Sensitive stomach'.tr(context),
                  active: _sensitiveStomach,
                  onTap: () {
                    HapticService.selection();
                    setState(() {
                      _sensitiveStomach = !_sensitiveStomach;
                      _recalculate();
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: active,
      toggled: active,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFF5E3A).withValues(alpha: 0.14)
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active
                ? AppTheme.resolveLightStatusTone(
                    AppTheme.trackOrange,
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    isNonText: true,
                  )
                : AppTheme.inputBorderColor,
            width: 0.8,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? AppTheme.resolveLightForeground(
                      AppTheme.trackOrange,
                      AppTheme.shellSurface,
                      tintAlpha: 0.14,
                      minRatio: 4.5,
                    )
                  : const Color(0xFF48484A),
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreRaceCarboLoadingCard() {
    final proto = _strategy.preRaceProtocol;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF9500).withValues(alpha: 0.30),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9500).withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.restaurant_menu_rounded,
                  color: AppTheme.accessibleAmber,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SemanticHeading(
                      level: 2,
                      child: Text(
                        'PRE-RACE CARB LOADING'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.accessibleAmber,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    Text(
                      proto.carboLoadingDurationDays,
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              CyraFocusableTap(
                onTap: () {
                  HapticService.selection();
                  Navigator.push(
                    context,
                    cyraPageRoute(
                      routeName: '/recipe_hub_screen',
                      title: 'Recipe Hub',
                      builder: (_) =>
                          RecipeHubScreen(selectedDate: DateTime.now()),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.trackOrange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Recipes'.tr(context),
                        style: TextStyle(
                          color: AppTheme.onSurfaceForBackground(
                            AppTheme.trackOrange,
                          ),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: AppTheme.onSurfaceForBackground(
                          AppTheme.trackOrange,
                        ),
                        size: 9,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSubNutrient(
                  'Goal / day'.tr(context),
                  '${proto.targetDailyCarbsGrams.round()} g',
                  '{g}g per kg'
                      .tr(context)
                      .replaceAll('{g}', '${proto.dailyCarbsPerKg}'),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: Colors.black.withValues(alpha: 0.08),
                ),
                _buildSubNutrient(
                  'Breakfast (3h pre)'.tr(context),
                  '${proto.preRaceBreakfastCarbsGrams.round()} g',
                  'simple carbs'.tr(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: proto.crucialTips.take(2).map((tip) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppTheme.accessibleAmber,
                      size: 14,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: const TextStyle(
                          color: Color(0xFF48484A),
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSubNutrient(String label, String value, String hint) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
        Text(
          hint,
          style: const TextStyle(
            color: AppTheme.accessibleAmber,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItem(RaceFuelingCheckpoint cp, bool isLast) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Levý sloupec s časem a kilometrem
          SizedBox(
            width: 58,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  cp.kilometer == 0.0
                      ? 'START'
                      : UnitPreferencesService.instance.formatDistance(
                          cp.kilometer,
                          decimals: UnitPreferencesService.instance.isImperial
                              ? 1
                              : 0,
                        ),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  cp.formattedTime,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Osa s kuličkou
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: cp.type.color.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.resolveLightForeground(
                      cp.type.color,
                      AppTheme.shellBackground,
                      tintAlpha: 0.16,
                      minRatio: 3.0,
                    ),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  cp.type.icon,
                  color: AppTheme.resolveLightForeground(
                    cp.type.color,
                    AppTheme.shellBackground,
                    tintAlpha: 0.16,
                    minRatio: 3.0,
                  ),
                  size: 12,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: Colors.black.withValues(alpha: 0.10),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),

          // Karta instrukce
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          cp.title,
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (cp.carbsGrams > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: cp.type.color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '+${cp.carbsGrams.round()}g',
                              style: TextStyle(
                                color: AppTheme.resolveLightForeground(
                                  cp.type.color,
                                  AppTheme.shellSurface,
                                  tintAlpha: 0.15,
                                  minRatio: 4.5,
                                ),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      cp.instruction,
                      style: const TextStyle(
                        color: Color(0xFF48484A),
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacticalTipsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lightbulb_outline_rounded,
                color: AppTheme.accessibleBlue,
                size: 16,
              ),
              const SizedBox(width: 8),
              SemanticHeading(
                level: 2,
                child: Text(
                  'RACE DAY GOLDEN RULES'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.accessibleBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: _strategy.tacticalGuidance.map((tip) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '• ',
                      style: TextStyle(color: AppTheme.accessibleBlue),
                    ),
                    Expanded(
                      child: Text(
                        tip,
                        style: const TextStyle(
                          color: Color(0xFF48484A),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatSpacedFuelingDuration(d);
}
