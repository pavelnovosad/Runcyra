import 'dart:ui' as ui;
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_map/flutter_map.dart';
import '../../localization/app_strings.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../models/privacy_zone.dart';
import '../../services/crash_reporting_service.dart';
import '../../services/haptic_service.dart';
import '../common/single_pointer_zoom_controls.dart';
import '../../services/map/map_config.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';
import '../../theme/app_theme.dart';

/// Modal bottom sheet for configuring up to 3 privacy geofences (Home, Work, School).
///
/// Follows Apple Minimalist design: deep dark `#0C0D10`, frosted glass,
/// SF Pro typography with tabular figures, and subtle tactile haptics.
class PrivacyZoneSettingsSheet extends StatefulWidget {
  const PrivacyZoneSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Privacy zones'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const PrivacyZoneSettingsSheet(),
    );
  }

  @override
  State<PrivacyZoneSettingsSheet> createState() =>
      _PrivacyZoneSettingsSheetState();
}

class _PrivacyZoneSettingsSheetState extends State<PrivacyZoneSettingsSheet> {
  final PrivacyGeofenceService _service = PrivacyGeofenceService.instance;
  final TextEditingController _nameController = TextEditingController(
    text: 'Domov',
  );
  final MapController _mapController = MapController();

  PrivacyZoneType _selectedType = PrivacyZoneType.home;
  double _radiusMeters = 100.0;
  LatLng? _selectedLocation;
  bool _isLoadingGps = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialLocation();
  }

  Future<void> _loadInitialLocation() async {
    await _service.init();
    if (_service.zones.isNotEmpty) {
      final first = _service.zones.first;
      setState(() {
        _selectedLocation = LatLng(first.latitude, first.longitude);
        _radiusMeters = first.radiusMeters;
      });
    } else {
      // Default fallback coordinate (Prague center) until GPS loads
      _selectedLocation = const LatLng(50.0755, 14.4378);
    }
  }

  Future<void> _setCurrentLocationAsHome() async {
    HapticService.selection();
    setState(() {
      _isLoadingGps = true;
      _errorMessage = null;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.'.tr());
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permission was denied.'.tr());
        }
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      setState(() {
        _selectedLocation = LatLng(position.latitude, position.longitude);
        _isLoadingGps = false;
      });
      HapticService.success();
    } catch (e) {
      setState(() {
        _isLoadingGps = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
      HapticService.warning();
    }
  }

  Future<void> _saveNewZone() async {
    if (_selectedLocation == null) return;
    if (!_service.canAddMoreZones) {
      HapticService.error();
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'You can have at most 3 privacy zones.'.tr(context),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
      return;
    }

    final id = 'zone_${DateTime.now().millisecondsSinceEpoch}';
    final zone = PrivacyZone(
      id: id,
      name: _nameController.text.trim().isEmpty
          ? _selectedType.label
          : _nameController.text.trim(),
      type: _selectedType,
      latitude: _selectedLocation!.latitude,
      longitude: _selectedLocation!.longitude,
      radiusMeters: _radiusMeters,
      isEnabled: true,
      createdAt: DateTime.now(),
    );

    HapticService.medium();
    final ok = await _service.saveZone(zone);
    if (ok && mounted) {
      HapticService.success();
      setState(() {
        // Reset form for potential next zone
        _nameController.text = 'Work'.tr(context);
        _selectedType = PrivacyZoneType.work;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final paddingBottom = MediaQuery.of(context).padding.bottom;

    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.90,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF0C0D10).withValues(alpha: 0.94),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              paddingBottom + bottomInset + 16,
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pull Pill
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF30D158,
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFF30D158,
                            ).withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_rounded,
                          color: Color(0xFF30D158),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                '100m Privacy Zone'.tr(context),
                                style: const TextStyle(
                                  fontFamily: 'SF Pro Display',
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            Text(
                              '{count}/{max} active zones (Home, Work, School)'
                                  .tr(context)
                                  .replaceAll(
                                    '{count}',
                                    '${_service.zones.length}',
                                  )
                                  .replaceAll(
                                    '{max}',
                                    '${PrivacyGeofenceService.maxZonesLimit}',
                                  ),
                              style: TextStyle(
                                fontFamily: 'SF Pro Text',
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: Colors.white.withValues(alpha: 0.6),
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Info Callout Box
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          color: Colors.white.withValues(alpha: 0.7),
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'While inside the zone, live tracking hides GPS and the first and last 100 m of saved routes are trimmed.'
                                .tr(context),
                            style: TextStyle(
                              fontFamily: 'SF Pro Text',
                              fontSize: 12,
                              height: 1.35,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Map Preview with Circular Geofence
                  if (_selectedLocation != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 170,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        child: Stack(
                          children: [
                            AccessibleMapScope(
                              label: 'Privacy zone map'.tr(context),
                              mapController: _mapController,
                              child: FlutterMap(
                                mapController: _mapController,
                                options: MapOptions(
                                  initialCenter: _selectedLocation!,
                                  initialZoom: 16.5,
                                  interactionOptions: const InteractionOptions(
                                    flags:
                                        InteractiveFlag.pinchZoom |
                                        InteractiveFlag.drag,
                                  ),
                                  onTap: (_, pt) {
                                    HapticService.selection();
                                    setState(() => _selectedLocation = pt);
                                  },
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate: MapConfig.mapyTileUrl(
                                      'outdoor',
                                    ),
                                    userAgentPackageName:
                                        MapConfig.userAgentPackageName,
                                  ),
                                  CircleLayer(
                                    circles: [
                                      CircleMarker(
                                        point: _selectedLocation!,
                                        radius: _radiusMeters,
                                        useRadiusInMeter: true,
                                        color: const Color(
                                          0xFF30D158,
                                        ).withValues(alpha: 0.22),
                                        borderColor: const Color(0xFF30D158),
                                        borderStrokeWidth: 2,
                                      ),
                                    ],
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: _selectedLocation!,
                                        width: 32,
                                        height: 32,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF30D158),
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.4,
                                                ),
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            _selectedType.icon,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              bottom: 6,
                              left: 6,
                              child: MapDirectionalPanOverlay(
                                mapController: _mapController,
                                darkMode: true,
                              ),
                            ),
                            Positioned(
                              bottom: 6,
                              right: 6,
                              child: SinglePointerZoomControls(
                                axis: Axis.horizontal,
                                visualSize: 32,
                                onZoomIn: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _mapController,
                                      1.0,
                                    ),
                                onZoomOut: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _mapController,
                                      -1.0,
                                    ),
                              ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0C0D10,
                                  ).withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Text(
                                  'Okruh ${_radiusMeters.round()} m',
                                  style: const TextStyle(
                                    fontFamily: 'SF Pro Text',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF30D158),
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final LatLng center;
                        try {
                          center = _mapController.camera.center;
                        } catch (e, st) {
                          CrashReportingService.instance.recordError(
                            e,
                            st,
                            reason: 'privacy_zone_center_unavailable',
                          );
                          if (mounted) {
                            CyraSnackBar.show(
                              context,
                              message: 'Map is not ready yet. Please try again.'
                                  .tr(context),
                            );
                          }
                          return;
                        }
                        HapticService.selection();
                        setState(() => _selectedLocation = center);
                      },
                      icon: const Icon(
                        Icons.center_focus_strong_rounded,
                        size: 16,
                      ),
                      label: Text('Set privacy zone at map center'.tr(context)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF30D158),
                        side: const BorderSide(color: Color(0xFF30D158)),
                      ).withFocusRingSide(),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Quick Action: "Zde jsem doma"
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 46,
                    ),
                    child: OutlinedButton.icon(
                      onPressed: _isLoadingGps
                          ? null
                          : _setCurrentLocationAsHome,
                      icon: _isLoadingGps
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: Semantics(
                                liveRegion: true,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Loading'.tr(),
                                  color: const Color(0xFF30D158),
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.my_location_rounded,
                              color: Color(0xFF30D158),
                              size: 18,
                            ),
                      label: Text(
                        (_isLoadingGps
                                ? 'Acquiring satellites...'
                                : '📍 I am home here (Use current location)')
                            .tr(context),
                        style: const TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(
                          0xFF30D158,
                        ).withValues(alpha: 0.10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        side: const BorderSide(color: AppTheme.controlBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ).withFocusRingSide(),
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFFF453A),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Preset Category Chips (Domov, Práce, Škola)
                  Semantics(
                    role: SemanticsRole.radioGroup,
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      children: PrivacyZoneType.values.map((type) {
                        final isSelected = _selectedType == type;
                        return Expanded(
                          child: CyraFocusableTap(
                            selected: isSelected,
                            inMutuallyExclusiveGroup: true,
                            onTap: () {
                              HapticService.selection();
                              setState(() {
                                _selectedType = type;
                                _nameController.text = type.label;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF30D158)
                                      : Colors.white.withValues(alpha: 0.06),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    type.icon,
                                    size: 18,
                                    color: isSelected
                                        ? const Color(0xFF30D158)
                                        : Colors.white.withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    type.label,
                                    style: TextStyle(
                                      fontFamily: 'SF Pro Text',
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Radius Slider (100 m – 500 m)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Privacy zone radius'.tr(context),
                        style: const TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '{m} meters'
                              .tr(context)
                              .replaceAll('{m}', '${_radiusMeters.round()}'),
                          style: const TextStyle(
                            fontFamily: 'SF Pro Display',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF30D158),
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF30D158),
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
                      thumbColor: Colors.white,
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 9,
                      ),
                      overlayColor: const Color(
                        0xFF30D158,
                      ).withValues(alpha: 0.2),
                    ),
                    child: Semantics(
                      label: 'Privacy zone radius',
                      child: Slider(
                        semanticFormatterCallback: (double v) =>
                            '${v.round()} m',
                        value: _radiusMeters,
                        min: 100.0,
                        max: 500.0,
                        divisions: 8,
                        label: '${_radiusMeters.round()} m',
                        onChanged: (val) {
                          if (val != _radiusMeters) {
                            HapticService.light();
                            setState(() => _radiusMeters = val);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Add Zone Button
                  if (_service.canAddMoreZones)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 48,
                      ),
                      child: ElevatedButton.icon(
                        onPressed: _saveNewZone,
                        icon: const Icon(
                          Icons.add_location_alt_rounded,
                          size: 19,
                        ),
                        label: Text(
                          'Save zone ({name})'
                              .tr(context)
                              .replaceAll(
                                '{name}',
                                _nameController.text.trim().isEmpty
                                    ? _selectedType.label
                                    : _nameController.text.trim(),
                              ),
                          style: const TextStyle(
                            fontFamily: 'SF Pro Text',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF30D158),
                          foregroundColor: Colors.black,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ).withDualContrastFocus(),
                      ),
                    ),
                  const SizedBox(height: 22),

                  // Saved Zones List
                  Text(
                    'Saved privacy zones'.tr(context),
                    style: const TextStyle(
                      fontFamily: 'SF Pro Display',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_service.zones.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 16,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'No privacy zones set yet.\nTap "I am home here" above.'
                            .tr(context),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    ...List.generate(_service.zones.length, (idx) {
                      final zone = _service.zones[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.07),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: zone.isEnabled
                                    ? const Color(
                                        0xFF30D158,
                                      ).withValues(alpha: 0.15)
                                    : Colors.white.withValues(alpha: 0.05),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                zone.type.icon,
                                color: zone.isEnabled
                                    ? const Color(0xFF30D158)
                                    : Colors.white.withValues(alpha: 0.4),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    zone.name,
                                    style: TextStyle(
                                      fontFamily: 'SF Pro Text',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: zone.isEnabled
                                          ? Colors.white
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Radius {m} m • {status}'
                                        .tr(context)
                                        .replaceAll(
                                          '{m}',
                                          '${zone.radiusMeters.round()}',
                                        )
                                        .replaceAll(
                                          '{status}',
                                          (zone.isEnabled
                                                  ? 'Active protection'
                                                  : 'Paused')
                                              .tr(context),
                                        ),
                                    style: TextStyle(
                                      fontFamily: 'SF Pro Text',
                                      fontSize: 12,
                                      color: Colors.white.withValues(
                                        alpha: 0.45,
                                      ),
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Semantics(
                              label: zone.name,
                              child: Switch.adaptive(
                                value: zone.isEnabled,
                                activeTrackColor: const Color(0xFF30D158),
                                activeThumbColor: Colors.white,
                                onChanged: (val) {
                                  HapticService.light();
                                  _service.toggleZone(zone.id, val);
                                },
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete privacy zone',
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white.withValues(alpha: 0.4),
                                size: 20,
                              ),
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    scrollable: true,
                                    title: Text(
                                      'Delete privacy zone?'.tr(dialogContext),
                                    ),
                                    content: Text(zone.name),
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
                                            0xFFFF453A,
                                          ),
                                        ),
                                        child: Text('Delete'.tr(dialogContext)),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true) return;
                                HapticService.medium();
                                _service.deleteZone(zone.id);
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
