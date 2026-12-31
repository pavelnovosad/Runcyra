import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import '../../../localization/app_strings.dart';
import '../../../widgets/cyra/cyra_focusable_tap.dart';
import '../../../widgets/cyra/modal_semantics_scope.dart';

import '../../../models/map/route_planning_models.dart';
import '../../../services/haptic_service.dart';
import '../../../services/preferences/unit_preferences_service.dart';

/// Sheet displaying Mapy.cz / Mapy.com Itinerary, Stops, Intermediate Legs, and Athletic Tools.
/// Exactly replicated from authentic screenshots IMG_8081.PNG, IMG_8082.PNG, IMG_8084.PNG.
class RouteItinerarySheet extends StatelessWidget {
  final PlannedRoute route;
  final bool isWeatherEnabled;
  final ValueChanged<bool> onWeatherToggle;
  final String weatherViewType; // 'temperature', 'precipitation', 'wind'
  final ValueChanged<String>? onWeatherViewTypeChanged;
  final bool isAthletePacingEnabled;
  final ValueChanged<bool> onAthletePacingToggle;
  final ValueChanged<List<PlannerStop>> onStopsChanged;
  final ValueChanged<RouteTransportMode> onTransportModeChanged;
  final ValueChanged<BikeSubtype> onBikeSubtypeChanged;
  final ValueChanged<String> onDepartureTimeChanged;
  final VoidCallback onReverseRoute;
  final VoidCallback onAddStop;
  final Function(int index) onInsertStopBetween;
  final VoidCallback onOpenElevationProfile;
  final VoidCallback onExportGpx;
  final VoidCallback onExportFitCourse;
  final VoidCallback onShoeAdvisor;
  final VoidCallback onOfflineDownload;
  final VoidCallback onGenerateLoop;
  final VoidCallback onLiveTracking;
  final VoidCallback onNavigate;
  final VoidCallback onSaveRoute;
  final VoidCallback onShareRoute;
  final VoidCallback onCollapse;
  final int selectedVariantIndex;
  final ValueChanged<int>? onVariantSelected;

  const RouteItinerarySheet({
    super.key,
    required this.route,
    required this.isWeatherEnabled,
    required this.onWeatherToggle,
    this.weatherViewType = 'temperature',
    this.onWeatherViewTypeChanged,
    required this.isAthletePacingEnabled,
    required this.onAthletePacingToggle,
    required this.onStopsChanged,
    required this.onTransportModeChanged,
    required this.onBikeSubtypeChanged,
    required this.onDepartureTimeChanged,
    required this.onReverseRoute,
    required this.onAddStop,
    required this.onInsertStopBetween,
    required this.onOpenElevationProfile,
    required this.onExportGpx,
    required this.onExportFitCourse,
    required this.onShoeAdvisor,
    required this.onOfflineDownload,
    required this.onGenerateLoop,
    required this.onLiveTracking,
    required this.onNavigate,
    required this.onSaveRoute,
    required this.onShareRoute,
    required this.onCollapse,
    this.selectedVariantIndex = 0,
    this.onVariantSelected,
  });

  @override
  Widget build(BuildContext context) {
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
          // Drag handle & Circular Close Button ✕ (IMG_8081.PNG)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Tooltip(
                    message: 'Collapse itinerary'.tr(context),
                    child: CyraFocusableTap(
                      useMaterialInk: true,
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        HapticService.selection();
                        onCollapse();
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Itinerary Body
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Unified Stops Card with Reordering, Intermediate Legs & Leg Insertions (IMG_8081.PNG)
                  _buildUnifiedStopsCard(context),
                  const SizedBox(height: 14),

                  // 2. Transport Modes Selector Bar (IMG_8081.PNG)
                  _buildTransportModesSelector(),
                  const SizedBox(height: 12),

                  // 3. Dropdowns Row: Subtype & Departure Time
                  _buildDropdownRow(context),
                  const SizedBox(height: 14),

                  // 4. Route Variants Row (IMG_8081.PNG)
                  _buildRouteVariantsRow(context),
                  const SizedBox(height: 14),

                  // 5. Booking Lodging Banner (IMG_8082.PNG)
                  _buildLodgingBanner(context),
                  const SizedBox(height: 14),

                  // 6. Tools, Weather, Exports, and Athletic Capabilities
                  _buildToolsAndAthleticSettings(context),
                ],
              ),
            ),
          ),

          // Fixed Bottom Action Bar: Uložit | Navigovat | Sdílet (IMG_8081.PNG)
          _buildBottomFixedPanel(context),
        ],
      ),
    );
  }

  // ── Unified Stops Card (IMG_8081.PNG) ────────────────────────────────────

  Widget _buildUnifiedStopsCard(BuildContext context) {
    final stops = route.stops;
    final legs = route.legs;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.inputBorderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // List of Stops with Reorderable Handles and Intermediate Legs
          // Bounded viewport avoids shrinkWrap: true inside SingleChildScrollView.
          SizedBox(
            height:
                (stops.length * 64.0 +
                        (stops.length > 1 ? (stops.length - 1) * 38.0 : 0.0))
                    .clamp(64.0, 360.0),
            child: ReorderableListView.builder(
              itemCount: stops.length,
              buildDefaultDragHandles: false,
              // TODO(sdk-upgrade): switch to onReorderItem and drop the
              // `if (oldIndex < newIndex) newIndex -= 1;` adjustment when CI
              // upgrades past Flutter 3.41.6.
              onReorder: (oldIndex, newIndex) {
                HapticService.selection();
                onStopsChanged(reorderPlannerStops(stops, oldIndex, newIndex));
              },
              itemBuilder: (context, index) {
                final stop = stops[index];
                final isLast = index == stops.length - 1;

                return Column(
                  key: ValueKey(stop.id),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Individual Stop Row
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          // Drag Handle '= '
                          ReorderableDragStartListener(
                            index: index,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              child: const Icon(
                                Icons.drag_handle_rounded,
                                color: Colors.black45,
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Stop Pin Badge
                          _buildStopPinBadge(index, stop),
                          const SizedBox(width: 12),

                          // Title & Place Name
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  stop.title.tr(context),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  stop.placeName,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),

                          // Single-pointer move up/down alternatives (WCAG 2.2 SC 2.5.7)
                          if (stops.length > 1) ...[
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: const Icon(
                                Icons.arrow_upward_rounded,
                                size: 18,
                              ),
                              color: index > 0
                                  ? Colors.black54
                                  : Colors.black12,
                              tooltip: 'Move up'.tr(context),
                              onPressed: index > 0
                                  ? () {
                                      HapticService.selection();
                                      final list = List<PlannerStop>.from(
                                        stops,
                                      );
                                      final moved = list.removeAt(index);
                                      list.insert(index - 1, moved);
                                      final updated = <PlannerStop>[];
                                      for (int i = 0; i < list.length; i++) {
                                        final isSt = i == 0;
                                        final isDest = i == list.length - 1;
                                        updated.add(
                                          list[i].copyWith(
                                            title: isSt
                                                ? 'Start'
                                                : (isDest
                                                      ? 'Destination'
                                                      : 'Stop ${i + 1}'),
                                            isStart: isSt,
                                            isDestination: isDest,
                                            orderIndex: i,
                                          ),
                                        );
                                      }
                                      onStopsChanged(updated);
                                    }
                                  : null,
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: const Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                              ),
                              color: index < stops.length - 1
                                  ? Colors.black54
                                  : Colors.black12,
                              tooltip: 'Move down'.tr(context),
                              onPressed: index < stops.length - 1
                                  ? () {
                                      HapticService.selection();
                                      final list = List<PlannerStop>.from(
                                        stops,
                                      );
                                      final moved = list.removeAt(index);
                                      list.insert(index + 1, moved);
                                      final updated = <PlannerStop>[];
                                      for (int i = 0; i < list.length; i++) {
                                        final isSt = i == 0;
                                        final isDest = i == list.length - 1;
                                        updated.add(
                                          list[i].copyWith(
                                            title: isSt
                                                ? 'Start'
                                                : (isDest
                                                      ? 'Destination'
                                                      : 'Stop ${i + 1}'),
                                            isStart: isSt,
                                            isDestination: isDest,
                                            orderIndex: i,
                                          ),
                                        );
                                      }
                                      onStopsChanged(updated);
                                    }
                                  : null,
                            ),
                          ],

                          // Delete button (allowed when more than 2 stops)
                          if (stops.length > 2)
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AppTheme.shellMuted,
                              ),
                              onPressed: () async {
                                HapticService.selection();
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    scrollable: true,
                                    title: Text(
                                      'Remove route stop?'.tr(dialogContext),
                                    ),
                                    content: Text(
                                      'Remove "{name}" from this itinerary?'
                                          .trWith({
                                            'name':
                                                stops[index]
                                                    .placeName
                                                    .isNotEmpty
                                                ? stops[index].placeName
                                                : stops[index].title,
                                          }, dialogContext),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.of(
                                          dialogContext,
                                        ).pop(false),
                                        child: Text('Cancel'.tr(dialogContext)),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.of(
                                          dialogContext,
                                        ).pop(true),
                                        style: TextButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xFFB91C1C,
                                          ),
                                        ),
                                        child: Text('Remove'.tr(dialogContext)),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true || !context.mounted) {
                                  return;
                                }
                                final updated = List<PlannerStop>.from(stops)
                                  ..removeAt(index);
                                onStopsChanged(updated);
                              },
                              tooltip: 'Delete stop'.tr(context),
                            ),
                        ],
                      ),
                    ),

                    // Intermediate Leg with '+' Insertion Button (IMG_8081.PNG)
                    if (!isLast)
                      _buildIntermediateLegRow(
                        context: context,
                        index: index,
                        leg: index < legs.length ? legs[index] : null,
                      ),
                  ],
                );
              },
            ),
          ),

          // Divider before card bottom bar
          Divider(height: 1, color: Colors.grey.shade200),

          // Card Bottom Bar: + Přidat zastávku & ⇅ Swap (IMG_8081.PNG)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // + Add stop
                CyraFocusableTap(
                  useMaterialInk: true,
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    HapticService.selection();
                    onAddStop();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          color: AppTheme.accessibleGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Add stop'.tr(context),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.accessibleGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Swap start and destination
                Tooltip(
                  message: 'Swap start and destination'.tr(context),
                  child: CyraFocusableTap(
                    useMaterialInk: true,
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      HapticService.selection();
                      onReverseRoute();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      child: const Icon(
                        Icons.swap_vert_rounded,
                        color: Colors.black87,
                        size: 22,
                      ),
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

  Widget _buildStopPinBadge(int index, PlannerStop stop) {
    if (stop.isStart || index == 0) {
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE53935), width: 2.5),
        ),
        child: Center(
          child: Text(
            'A',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: AppTheme.resolveLightStatusTone(
                const Color(0xFFE53935),
                surface: AppTheme.shellSurface,
              ),
            ),
          ),
        ),
      );
    }

    if (stop.isDestination || index == route.stops.length - 1) {
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE53935), width: 2.5),
        ),
        child: const Center(
          child: Icon(Icons.flag_rounded, size: 14, color: Color(0xFFE53935)),
        ),
      );
    }

    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE53935), width: 2),
      ),
      child: Center(
        child: Text(
          '${index + 1}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: AppTheme.resolveLightStatusTone(
              const Color(0xFFE53935),
              surface: AppTheme.shellSurface,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntermediateLegRow({
    required BuildContext context,
    required int index,
    required RouteLeg? leg,
  }) {
    final distText = leg != null
        ? leg.summaryText
        : '+ ${'Add waypoint'.tr(context)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
      child: Row(
        children: [
          // Dotted connector
          Container(width: 2, height: 22, color: Colors.grey.shade300),
          const SizedBox(width: 14),

          // '+' Green Button with leg distance/time
          CyraFocusableTap(
            useMaterialInk: true,
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticService.selection();
              onInsertStopBetween(index);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.inputBorderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00A300),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.add, size: 12, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    distText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Transport Modes Selector Bar (IMG_8081.PNG) ──────────────────────────

  Widget _buildTransportModesSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: RouteTransportMode.values.map((mode) {
            final isSelected = route.transportMode == mode;
            return Tooltip(
              message: mode.label,
              child: CyraFocusableTap(
                selected: isSelected,
                checked: isSelected,
                inMutuallyExclusiveGroup: true,
                useMaterialInk: true,
                enforceMinTargetSize: false,
                onTap: () {
                  HapticService.selection();
                  onTransportModeChanged(mode);
                },
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF00A300)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    mode.icon,
                    size: 20,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Dropdowns: Subtype & Departure Time ──────────────────────────────────

  Widget _buildDropdownRow(BuildContext context) {
    return Row(
      children: [
        // Subtype Pill: Silniční kolo 🚲 ⌵
        Expanded(
          child: CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showSubtypePicker(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.inputBorderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      '${route.bikeSubtype.label} 🚲',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: Colors.black54,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Departure Time Pill: Odjezd nyní ⌵
        Expanded(
          child: CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showDepartureTimePicker(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.inputBorderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      route.departureTime,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: Colors.black54,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showSubtypePicker(BuildContext context) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Sport and bike type'.tr(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Sport and bike type'.tr(ctx),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const Divider(),
                ...BikeSubtype.values.map((subtype) {
                  final isSelected = subtype == route.bikeSubtype;
                  return ListTile(
                    leading: Icon(
                      subtype.icon,
                      color: isSelected
                          ? AppTheme.accessibleGreen
                          : Colors.black87,
                    ),
                    title: Text(
                      subtype.label,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isSelected
                            ? AppTheme.accessibleGreen
                            : Colors.black87,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppTheme.accessibleGreen,
                          )
                        : null,
                    onTap: () {
                      HapticService.selection();
                      Navigator.pop(ctx);
                      onBikeSubtypeChanged(subtype);
                    },
                  );
                }),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDepartureTimePicker(BuildContext context) {
    final times = [
      'Depart now'.tr(context),
      'In 15 min'.tr(context),
      'In 30 min'.tr(context),
      'In 1 hour'.tr(context),
      'Tomorrow morning (8:00)'.tr(context),
    ];
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Departure time'.tr(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Departure time'.tr(ctx),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const Divider(),
                ...times.map((t) {
                  final isSelected = t == route.departureTime;
                  return ListTile(
                    title: Text(
                      t,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isSelected
                            ? AppTheme.accessibleGreen
                            : Colors.black87,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppTheme.accessibleGreen,
                          )
                        : null,
                    onTap: () {
                      HapticService.selection();
                      Navigator.pop(ctx);
                      onDepartureTimeChanged(t);
                    },
                  );
                }),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Route Variants Row (IMG_8081.PNG) ────────────────────────────────────

  Widget _buildRouteVariantsRow(BuildContext context) {
    // Primary route
    final v1Time = route.formattedDuration;
    final v1Dist = route.formattedDistance;

    // Simulated alternatives for realistic Mapy.cz experience
    final double alt2Dist = route.totalDistanceKm * 1.15;
    final double alt2Min = route.totalDurationMinutes * 1.18;
    final String v2Time = alt2Min >= 60
        ? '${alt2Min ~/ 60}:${(alt2Min % 60).round().toString().padLeft(2, '0')} h'
        : '${alt2Min.round()} min';
    final units = UnitPreferencesService.instance;
    final String v2Dist = units.isImperial
        ? units.formatDistance(alt2Dist, decimals: alt2Dist >= 10 ? 0 : 1)
        : (alt2Dist >= 10
              ? '${alt2Dist.round()} km'
              : '${alt2Dist.toStringAsFixed(1).replaceAll('.', ',')} km');

    final double alt3Dist = route.totalDistanceKm * 1.25;
    final double alt3Min = route.totalDurationMinutes * 1.30;
    final String v3Time = alt3Min >= 60
        ? '${alt3Min ~/ 60}:${(alt3Min % 60).round().toString().padLeft(2, '0')} h'
        : '${alt3Min.round()} min';
    final String v3Dist = units.isImperial
        ? units.formatDistance(alt3Dist, decimals: alt3Dist >= 10 ? 0 : 1)
        : (alt3Dist >= 10
              ? '${alt3Dist.round()} km'
              : '${alt3Dist.toStringAsFixed(1).replaceAll('.', ',')} km');

    final variants = [
      {'time': v1Time, 'dist': v1Dist, 'desc': 'Recommended'.tr(context)},
      {'time': v2Time, 'dist': v2Dist, 'desc': 'Via bike path'.tr(context)},
      {'time': v3Time, 'dist': v3Dist, 'desc': 'Quieter'.tr(context)},
    ];

    return Builder(
      builder: (context) {
        final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
        Widget buildVariantCard(int index) {
          final isSelected = index == selectedVariantIndex;
          final v = variants[index];

          return CyraFocusableTap(
            selected: isSelected,
            checked: isSelected,
            inMutuallyExclusiveGroup: true,
            useMaterialInk: true,
            enforceMinTargetSize: false,
            onTap: () {
              HapticService.selection();
              onVariantSelected?.call(index);
            },
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minWidth: 130),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.accessibleBlue
                    : const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.accessibleBlue
                      : AppTheme.inputBorderColor,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        v['time']!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: isSelected ? Colors.white : Colors.black87,
                        ),
                      ),
                      Text(
                        '| ${v['dist']}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    v['desc']!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.92)
                          : AppTheme.shellMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: largeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < variants.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        buildVariantCard(i),
                      ],
                    ],
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        for (var i = 0; i < variants.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          buildVariantCard(i),
                        ],
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  // ── Lodging Banner (IMG_8082.PNG) ────────────────────────────────────────

  Widget _buildLodgingBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFF003580),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Center(
              child: Text(
                'B.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Find lodging at destination'.tr(context),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  'Booking.com hotels and guesthouses'.tr(context),
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
        ],
      ),
    );
  }

  // ── Tools, Weather & Athletic Settings (IMG_8082.PNG & IMG_8084.PNG) ─────

  Widget _buildToolsAndAthleticSettings(BuildContext context) {
    return Column(
      children: [
        // 1. Počasí na trase (Expandable weather control from IMG_8084.PNG)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.inputBorderColor),
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0288D1).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.wb_sunny_rounded,
                    color: Color(0xFF0288D1),
                    size: 20,
                  ),
                ),
                title: Text(
                  'Weather on route'.tr(context),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                subtitle: Text(
                  isWeatherEnabled
                      ? 'Forecast and wind direction along route enabled'.tr(
                          context,
                        )
                      : 'Show temperature, precipitation, and headwind / tailwind'
                            .tr(context),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.shellMuted,
                  ),
                ),
                trailing: Semantics(
                  label: 'Weather on route'.tr(context),
                  child: Switch.adaptive(
                    value: isWeatherEnabled,
                    activeTrackColor: AppTheme.accessibleGreen,
                    onChanged: (val) {
                      HapticService.selection();
                      onWeatherToggle(val);
                    },
                  ),
                ),
              ),

              // Weather Sub-controls if toggled ON (IMG_8084.PNG)
              if (isWeatherEnabled) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    children: [
                      // Segmented Bar: [ Temp ] | [ Precip ] | [ Wind ]
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Semantics(
                          role: SemanticsRole.radioGroup,
                          container: true,
                          explicitChildNodes: true,
                          child: Row(
                            children: [
                              _buildWeatherSegment(
                                label: 'Temperature'.tr(context),
                                id: 'temperature',
                                icon: Icons.thermostat_rounded,
                              ),
                              _buildWeatherSegment(
                                label: 'Precipitation'.tr(context),
                                id: 'precipitation',
                                icon: Icons.water_drop_rounded,
                              ),
                              _buildWeatherSegment(
                                label: 'Wind'.tr(context),
                                id: 'wind',
                                icon: Icons.air_rounded,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Departure time display & View on Map button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Departure: Now'.tr(context),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          CyraFocusableTap(
                            useMaterialInk: true,
                            onTap: () {
                              HapticService.selection();
                              onCollapse(); // Collapses to show map weather bubbles (IMG_8087.PNG)
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                '${'Show on map'.tr(context)} →',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0066FF),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // 2. Export (GPX / FIT Course - IMG_8082.PNG)
        _buildActionTile(
          icon: Icons.file_upload_outlined,
          iconColor: const Color(0xFF0066FF),
          title: 'Export'.tr(context),
          subtitle: 'Save or share as a GPX file or FIT Course'.tr(context),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: () => _showExportSheet(context),
        ),

        // 3. Elevation profile (Opens State C - IMG_8082.PNG)
        _buildActionTile(
          icon: Icons.show_chart_rounded,
          iconColor: const Color(0xFF00A300),
          title: 'Elevation profile'.tr(context),
          subtitle:
              'Opens detailed breakdown of elevation, grades, and surfaces'.tr(
                context,
              ),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: onOpenElevationProfile,
        ),

        // 4. Recommended shoe (Shoe Surface Matcher)
        _buildActionTile(
          icon: Icons.directions_run_rounded,
          iconColor: const Color(0xFFAB47BC),
          title: 'Shoe wear forecast'.tr(context),
          subtitle: '{shoe} (saves {pct}% foam)'.trWith({
            'shoe': route.shoeRecommendation.shoeName,
            'pct': '${route.shoeRecommendation.foamSavedPercent.round()}',
          }, context),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: onShoeAdvisor,
        ),

        // 5. Personalized runner pace (VDOT & Minetti)
        _buildActionTile(
          icon: Icons.speed_rounded,
          iconColor: const Color(0xFF26A69A),
          title: 'Runner pace (VDOT & Minetti)'.tr(context),
          subtitle: isAthletePacingEnabled
              ? 'Pace adjusted for grade and VDOT: {pace}'.trWith({
                  'pace': UnitPreferencesService.instance
                      .formatPaceSecondsPerKm(
                        route.athletePacing.flatPaceMinPerKm * 60,
                      ),
                }, context)
              : 'Use profile VDOT instead of generic hiking time'.tr(context),
          trailing: Semantics(
            label: 'Runner pace (VDOT & Minetti)'.tr(context),
            child: Switch.adaptive(
              value: isAthletePacingEnabled,
              activeTrackColor: const Color(0xFF00A300),
              onChanged: (val) {
                HapticService.selection();
                onAthletePacingToggle(val);
              },
            ),
          ),
        ),

        // 6. Offline route corridor download
        _buildActionTile(
          icon: Icons.download_rounded,
          iconColor: const Color(0xFF5C6BC0),
          title: 'Download route offline'.tr(context),
          subtitle:
              'Save tiles in a {distance} corridor for areas without signal'
                  .trWith({
                    'distance': UnitPreferencesService.instance.formatDistance(
                      2,
                      decimals: UnitPreferencesService.instance.isImperial
                          ? 1
                          : 0,
                    ),
                  }, context),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: onOfflineDownload,
        ),

        // 7. Loop generator
        _buildActionTile(
          icon: Icons.loop_rounded,
          iconColor: const Color(0xFFEF5350),
          title: 'Loop generator'.tr(context),
          subtitle: 'Generate a custom loop favoring softer surfaces'.tr(
            context,
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: onGenerateLoop,
        ),

        // 8. Live tracking link
        _buildActionTile(
          icon: Icons.radar_rounded,
          iconColor: const Color(0xFF00ACC1),
          title: 'Live route sharing (Live Link)'.tr(context),
          subtitle: 'Live location link for family on Mapy.com'.tr(context),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppTheme.shellMuted,
          ),
          onTap: onLiveTracking,
        ),
      ],
    );
  }

  Widget _buildWeatherSegment({
    required String label,
    required String id,
    required IconData icon,
  }) {
    final isSelected = weatherViewType == id;
    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        checked: isSelected,
        inMutuallyExclusiveGroup: true,
        useMaterialInk: true,
        expand: true,
        onTap: () {
          HapticService.selection();
          onWeatherViewTypeChanged?.call(id);
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? const Color(0xFF0066FF) : Colors.black54,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? const Color(0xFF0066FF) : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showExportSheet(BuildContext context) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Route export options'.tr(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Route export options'.tr(ctx),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.file_download_rounded,
                    color: Color(0xFF0066FF),
                  ),
                  title: Text(
                    'Export as GPX'.tr(ctx),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Compatible with all sports apps and GPS devices'.tr(ctx),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onExportGpx();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.watch_rounded,
                    color: Color(0xFF00A300),
                  ),
                  title: Text(
                    'Send to watch (Garmin / Apple Watch)'.tr(ctx),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Generates a .FIT Course with turn-by-turn alerts'.tr(ctx),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onExportFitCourse();
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.inputBorderColor),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: AppTheme.resolveLightForeground(
              iconColor,
              const Color(0xFFF9FAFB),
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 11, color: AppTheme.shellMuted),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailing,
        onTap: () {
          if (onTap != null) {
            HapticService.selection();
            onTap();
          }
        },
      ),
    );
  }

  // ── Fixed Bottom Panel (IMG_8081.PNG) ────────────────────────────────────

  Widget _buildBottomFixedPanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          // ☆ Uložit
          OutlinedButton.icon(
            onPressed: () {
              HapticService.selection();
              onSaveRoute();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.black87,
              side: const BorderSide(color: AppTheme.outlinedButtonBorderColor),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).withFocusRingSide(),
            icon: const Icon(Icons.star_border_rounded, size: 18),
            label: Text(
              'Save'.tr(context),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),

          // ▲ Navigate (dominant green)
          Expanded(
            child: FilledButton.icon(
              onPressed: () {
                HapticService.heavy();
                onNavigate();
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF00A300),
                foregroundColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF00A300),
                ),
                iconColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFF00A300),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 2,
              ).withDualContrastFocus(),
              icon: const Icon(Icons.navigation_rounded, size: 18),
              label: Text(
                '▲ ${'Navigate'.tr(context)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // ↥ Sdílet
          Tooltip(
            message: 'Share'.tr(context),
            child: OutlinedButton(
              onPressed: () {
                HapticService.selection();
                onShareRoute();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black87,
                side: const BorderSide(
                  color: AppTheme.outlinedButtonBorderColor,
                ),
                padding: const EdgeInsets.all(12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withFocusRingSide(),
              child: const Icon(Icons.ios_share_rounded, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pure helper that moves a planner stop from [oldIndex] to [newIndex] using
/// `ReorderableListView.onReorder` pre-removal index semantics and reassigns
/// `Start` / `Bod N` / `Cíl` flags and `orderIndex`.
List<PlannerStop> reorderPlannerStops(
  List<PlannerStop> stops,
  int oldIndex,
  int newIndex,
) {
  var targetIndex = newIndex;
  if (oldIndex < targetIndex) targetIndex -= 1;
  final list = List<PlannerStop>.from(stops);
  final moved = list.removeAt(oldIndex);
  list.insert(targetIndex, moved);

  final updated = <PlannerStop>[];
  for (var i = 0; i < list.length; i++) {
    final isStart = i == 0;
    final isDestination = i == list.length - 1;
    final title = isStart
        ? 'Start'
        : (isDestination ? 'Destination' : 'Stop ${i + 1}');
    updated.add(
      list[i].copyWith(
        title: title,
        isStart: isStart,
        isDestination: isDestination,
        orderIndex: i,
      ),
    );
  }
  return updated;
}
