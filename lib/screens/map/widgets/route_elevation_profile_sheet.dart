import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/map/route_planning_models.dart';
import '../../../services/haptic_service.dart';
import '../../../services/preferences/unit_preferences_service.dart';

/// Sheet displaying Mapy.cz Elevation Profile, Terrain Slopes, and Surface breakdown.
/// Faithful replica of Mapy.com (IMG_8085.PNG & IMG_8086.PNG).
class RouteElevationProfileSheet extends StatefulWidget {
  final PlannedRoute route;
  final ValueChanged<RouteElevationPoint?> onScrubPointChanged;
  final VoidCallback onBackToItinerary;

  const RouteElevationProfileSheet({
    super.key,
    required this.route,
    required this.onScrubPointChanged,
    required this.onBackToItinerary,
  });

  @override
  State<RouteElevationProfileSheet> createState() =>
      _RouteElevationProfileSheetState();
}

class _RouteElevationProfileSheetState
    extends State<RouteElevationProfileSheet> {
  final ValueNotifier<({double? fraction, RouteElevationPoint? point})>
  _scrubNotifier =
      ValueNotifier<({double? fraction, RouteElevationPoint? point})>((
        fraction: null,
        point: null,
      ));
  bool _showHelpCard = true;
  bool _chartFocused = false;

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _scrubNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final extremes = route.elevationExtremes;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header matching IMG_8085.PNG exactly (Big 3 km | 11 min | Close X)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  route.formattedDistance,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  route.formattedDuration,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                // Circular close button (IMG_8085.PNG)
                Tooltip(
                  message: 'Zpět na itinerář',
                  child: InkWell(
                    onTap: () {
                      HapticService.selection();
                      widget.onBackToItinerary();
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.grey.shade300,
                          width: 0.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Práce s grafem tip card (IMG_8085.PNG)
                  if (_showHelpCard) ...[
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Práce s grafem',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Skrýt nápovědu',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: Colors.black54,
                                ),
                                onPressed: () =>
                                    setState(() => _showHelpCard = false),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Přidržením prstu na grafu výškového profilu zjistíte informace pro daný bod. Graf lze také přibližovat a oddalovat gestem.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                              height: 1.38,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 2x2 Elevation Extremes (IMG_8085.PNG)
                  _buildElevationExtremesGrid(extremes),
                  const SizedBox(height: 16),

                  // Interactive Elevation Profile Chart (IMG_8085.PNG)
                  _buildInteractiveChart(route),
                  const SizedBox(height: 16),

                  // Segmented horizontal road-type strip below chart
                  _buildSegmentedRoadStrip(route),
                  const SizedBox(height: 16),

                  // Runcyra Pro green banner (replacing Mapy Premium banner)
                  _buildProBanner(),
                  const SizedBox(height: 20),

                  // Tabular Breakdown: Převýšení, Povrch, Druh komunikací (IMG_8086.PNG)
                  _buildTabularBreakdown(route),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildElevationExtremesGrid(ElevationExtremes extremes) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    Icons.arrow_drop_up_rounded,
                    size: 24,
                    color: Colors.black,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${extremes.maxAltitudeM.round()} m n. m.',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 24,
                    color: Colors.black,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${extremes.minAltitudeM.round()} m n. m.',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    Icons.trending_up_rounded,
                    size: 22,
                    color: Colors.black,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    UnitPreferencesService.instance.formatElevation(
                      extremes.totalAscentM,
                    ),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    Icons.trending_down_rounded,
                    size: 22,
                    color: Colors.black,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    UnitPreferencesService.instance.formatElevation(
                      extremes.totalDescentM,
                    ),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF81C784).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0xFF00A300),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Runcyra Pro Odemčeno',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: Color(0xFF1B5E20),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Barevné převýšení, sklony a povrchy trvale odemčeny',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF2E7D32)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveChart(PlannedRoute route) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        const double height = 180.0;

        return FocusableActionDetector(
          onShowFocusHighlight: (focused) {
            if (_chartFocused != focused && mounted) {
              setState(() => _chartFocused = focused);
            }
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.arrowLeft):
                DirectionalFocusIntent(TraversalDirection.left),
            SingleActivator(LogicalKeyboardKey.arrowRight):
                DirectionalFocusIntent(TraversalDirection.right),
          },
          actions: <Type, Action<Intent>>{
            DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
              onInvoke: (intent) {
                final cur = _scrubNotifier.value.fraction ?? 0.5;
                final step = intent.direction == TraversalDirection.right
                    ? 0.05
                    : -0.05;
                final next = (cur + step).clamp(0.0, 1.0);
                _handleScrub(Offset(next * width, 0), width, route);
                return null;
              },
            ),
          },
          child: Semantics(
            label: 'Elevation profile scrubber. Use left and right arrow keys.',
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: _chartFocused
                    ? Border.all(color: const Color(0xFF0055CC), width: 2.5)
                    : null,
              ),
              child: GestureDetector(
                onHorizontalDragStart: (details) =>
                    _handleScrub(details.localPosition, width, route),
                onHorizontalDragUpdate: (details) =>
                    _handleScrub(details.localPosition, width, route),
                onHorizontalDragEnd: (_) => _endScrub(),
                onTapUp: (details) =>
                    _handleScrub(details.localPosition, width, route),
                child: Container(
                  width: width,
                  height: height,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ValueListenableBuilder<({double? fraction, RouteElevationPoint? point})>(
                      valueListenable: _scrubNotifier,
                      builder: (context, scrub, _) {
                        final scrubFraction = scrub.fraction;
                        final activeScrubPoint = scrub.point;
                        return Stack(
                          children: [
                            RepaintBoundary(
                              child: Semantics(
                                image: true,
                                label:
                                    'Elevation profile, ${UnitPreferencesService.instance.formatDistance(route.totalDistanceKm, decimals: 1)}, '
                                    'ascent ${UnitPreferencesService.instance.formatElevation(route.elevationExtremes.totalAscentM)}, '
                                    'descent ${UnitPreferencesService.instance.formatElevation(route.elevationExtremes.totalDescentM)}, '
                                    'peak ${UnitPreferencesService.instance.formatElevation(route.elevationExtremes.maxAltitudeM)}',
                                child: CustomPaint(
                                  size: Size(width, height),
                                  painter: _ElevationProfilePainter(
                                    route: route,
                                    scrubFraction: scrubFraction,
                                    isImperial: UnitPreferencesService
                                        .instance
                                        .isImperial,
                                  ),
                                ),
                              ),
                            ),

                            // Scrubber tooltip bubble
                            if (activeScrubPoint != null &&
                                scrubFraction != null)
                              Positioned(
                                left: (scrubFraction * width - 60).clamp(
                                  6.0,
                                  width - 126.0,
                                ),
                                top: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1C1C1E),
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${activeScrubPoint.elevationMeters.round()} m n. m.',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        '${UnitPreferencesService.instance.formatDistance(activeScrubPoint.distanceKm, decimals: 1)} | '
                                        '${activeScrubPoint.slopePercent > 0 ? "+" : ""}${activeScrubPoint.slopePercent.toStringAsFixed(1)}%',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleScrub(Offset localPos, double width, PlannedRoute route) {
    final double fraction = (localPos.dx / width).clamp(0.0, 1.0);
    final targetKm = fraction * route.totalDistanceKm;

    RouteElevationPoint? matched;
    double minDiff = double.infinity;
    for (final pt in route.elevationProfile) {
      final diff = (pt.distanceKm - targetKm).abs();
      if (diff < minDiff) {
        minDiff = diff;
        matched = pt;
      }
    }

    _scrubNotifier.value = (fraction: fraction, point: matched);

    widget.onScrubPointChanged(matched);
  }

  void _endScrub() {}

  Widget _buildSegmentedRoadStrip(PlannedRoute route) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '0 ${UnitPreferencesService.instance.distanceUnit}',
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
            ),
            Text(
              UnitPreferencesService.instance.formatDistance(
                route.totalDistanceKm / 2,
                decimals: 0,
              ),
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
            ),
            Text(
              route.formattedDistance,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 8,
            width: double.infinity,
            color: Colors.grey.shade200,
            child: Row(
              children: route.roadTypeStats.map((item) {
                return Expanded(
                  flex: math.max(1, (item.percentage * 10).round()),
                  child: Container(color: item.roadType.color),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabularBreakdown(PlannedRoute route) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Převýšení (Screenshot 4)
        _buildSectionHeader('Převýšení'),
        const SizedBox(height: 8),
        _buildSlopeBreakdownTable(route.slopeStats),
        const SizedBox(height: 16),

        // 2. Povrch komunikací
        _buildSectionHeader('Povrch komunikací'),
        const SizedBox(height: 8),
        _buildSurfaceBreakdownTable(route.surfaceStats),
        const SizedBox(height: 16),

        // 3. Druh komunikací
        _buildSectionHeader('Druh komunikací'),
        const SizedBox(height: 8),
        _buildRoadTypeBreakdownTable(route.roadTypeStats),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Semantics(
      header: true,
      headingLevel: 2,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Colors.black87,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  Widget _buildSlopeBreakdownTable(List<SlopeStatItem> stats) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const SizedBox(width: 24),
                const Expanded(flex: 2, child: SizedBox()),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Stoupání',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                Text(
                  'Klesání',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          ...stats.map((item) {
            final units = UnitPreferencesService.instance;
            final climbStr = units.isImperial
                ? units.formatDistance(item.distanceClimbKm, decimals: 1)
                : (item.distanceClimbKm < 1.0
                      ? '${(item.distanceClimbKm * 1000).round()} m'
                      : '${item.distanceClimbKm.toStringAsFixed(1).replaceAll('.', ',')} km');

            final descentStr = item.distanceDescentKm > 0
                ? (units.isImperial
                      ? units.formatDistance(
                          item.distanceDescentKm,
                          decimals: 1,
                        )
                      : (item.distanceDescentKm < 1.0
                            ? '${(item.distanceDescentKm * 1000).round()} m'
                            : '${item.distanceDescentKm.toStringAsFixed(1).replaceAll('.', ',')} km'))
                : '-';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: item != stats.last
                        ? Colors.grey.shade200
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: item.category.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Text(
                      item.category.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      climbStr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Text(
                    descentStr,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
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

  Widget _buildSurfaceBreakdownTable(List<SurfaceStatItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: items.map((item) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: item != items.last
                      ? Colors.grey.shade200
                      : Colors.transparent,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: item.surfaceType.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.surfaceType.label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Text(
                  UnitPreferencesService.instance.isImperial
                      ? '${UnitPreferencesService.instance.formatDistance(item.distanceKm, decimals: 1)} (${item.percentage.round()} %)'
                      : '${item.distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km (${item.percentage.round()} %)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRoadTypeBreakdownTable(List<RoadTypeStatItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: items.map((item) {
          final units = UnitPreferencesService.instance;
          final distStr = units.isImperial
              ? units.formatDistance(item.distanceKm, decimals: 1)
              : (item.distanceKm < 1.0
                    ? '${(item.distanceKm * 1000).round()} m'
                    : '${item.distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km');

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: item != items.last
                      ? Colors.grey.shade200
                      : Colors.transparent,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 4,
                  decoration: BoxDecoration(
                    color: item.roadType.color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.roadType.label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Text(
                  distStr,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// CustomPainter rendering smooth blue elevation curve with gradient stripes,
/// summit marker triangle, stop pins, and vertical scrubber.
class _ElevationProfilePainter extends CustomPainter {
  static final Map<String, TextPainter> _textPainterCache =
      <String, TextPainter>{};
  static Size? _cachedFillSize;
  static Shader? _cachedFillShader;

  static TextPainter _cachedTextPainter(String text, TextStyle style) {
    final key =
        '$text|${style.color?.toARGB32()}|${style.fontSize}|${style.fontWeight?.value}';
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

  static Shader _fillShaderFor(Size size) {
    if (_cachedFillShader == null || _cachedFillSize != size) {
      _cachedFillSize = size;
      _cachedFillShader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x330066FF), Color(0x080066FF)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    }
    return _cachedFillShader!;
  }

  final PlannedRoute route;
  final double? scrubFraction;
  final bool isImperial;

  _ElevationProfilePainter({
    required this.route,
    required this.scrubFraction,
    required this.isImperial,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final points = route.elevationProfile;
    if (points.isEmpty) return;

    final extremes = route.elevationExtremes;
    final double minAlt = extremes.minAltitudeM;
    final double maxAlt = extremes.maxAltitudeM;
    final double altRange = math.max(10.0, maxAlt - minAlt);

    const double topPadding = 28.0;
    const double bottomPadding = 24.0;
    final double chartHeight = size.height - topPadding - bottomPadding;

    // Helper: converts distance and altitude to Canvas Offset
    Offset toOffset(double km, double alt) {
      final double x = (km / route.totalDistanceKm) * size.width;
      final double normalizedAlt = (alt - minAlt) / altRange;
      final double y = topPadding + (1.0 - normalizedAlt) * chartHeight;
      return Offset(x, y);
    }

    // 0. Dotted horizontal guide lines & altitude labels (IMG_8085.PNG)
    final double stepAlt = altRange > 150
        ? 50.0
        : (altRange > 60 ? 25.0 : 10.0);
    final double startGuide = (minAlt / stepAlt).ceil() * stepAlt;
    final dottedPaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    for (
      double guideAlt = startGuide;
      guideAlt <= maxAlt;
      guideAlt += stepAlt
    ) {
      final o = toOffset(0, guideAlt);
      double curX = 0;
      while (curX < size.width) {
        canvas.drawLine(
          Offset(curX, o.dy),
          Offset(math.min(curX + 4, size.width), o.dy),
          dottedPaint,
        );
        curX += 8;
      }

      final labelPainter = _cachedTextPainter(
        isImperial
            ? '${(guideAlt * UnitPreferencesService.metersToFeet).round()} ft'
            : '${guideAlt.round()} m',
        TextStyle(
          fontSize: 10,
          color: Colors.grey.shade600,
          fontWeight: FontWeight.w600,
        ),
      );
      labelPainter.paint(canvas, Offset(4, o.dy - 12));
    }

    // 1. Draw colored vertical slope stripes under the curve (Screenshot 3 & 4)
    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final o1 = toOffset(p1.distanceKm, p1.elevationMeters);
      final o2 = toOffset(p2.distanceKm, p2.elevationMeters);

      final slopeCat = SlopeCategory.fromPercent(p1.slopePercent);
      if (slopeCat == SlopeCategory.mildClimb ||
          slopeCat == SlopeCategory.moderateClimb ||
          slopeCat == SlopeCategory.steepClimb) {
        final path = Path()
          ..moveTo(o1.dx, o1.dy)
          ..lineTo(o2.dx, o2.dy)
          ..lineTo(o2.dx, size.height - bottomPadding)
          ..lineTo(o1.dx, size.height - bottomPadding)
          ..close();

        final paint = Paint()
          ..color = slopeCat.color.withValues(alpha: 0.55)
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, paint);
      }
    }

    // 2. Build Smooth Elevation Curve Path
    final path = Path();
    final firstOffset = toOffset(
      points.first.distanceKm,
      points.first.elevationMeters,
    );
    path.moveTo(firstOffset.dx, firstOffset.dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = i > 0
          ? toOffset(points[i - 1].distanceKm, points[i - 1].elevationMeters)
          : toOffset(points[i].distanceKm, points[i].elevationMeters);
      final p1 = toOffset(points[i].distanceKm, points[i].elevationMeters);
      final p2 = toOffset(
        points[i + 1].distanceKm,
        points[i + 1].elevationMeters,
      );
      final p3 = i < points.length - 2
          ? toOffset(points[i + 2].distanceKm, points[i + 2].elevationMeters)
          : p2;

      // Catmull-Rom to Cubic Bezier
      final cp1x = p1.dx + (p2.dx - p0.dx) / 6;
      final cp1y = p1.dy + (p2.dy - p0.dy) / 6;
      final cp2x = p2.dx - (p3.dx - p1.dx) / 6;
      final cp2y = p2.dy - (p3.dy - p1.dy) / 6;

      path.cubicTo(cp1x, cp1y, cp2x, cp2y, p2.dx, p2.dy);
    }

    // Gradient fill under the curve
    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height - bottomPadding)
      ..lineTo(0, size.height - bottomPadding)
      ..close();

    final fillPaint = Paint()
      ..shader = _fillShaderFor(size)
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    // Smooth Blue Stroke
    final strokePaint = Paint()
      ..color = const Color(0xFF0066FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    // 3. Absolute Summit Indicator: Black Triangle ▲
    final summitOffset = toOffset(
      extremes.summitDistanceKm,
      extremes.maxAltitudeM,
    );
    final trianglePaint = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.fill;

    final trianglePath = Path()
      ..moveTo(summitOffset.dx, summitOffset.dy - 12)
      ..lineTo(summitOffset.dx - 5, summitOffset.dy - 3)
      ..lineTo(summitOffset.dx + 5, summitOffset.dy - 3)
      ..close();
    canvas.drawPath(trianglePath, trianglePaint);

    // Text for summit peak
    final summitPainter = _cachedTextPainter(
      isImperial
          ? '${(extremes.maxAltitudeM * UnitPreferencesService.metersToFeet).round()} ft'
          : '${extremes.maxAltitudeM.round()} m',
      const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: Colors.black87,
      ),
    );
    summitPainter.paint(
      canvas,
      Offset(
        (summitOffset.dx - summitPainter.width / 2).clamp(
          4.0,
          size.width - summitPainter.width - 4,
        ),
        summitOffset.dy - 25,
      ),
    );

    // 3b. Lowest Point Indicator: Black Downward Triangle ▼ (IMG_8085.PNG)
    RouteElevationPoint lowestPt = points.first;
    for (final pt in points) {
      if (pt.elevationMeters < lowestPt.elevationMeters) {
        lowestPt = pt;
      }
    }
    final lowestOffset = toOffset(
      lowestPt.distanceKm,
      lowestPt.elevationMeters,
    );
    final lowestTrianglePath = Path()
      ..moveTo(lowestOffset.dx, lowestOffset.dy + 8)
      ..lineTo(lowestOffset.dx - 4, lowestOffset.dy + 1)
      ..lineTo(lowestOffset.dx + 4, lowestOffset.dy + 1)
      ..close();
    canvas.drawPath(lowestTrianglePath, trianglePaint);

    // 3c. Brown Baseline with Kilometer Ticks (IMG_8085.PNG)
    final baselineY = size.height - bottomPadding;
    final baselinePaint = Paint()
      ..color = const Color(0xFF8D6E63)
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      baselinePaint,
    );

    // Ticks
    final int totalKm = route.totalDistanceKm.ceil();
    final int tickInterval = totalKm > 20 ? 5 : (totalKm > 8 ? 2 : 1);
    for (int km = tickInterval; km <= totalKm; km += tickInterval) {
      final double tx = (km / route.totalDistanceKm) * size.width;
      if (tx <= size.width) {
        canvas.drawLine(
          Offset(tx, baselineY),
          Offset(tx, baselineY + 5),
          baselinePaint,
        );
        final tp = _cachedTextPainter(
          isImperial
              ? '${(km * UnitPreferencesService.kmToMiles).toStringAsFixed(1)} mi'
              : '$km km',
          TextStyle(
            fontSize: 10,
            color: Colors.grey.shade700,
            fontWeight: FontWeight.w600,
          ),
        );
        tp.paint(canvas, Offset(tx - tp.width / 2, baselineY + 6));
      }
    }

    // 4. Map Waypoint Stops onto the Elevation Profile: Pins ❷, ❸, ❹, ❺
    double cumulativeKm = 0.0;
    for (int i = 0; i < route.stops.length; i++) {
      if (i > 0 && i - 1 < route.legs.length) {
        cumulativeKm += route.legs[i - 1].distanceKm;
      }

      if (i > 0 && i < route.stops.length - 1) {
        double alt = minAlt;
        for (final pt in points) {
          if (pt.distanceKm >= cumulativeKm) {
            alt = pt.elevationMeters;
            break;
          }
        }

        final pinOffset = toOffset(cumulativeKm, alt);

        final pinBg = Paint()
          ..color = Colors.black
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pinOffset, 9.0, pinBg);

        final pinBorder = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        canvas.drawCircle(pinOffset, 9.0, pinBorder);

        final tp = _cachedTextPainter(
          '${i + 1}',
          const TextStyle(
            color: Colors.white,
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
          ),
        );
        tp.paint(
          canvas,
          Offset(pinOffset.dx - tp.width / 2, pinOffset.dy - tp.height / 2),
        );
      }
    }

    // 5. Scrubber vertical line if user is interacting
    if (scrubFraction != null) {
      final double scrubX = scrubFraction! * size.width;
      final linePaint = Paint()
        ..color = const Color(0xFF0066FF)
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(scrubX, topPadding),
        Offset(scrubX, size.height - bottomPadding),
        linePaint,
      );

      final targetKm = scrubFraction! * route.totalDistanceKm;
      double alt = minAlt;
      for (final pt in points) {
        if (pt.distanceKm >= targetKm) {
          alt = pt.elevationMeters;
          break;
        }
      }
      final scrubPt = toOffset(targetKm, alt);

      final outerDot = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(scrubPt, 6.0, outerDot);

      final innerDot = Paint()
        ..color = const Color(0xFF0066FF)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(scrubPt, 4.0, innerDot);
    }
  }

  @override
  bool shouldRepaint(covariant _ElevationProfilePainter oldDelegate) {
    return oldDelegate.scrubFraction != scrubFraction ||
        oldDelegate.route != route ||
        oldDelegate.isImperial != isImperial;
  }
}
