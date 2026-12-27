import 'dart:math' as math;
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../models/equipment_intelligence_models.dart';
import '../../theme/app_theme.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/equipment_intelligence_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/map/ai_shoewise_route_planner_service.dart';
import '../../services/weather/weather_service.dart';
import '../../services/equipment/weather_gear_advisor_service.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import 'mapy_route_planner_screen.dart';

class ShoewiseRoutePlannerScreen extends StatefulWidget {
  final UserProfile profile;
  final List<TrainingSession> sessions;

  const ShoewiseRoutePlannerScreen({
    super.key,
    required this.profile,
    required this.sessions,
  });

  @override
  State<ShoewiseRoutePlannerScreen> createState() =>
      _ShoewiseRoutePlannerScreenState();
}

class _ShoewiseRoutePlannerScreenState
    extends State<ShoewiseRoutePlannerScreen> {
  late List<EquipmentItem> _shoes;
  EquipmentItem? _selectedShoe;
  double _targetDistance = 8.0;
  final ValueNotifier<double> _distanceDraftNotifier = ValueNotifier<double>(
    8.0,
  );
  RouteObjective _selectedObjective = RouteObjective.auto;
  ShoewiseRoute? _plannedRoute;
  bool _isGenerating = false;
  int _planningToken = 0;

  WeatherData? _currentWeather;
  WeatherGearPlan? _gearPlan;
  bool _isLoadingWeather = true;

  // Apple Minimalist Modern Palette (iOS Human Interface Guidelines)
  static const Color _darkBg = Color(0xFF000000);
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _cardSurface = Color(0xFF1C1C1E);
  static const Color _appleBlue = Color(0xFF0A84FF);
  static const Color _appleIndigo = Color(0xFF5E5CE6);
  static const Color _appleCyan = Color(0xFF64D2FF);
  static const Color _applePurple = Color(0xFFBF5AF2);
  static const Color _appleAmber = Color(0xFFFF9F0A);
  static const Color _appleGreen = Color(0xFF30D158);
  static const Color _appleRed = Color(0xFFFF453A);
  static const Color _textWhite = Colors.white;
  static const Color _textMuted = Color(0xFF8E8E93);
  static const Color _textSubtle = Color(0xFF636366);

  final EquipmentIntelligenceService _equipmentService =
      const EquipmentIntelligenceService();
  EquipmentIntelligenceSnapshot? _cachedEquipmentSnapshot;

  void _refreshEquipmentSnapshot() {
    _cachedEquipmentSnapshot = _equipmentService.build(
      equipment: _shoes,
      sessions: widget.sessions,
      profile: widget.profile,
    );
  }

  @override
  void initState() {
    super.initState();
    _shoes = widget.profile.equipment
        .where(
          (e) =>
              !e.isRetired &&
              (e.category == EquipmentCategory.runningShoes ||
                  e.category == EquipmentCategory.spikes),
        )
        .toList();
    _refreshEquipmentSnapshot();
    _selectedShoe = _shoes.isNotEmpty ? _shoes.first : null;
    if (_selectedShoe != null) {
      _generateRoute();
    }
    _loadWeatherAndGearAdvisor();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
  }

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _distanceDraftNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadWeatherAndGearAdvisor() async {
    try {
      final weather = await WeatherService.instance.getCurrentWeather();
      if (!mounted) return;
      _updateGearPlan(weather);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingWeather = false);
    }
  }

  void _updateGearPlan(WeatherData weather) {
    _currentWeather = weather;
    if (_selectedShoe != null) {
      _gearPlan = WeatherGearAdvisorService.instance.buildPlan(
        weather: weather,
        shoe: _selectedShoe!,
        targetDistanceKm: _targetDistance,
      );
    }
    setState(() => _isLoadingWeather = false);
  }

  EquipmentUsageSummary? _getShoeUsage(EquipmentItem shoe) {
    final snapshot = _cachedEquipmentSnapshot;
    if (snapshot == null) return null;
    return snapshot.usageByEquipmentId[shoe.id];
  }

  void _generateRoute() {
    if (_selectedShoe == null) return;
    final int currentToken = ++_planningToken;

    setState(() {
      _isGenerating = true;
    });

    // Immediate asynchronous execution without artificial UI lag
    Future(() async {
      final route = await AiShoewiseRoutePlannerService.instance.planRoute(
        selectedShoe: _selectedShoe!,
        allEquipment: _shoes,
        sessions: widget.sessions,
        targetDistanceKm: _targetDistance,
        profile: widget.profile,
        objective: _selectedObjective,
        weather: _currentWeather,
      );

      if (!mounted || currentToken != _planningToken) return;
      setState(() {
        _plannedRoute = route;
        _isGenerating = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _darkBg,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.85),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back'.tr(),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _textWhite,
            size: 18,
          ),
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
        ),
        title: Column(
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'AI Shoewise Route Planner'.tr(),
                style: const TextStyle(
                  color: _textWhite,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Route optimization by shoe and weather'.tr(context),
              style: const TextStyle(
                color: _textMuted,
                fontWeight: FontWeight.w500,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Help'.tr(context),
            icon: const Icon(
              Icons.info_outline_rounded,
              color: _textMuted,
              size: 20,
            ),
            onPressed: () {
              HapticService.selection();
              _showInfoDialog();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Shoe Selector Card
              _buildShoeSelectorCard(),
              const SizedBox(height: 14),

              // Distance & Objective Controls Card
              _buildDistanceAndObjectiveCard(),
              const SizedBox(height: 14),

              // Weather & Gear Advisor Card
              _buildWeatherGearAdvisorCard(),
              const SizedBox(height: 14),

              // Planned Route View
              if (_isGenerating && _plannedRoute == null)
                _buildLoadingCard()
              else if (_plannedRoute != null)
                _buildRouteDetailsCard(_plannedRoute!),
            ],
          ),
        ),
      ),
    );
  }

  // ── SHOE SELECTOR & WEAR METER ─────────────────────────────────────────────

  Widget _buildShoeSelectorCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _appleCyan.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: _appleCyan,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'SHOE SELECTION FROM LOCKER'.tr(context),
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Text(
                '{n} pair|{n} pairs|{n} pairs'.trPlural(_shoes.length, context),
                style: const TextStyle(
                  color: _textSubtle,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Clean Apple-style Shoe Selector Dropdown or honest empty-state notice
          if (_shoes.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.6,
                ),
              ),
              child: Text(
                'Add running shoes in your profile to plan shoe-matched routes.'
                    .tr(context),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: _cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.6,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: Semantics(
                  label: 'Running shoe'.tr(),
                  child: DropdownButton<EquipmentItem>(
                    dropdownColor: _cardBg,
                    isExpanded: true,
                    value: _selectedShoe,
                    icon: const Icon(
                      Icons.unfold_more_rounded,
                      color: _textMuted,
                      size: 20,
                    ),
                    items: _shoes.map((shoe) {
                      final usage = _getShoeUsage(shoe);
                      final wearPercent = usage?.wearPercentage ?? 0.0;
                      final isCarbon = usage?.isCarbonPlated ?? false;
                      final brandColor = shoe.brand?.color ?? _appleCyan;

                      return DropdownMenuItem<EquipmentItem>(
                        value: shoe,
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: brandColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                shoe.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            if (isCarbon) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _applePurple.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _applePurple.withValues(alpha: 0.35),
                                    width: 0.5,
                                  ),
                                ),
                                child: const Text(
                                  'CARBON',
                                  style: TextStyle(
                                    color: _applePurple,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 8),
                            Text(
                              '({pct}% wear)'.trWith({
                                'pct': wearPercent.toStringAsFixed(0),
                              }, context),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 11.5,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        HapticService.selection();
                        setState(() {
                          _selectedShoe = val;
                          if (_currentWeather != null) {
                            _gearPlan = WeatherGearAdvisorService.instance
                                .buildPlan(
                                  weather: _currentWeather!,
                                  shoe: val,
                                  targetDistanceKm: _targetDistance,
                                );
                          }
                        });
                        _generateRoute();
                      }
                    },
                  ),
                ),
              ),
            ),

          if (_selectedShoe != null)
            _buildShoeFoamDegradationMeter(_selectedShoe!),
        ],
      ),
    );
  }

  Widget _buildShoeFoamDegradationMeter(EquipmentItem shoe) {
    final usage = _getShoeUsage(shoe);
    final distanceKm = usage?.displayDistanceKm ?? shoe.totalDistance;
    final isCarbon = usage?.isCarbonPlated ?? false;
    final maxLifespanKm = isCarbon ? 450.0 : 800.0;
    final wearRatio = (distanceKm / maxLifespanKm).clamp(0.0, 1.5);
    final wearPercentage = wearRatio * 100.0;
    final remainingKm = math.max(0.0, maxLifespanKm - distanceKm);
    final cushioningIntegrity =
        (usage?.cushioningIntegrity ?? (1.0 - wearRatio.clamp(0.0, 0.95))) *
        100.0;

    Color statusColor;
    String statusDescription;

    if (wearPercentage < 50.0) {
      statusColor = _appleGreen;
      statusDescription = 'Foam is in its ideal kinetic energy return phase.'
          .tr(context);
    } else if (wearPercentage < 80.0) {
      statusColor = _appleAmber;
      statusDescription =
          'Moderate foam compression, stable response on hard surfaces.'.tr(
            context,
          );
    } else if (wearPercentage < 100.0) {
      statusColor = const Color(0xFFFF9500);
      statusDescription = 'Reduced springiness and impact peak attenuation.'.tr(
        context,
      );
    } else {
      statusColor = _appleRed;
      statusDescription =
          'Cushioning is exhausted. Risk of tendon overload and overuse injury.'
              .tr(context);
    }

    final isSevereOveruse = distanceKm >= 800.0 || wearPercentage >= 100.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.25),
              width: 0.6,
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
                      Icon(Icons.speed_rounded, color: statusColor, size: 15),
                      const SizedBox(width: 8),
                      Text(
                        'MIDSOLE WEAR-METER'.tr(context),
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '{pct}% WEAR'.trWith({
                        'pct': wearPercentage.toStringAsFixed(0),
                      }, context),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Segmented Color Gradient Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    children: [
                      Container(color: Colors.white.withValues(alpha: 0.08)),
                      FractionallySizedBox(
                        widthFactor: (wearPercentage / 100.0).clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _appleGreen,
                                if (wearPercentage <= 40.0)
                                  const Color(0xFF34D399)
                                else if (wearPercentage <= 75.0)
                                  _appleAmber
                                else if (wearPercentage < 95.0)
                                  const Color(0xFFFF9500)
                                else
                                  _appleRed,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),

              // Threshold Markers Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '0 {unit} (New)'.trWith({
                      'unit': UnitPreferencesService.instance.distanceUnit,
                    }, context),
                    style: const TextStyle(color: _textSubtle, fontSize: 9.5),
                  ),
                  Text(
                    '${UnitPreferencesService.instance.formatDistance(isCarbon ? 225 : 400, decimals: 0)} (50%)',
                    style: const TextStyle(color: _textSubtle, fontSize: 9.5),
                  ),
                  Text(
                    '${UnitPreferencesService.instance.formatDistance(isCarbon ? 450 : 800, decimals: 0)} (${isCarbon ? 'Max' : 'Limit'})',
                    style: TextStyle(
                      color: isSevereOveruse ? _appleRed : _textSubtle,
                      fontSize: 9.5,
                      fontWeight: isSevereOveruse
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Metrics Row: Remaining km & Cushioning Integrity
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'UNTIL FOAM DEPLETION'.tr(context),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            remainingKm <= 0
                                ? '0 {unit} (Expired)'.trWith({
                                    'unit': UnitPreferencesService
                                        .instance
                                        .distanceUnit,
                                  }, context)
                                : '~${UnitPreferencesService.instance.formatDistance(remainingKm, decimals: 0)}',
                            style: TextStyle(
                              color: remainingKm <= 0 ? _appleRed : _textWhite,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CUSHIONING INTEGRITY'.tr(context),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '{pct}% health'.trWith({
                              'pct': cushioningIntegrity.toStringAsFixed(0),
                            }, context),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              if (isCarbon && usage?.carbonPlateIntegrity != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.electric_bolt_rounded,
                      color: _applePurple,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Carbon plate stiffness: {pct}%'.trWith({
                        'pct': (usage!.carbonPlateIntegrity! * 100)
                            .toStringAsFixed(0),
                      }, context),
                      style: const TextStyle(
                        color: _applePurple,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 6),
              Text(
                statusDescription,
                style: const TextStyle(color: _textMuted, fontSize: 10.5),
              ),
            ],
          ),
        ),

        // Critical Injury Alert Banner (>800 km)
        if (isSevereOveruse) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _appleRed.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _appleRed.withValues(alpha: 0.5),
                width: 0.8,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: _appleRed.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFFCA5A5),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CRITICAL WARNING: EXHAUSTED FOAM CUSHIONING (>800 KM)'
                            .tr(context),
                        style: const TextStyle(
                          color: Color(0xFFFCA5A5),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Compressed midsole lost its ability to absorb impact spikes. Risk of plantar fasciitis, shin splints, and Achilles overload rises sharply. Immediate rotation to a fresh pair from Locker is recommended.'
                            .tr(context),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10.5,
                          height: 1.35,
                        ),
                      ),
                      if (_shoes.length > 1) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () {
                            HapticService.selection();
                            // Pick the shoe with least wear
                            final otherShoe = _shoes
                                .where((s) => s.id != shoe.id)
                                .reduce(
                                  (a, b) => (a.totalDistance < b.totalDistance)
                                      ? a
                                      : b,
                                );
                            setState(() {
                              _selectedShoe = otherShoe;
                            });
                            _generateRoute();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _appleRed.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Switch to a less worn pair from Locker →'.tr(
                                context,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ── DISTANCE & OBJECTIVE CARD ──────────────────────────────────────────────

  Widget _buildDistanceAndObjectiveCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _appleBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(
                      Icons.straighten_rounded,
                      color: _appleBlue,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'TARGET DISTANCE'.tr(context),
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              ValueListenableBuilder<double>(
                valueListenable: _distanceDraftNotifier,
                builder: (context, dist, _) => Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      UnitPreferencesService.instance
                          .distanceInPreferredUnit(dist)
                          .toStringAsFixed(1),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      UnitPreferencesService.instance.distanceUnit,
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _appleBlue,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.08),
              thumbColor: Colors.white,
              trackHeight: 3.5,
              overlayColor: _appleBlue.withValues(alpha: 0.15),
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 8,
                elevation: 2,
              ),
            ),
            child: ValueListenableBuilder<double>(
              valueListenable: _distanceDraftNotifier,
              builder: (context, dist, _) => Semantics(
                label: 'Planned route distance',
                child: Slider(
                  semanticFormatterCallback: (double v) =>
                      '${v.toStringAsFixed(1)} km',
                  min: 3.0,
                  max: 25.0,
                  divisions: 44,
                  value: dist,
                  onChanged: (val) {
                    _distanceDraftNotifier.value = val;
                  },
                  onChangeEnd: (val) {
                    HapticService.selection();
                    setState(() {
                      _targetDistance = val;
                      if (_currentWeather != null && _selectedShoe != null) {
                        _gearPlan = WeatherGearAdvisorService.instance
                            .buildPlan(
                              weather: _currentWeather!,
                              shoe: _selectedShoe!,
                              targetDistanceKm: val,
                            );
                      }
                    });
                    _generateRoute();
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Distance Preset Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: [
                  _buildDistancePresetChip(
                    5.0,
                    UnitPreferencesService.instance.isImperial
                        ? '3.1 mi'
                        : '5 km',
                  ),
                  _buildDistancePresetChip(
                    8.0,
                    UnitPreferencesService.instance.isImperial
                        ? '5 mi'
                        : '8 km',
                  ),
                  _buildDistancePresetChip(
                    10.0,
                    UnitPreferencesService.instance.isImperial
                        ? '6.2 mi'
                        : '10 km',
                  ),
                  _buildDistancePresetChip(
                    15.0,
                    UnitPreferencesService.instance.isImperial
                        ? '9.3 mi'
                        : '15 km',
                  ),
                  _buildDistancePresetChip(
                    21.1,
                    UnitPreferencesService.instance.isImperial
                        ? '13.1 mi'
                        : '21.1 km',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Route Objective Chips (Loop, Tempo, Hills, Out & Back)
          Text(
            'ROUTE PROFILE & GOAL'.tr(context),
            style: const TextStyle(
              color: _textSubtle,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: RouteObjective.values.map((obj) {
                  final isSelected = _selectedObjective == obj;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: false,
                      selected: isSelected,
                      checked: isSelected,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        onTap: () {
                          HapticService.selection();
                          setState(() {
                            _selectedObjective = obj;
                          });
                          _generateRoute();
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _appleBlue.withValues(alpha: 0.16)
                                : _cardSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? _appleBlue
                                  : Colors.white.withValues(alpha: 0.06),
                              width: isSelected ? 1.0 : 0.6,
                            ),
                          ),
                          child: Text(
                            obj.labelCzech,
                            style: TextStyle(
                              color: isSelected ? _appleBlue : _textMuted,
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistancePresetChip(double distance, String label) {
    final isSelected = (_targetDistance - distance).abs() < 0.2;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        checked: isSelected,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: () {
            HapticService.selection();
            setState(() {
              _targetDistance = distance;
              if (_currentWeather != null && _selectedShoe != null) {
                _gearPlan = WeatherGearAdvisorService.instance.buildPlan(
                  weather: _currentWeather!,
                  shoe: _selectedShoe!,
                  targetDistanceKm: distance,
                );
              }
            });
            _generateRoute();
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? _appleBlue : _cardSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? _appleBlue
                    : Colors.white.withValues(alpha: 0.08),
                width: 0.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : _textMuted,
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── WEATHER & GEAR ADVISOR ─────────────────────────────────────────────────

  Widget _buildWeatherGearAdvisorCard() {
    if (_isLoadingWeather) {
      return _buildGlassmorphicCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      _appleAmber,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Loading local weather and layering tips...'.tr(context),
                style: const TextStyle(color: _textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    final plan = _gearPlan;
    if (plan == null) return const SizedBox.shrink();
    final weather = plan.weather;
    final grip = plan.outsoleEvaluation;

    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _appleAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(
                      Icons.wb_sunny_outlined,
                      color: _appleAmber,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'WEATHER & GEAR ADVISOR',
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _cardSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.air_rounded, color: _appleCyan, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      '${UnitPreferencesService.instance.speedInPreferredUnit(weather.windSpeed).round()} ${UnitPreferencesService.instance.speedUnit} • AQI ${weather.aqi}',
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Weather Summary Tile
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _cardSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  UnitPreferencesService.instance.formatTemperature(
                    weather.temperature,
                    decimals: 1,
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        weather.condition,
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Feels like while running: ~{temp} (metabolic heat)'
                            .trWith({
                              'temp': UnitPreferencesService.instance
                                  .formatTemperature(plan.perceivedRunningTemp),
                            }, context),
                        style: const TextStyle(
                          color: _appleCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Outsole Grip Safety Alert
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: grip.safetyLevel.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: grip.safetyLevel.color.withValues(alpha: 0.25),
                width: 0.6,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.directions_run_rounded,
                            color: grip.safetyLevel.color,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              grip.headline,
                              style: TextStyle(
                                color: grip.safetyLevel.color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: grip.safetyLevel.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        grip.safetyLevel.badgeText,
                        style: TextStyle(
                          color: grip.safetyLevel.color,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  grip.coachingAdvice,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Layering Recommendation Preview (Horizontal Chips)
          Text(
            'RECOMMENDED LAYERING FOR THIS RUN'.tr(context),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: plan.layers.map((layer) {
                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _cardSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: layer.accentColor.withValues(alpha: 0.2),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(layer.icon, color: layer.accentColor, size: 14),
                      const SizedBox(width: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            layer.category.labelCzech,
                            style: TextStyle(
                              color: layer.accentColor,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            layer.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // Wardrobe Checklist Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _appleCyan,
                side: BorderSide(
                  color: _appleCyan.withValues(alpha: 0.3),
                  width: 0.6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.checkroom_rounded, size: 15),
              label: Text(
                'OPEN FULL WARDROBE & CHECKLIST'.tr(context),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
              onPressed: () {
                HapticService.selection();
                _showFullWardrobeDialog(plan);
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showFullWardrobeDialog(WeatherGearPlan plan) {
    showCyraModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.checkroom_rounded,
                        color: _appleCyan,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'RUNNING WARDROBE & CHECKLIST'.tr(context),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Close'.tr(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _textMuted,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                plan.thermalComfortSummary,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              ...plan.layers.map((l) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: l.accentColor.withValues(
                            alpha: 0.15,
                          ),
                          child: Icon(l.icon, color: l.accentColor, size: 14),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l.description,
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _appleAmber.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _appleAmber.withValues(alpha: 0.25),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.water_drop_rounded,
                      color: _appleAmber,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HYDRATION & CLIMATE STRATEGY'.tr(context),
                            style: const TextStyle(
                              color: _appleAmber,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            plan.hydrationAdvice,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  // ── ROUTE DETAILS & MINIMALIST MAP ─────────────────────────────────────────

  Widget _buildLoadingCard() {
    return _buildGlassmorphicCard(
      child: Container(
        height: 180,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Loading'.tr(),
                  valueColor: const AlwaysStoppedAnimation<Color>(_appleBlue),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Preparing optimal route...'.tr(context),
              style: const TextStyle(
                color: _textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteDetailsCard(ShoewiseRoute route) {
    final estMinutes = route.estimatedTimeMinutes > 0
        ? route.estimatedTimeMinutes.round()
        : (route.distanceKm * 5.25).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Map & Elevation Card
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          route.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          route.surfaceHeadline,
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 11.5,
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
                      color: _appleCyan.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.terrain_rounded,
                          color: _appleCyan,
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '+${UnitPreferencesService.instance.formatElevation(route.elevationGainMeters)}',
                          style: const TextStyle(
                            color: _appleCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Vector Route Map Canvas (Clean Apple Minimalist Map - NOT neon AI grid)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 180,
                  color: const Color(0xFF13151A),
                  child: Stack(
                    children: [
                      // Vector Athletic Track & Street Map Painter
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<double>(
                            valueListenable: _distanceDraftNotifier,
                            builder: (context, dist, _) => Semantics(
                              image: true,
                              label:
                                  'Planned route preview, ${UnitPreferencesService.instance.formatDistance(dist, decimals: 1)}',
                              child: CustomPaint(
                                painter: _MinimalistRoutePainter(
                                  isCarbon:
                                      _selectedShoe != null &&
                                      (_getShoeUsage(
                                            _selectedShoe!,
                                          )?.isCarbonPlated ??
                                          false),
                                  wearFactor: _selectedShoe != null
                                      ? ((_getShoeUsage(
                                                  _selectedShoe!,
                                                )?.wearPercentage ??
                                                0.0) /
                                            100.0)
                                      : 0.5,
                                  targetDistanceKm: dist,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Locality Pill Badge
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            route.localityName,
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),

                      // Metric Floating Chip
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                color: _appleGreen,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '~$estMinutes min',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Elevation Profile Sub-chart
              _buildElevationProfileSubchart(route),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Surface Ratios Card
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.layers_rounded, color: _appleCyan, size: 15),
                  const SizedBox(width: 8),
                  Text(
                    'RUNNING SURFACE RATIO'.tr(context),
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Safe Segmented Bar Visualizer (guards against flex <= 0 crash)
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      Expanded(
                        flex: math.max(
                          1,
                          (route.softSurfacePercentage * 10).round(),
                        ),
                        child: Container(color: _appleCyan),
                      ),
                      Expanded(
                        flex: math.max(
                          1,
                          (route.hardSurfacePercentage * 10).round(),
                        ),
                        child: Container(color: _appleIndigo),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _appleCyan,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Soft terrain (trails, forest): {pct}%'.trWith({
                          'pct': route.softSurfacePercentage.toStringAsFixed(0),
                        }, context),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _appleIndigo,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Hard surface (asphalt): {pct}%'.trWith({
                          'pct': route.hardSurfacePercentage.toStringAsFixed(0),
                        }, context),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Waypoints Breakdown
        if (route.waypoints.isNotEmpty) ...[
          _buildWaypointsCard(route),
          const SizedBox(height: 12),
        ],

        // Coaching Rationale & Joint Protection Analysis
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.psychology_outlined,
                        color: _appleAmber,
                        size: 15,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'ROUTE & SHOE RECOMMENDATIONS'.tr(context),
                        style: const TextStyle(
                          color: _appleAmber,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _appleGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      route.impactLevel,
                      style: const TextStyle(
                        color: _appleGreen,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                route.description,
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 12.5,
                  height: 1.45,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.6,
            ),
          ),
          child: Text(
            'Illustrative preview loop — open Road Route Planner for turn-by-turn navigation & GPX export.'
                .tr(context),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Primary Action: Open real road/trail MapyRoutePlannerScreen
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _appleBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 2,
          ),
          onPressed: () {
            HapticService.selection();
            Navigator.push(
              context,
              MaterialPageRoute(
                settings: const RouteSettings(
                  name: '/mapy_route_planner_screen',
                ),
                builder: (_) => MapyRoutePlannerScreen(
                  profile: widget.profile,
                  initialTargetDistanceKm: _targetDistance,
                  initialShoeName: _selectedShoe?.name,
                ),
              ),
            );
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.alt_route_rounded, size: 20),
              const SizedBox(width: 6),
              Text(
                'Open Road Route Planner'.tr(context),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: _textWhite,
            side: BorderSide(
              color: Colors.white.withValues(alpha: 0.12),
              width: 0.6,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: const Icon(Icons.copy_rounded, size: 16),
          label: Text(
            'Copy summary'.tr(context),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          onPressed: () {
            HapticService.selection();
            _copyRouteSummary(route);
          },
        ),
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildElevationProfileSubchart(ShoewiseRoute route) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ROUTE ELEVATION PROFILE'.tr(context),
              style: const TextStyle(
                color: _textSubtle,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              '${route.minElevationMeters.toStringAsFixed(0)} m - ${route.maxElevationMeters.toStringAsFixed(0)} m n.m.',
              style: const TextStyle(
                color: _textMuted,
                fontSize: 10,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 48,
            width: double.infinity,
            color: const Color(0xFF0F1014),
            child: RepaintBoundary(
              child: Semantics(
                image: true,
                label:
                    'Route elevation chart, ${route.minElevationMeters.round()} to ${route.maxElevationMeters.round()} m',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _ElevationChartPainter(
                      elevationProfile: route.elevationProfile,
                      minElevation: route.minElevationMeters,
                      maxElevation: route.maxElevationMeters,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWaypointsCard(ShoewiseRoute route) {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KEY ROUTE SEGMENTS'.tr(context),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          ...route.waypoints.asMap().entries.map((entry) {
            final idx = entry.key;
            final wp = entry.value;
            final isLast = idx == route.waypoints.length - 1;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: idx == 0
                              ? _appleGreen
                              : (isLast ? _appleRed : _appleBlue),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          idx == 0 ? 'S' : (isLast ? 'C' : '$idx'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (!isLast)
                        Container(
                          width: 1.5,
                          height: 22,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              wp.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              UnitPreferencesService.instance.formatDistance(
                                wp.kilometer,
                                decimals: 1,
                              ),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 10.5,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${wp.surface} • ${wp.description}',
                          style: const TextStyle(
                            color: _textSubtle,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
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

  // ── EXPORT & SHARING HELPERS ───────────────────────────────────────────────

  void _copyRouteSummary(ShoewiseRoute route) {
    Clipboard.setData(ClipboardData(text: route.toShareSummary()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _appleGreen,
        content: Text(
          'Route summary copied to clipboard'.tr(context),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'O Shoewise Planneru'.tr(),
          style: const TextStyle(
            color: _textWhite,
            fontWeight: FontWeight.w700,
            fontSize: 16,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'This advanced AI service analyzes material wear, cushioning integrity, and technical features (such as a carbon plate) of the shoes stored in your Locker.\n\nBased on the selected shoe state, it automatically generates a route with a terrain profile and surface ratio that maximizes shoe performance while minimizing injury risk.'
              .tr(context),
          style: const TextStyle(
            color: _textMuted,
            height: 1.45,
            fontSize: 12.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              HapticService.selection();
              Navigator.of(context).pop();
            },
            child: Text(
              'Got it'.tr(context),
              style: const TextStyle(
                color: _appleCyan,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassmorphicCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: child,
    );
  }
}

// ── CUSTOM ATHLETIC ROUTE & ELEVATION PAINTERS ───────────────────────────────

class _MinimalistRoutePainter extends CustomPainter {
  final bool isCarbon;
  final double wearFactor;
  final double targetDistanceKm;

  _MinimalistRoutePainter({
    required this.isCarbon,
    required this.wearFactor,
    required this.targetDistanceKm,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle athletic secondary track context
    final bgRoadPaint = Paint()
      ..color = const Color(0xFF222630)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Background road network lines
    canvas.drawLine(
      Offset(size.width * 0.1, size.height * 0.25),
      Offset(size.width * 0.9, size.height * 0.25),
      bgRoadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.05, size.height * 0.72),
      Offset(size.width * 0.95, size.height * 0.72),
      bgRoadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.28, size.height * 0.08),
      Offset(size.width * 0.28, size.height * 0.92),
      bgRoadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.72, size.height * 0.08),
      Offset(size.width * 0.72, size.height * 0.92),
      bgRoadPaint,
    );

    // Active Running Route Path
    final path = Path();
    final Color routeColor = isCarbon
        ? const Color(0xFF5E5CE6) // Apple Indigo for carbon speed
        : (wearFactor > 0.85
              ? const Color(0xFFFF9F0A) // Apple Amber for prehab caution
              : const Color(0xFF0A84FF)); // Apple Blue standard

    if (isCarbon) {
      // Speed oval (clean stadium & road style)
      path.addOval(
        Rect.fromCenter(
          center: center,
          width: size.width * 0.72,
          height: size.height * 0.60,
        ),
      );
    } else if (wearFactor > 0.85) {
      // Soft curving trail loop
      path.moveTo(center.dx - size.width * 0.32, center.dy);
      path.quadraticBezierTo(
        center.dx - size.width * 0.18,
        center.dy - size.height * 0.36,
        center.dx,
        center.dy - size.height * 0.28,
      );
      path.quadraticBezierTo(
        center.dx + size.width * 0.22,
        center.dy - size.height * 0.18,
        center.dx + size.width * 0.32,
        center.dy,
      );
      path.quadraticBezierTo(
        center.dx + size.width * 0.18,
        center.dy + size.height * 0.36,
        center.dx,
        center.dy + size.height * 0.22,
      );
      path.quadraticBezierTo(
        center.dx - size.width * 0.25,
        center.dy + size.height * 0.12,
        center.dx - size.width * 0.32,
        center.dy,
      );
    } else {
      // Balanced mixed loop
      path.moveTo(center.dx - size.width * 0.35, center.dy);
      path.cubicTo(
        center.dx - size.width * 0.18,
        center.dy - size.height * 0.40,
        center.dx + size.width * 0.18,
        center.dy - size.height * 0.30,
        center.dx + size.width * 0.35,
        center.dy,
      );
      path.cubicTo(
        center.dx + size.width * 0.18,
        center.dy + size.height * 0.40,
        center.dx - size.width * 0.18,
        center.dy + size.height * 0.30,
        center.dx - size.width * 0.35,
        center.dy,
      );
    }

    // Outer subtle contrast border
    final outerBorderPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5;
    canvas.drawPath(path, outerBorderPaint);

    // Primary route stroke (crisp and clean)
    final trackPaint = Paint()
      ..color = routeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, trackPaint);

    // Start Marker (Green Ring with Dot)
    final startOffset = Offset(center.dx - size.width * 0.32, center.dy);
    final startBg = Paint()
      ..color = const Color(0xFF30D158)
      ..style = PaintingStyle.fill;
    final startBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(startOffset, 5.0, startBg);
    canvas.drawCircle(startOffset, 5.0, startBorder);

    // Directional chevrons along the route
    final dirPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final topChevron = Offset(center.dx, center.dy - size.height * 0.30);
    canvas.drawLine(
      Offset(topChevron.dx - 3, topChevron.dy - 3),
      Offset(topChevron.dx + 2, topChevron.dy),
      dirPaint,
    );
    canvas.drawLine(
      Offset(topChevron.dx - 3, topChevron.dy + 3),
      Offset(topChevron.dx + 2, topChevron.dy),
      dirPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MinimalistRoutePainter oldDelegate) =>
      oldDelegate.isCarbon != isCarbon ||
      oldDelegate.wearFactor != wearFactor ||
      oldDelegate.targetDistanceKm != targetDistanceKm;
}

class _ElevationChartPainter extends CustomPainter {
  final List<ElevationPoint> elevationProfile;
  final double minElevation;
  final double maxElevation;

  _ElevationChartPainter({
    required this.elevationProfile,
    required this.minElevation,
    required this.maxElevation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (elevationProfile.isEmpty) {
      // Fallback smooth subtle curve
      final path = Path();
      path.moveTo(0, size.height * 0.7);
      path.quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.2,
        size.width,
        size.height * 0.6,
      );

      final strokePaint = Paint()
        ..color = const Color(0xFF64D2FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawPath(path, strokePaint);
      return;
    }

    final diff = math.max(1.0, maxElevation - minElevation);
    final fillPath = Path();
    final strokePath = Path();

    fillPath.moveTo(0, size.height);

    for (int i = 0; i < elevationProfile.length; i++) {
      final ep = elevationProfile[i];
      final x = (i / (elevationProfile.length - 1)) * size.width;
      final normEle = (ep.elevationMeters - minElevation) / diff;
      final y = size.height - (normEle * (size.height * 0.75) + 4.0);

      if (i == 0) {
        fillPath.lineTo(x, y);
        strokePath.moveTo(x, y);
      } else {
        fillPath.lineTo(x, y);
        strokePath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Fill with soft gradient
    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, size.height), [
        const Color(0xFF64D2FF).withValues(alpha: 0.25),
        const Color(0xFF64D2FF).withValues(alpha: 0.0),
      ]);
    canvas.drawPath(fillPath, fillPaint);

    // Stroke line
    final strokePaint = Paint()
      ..color = const Color(0xFF64D2FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(strokePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ElevationChartPainter oldDelegate) =>
      oldDelegate.elevationProfile != elevationProfile;
}
