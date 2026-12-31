import 'package:flutter/material.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import '../../widgets/effects/effects.dart';
import '../../widgets/gear/shoe_plate_fatigue_painter.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_selector_group.dart';

/// Flutter Shoe Lab Studio & Carbon Forge Screen.
/// Allows athletes to engineer custom carbon spikes with live energy return,
/// pin selection, and custom colorways.
class ShoeLabScreen extends StatefulWidget {
  const ShoeLabScreen({super.key});

  @override
  State<ShoeLabScreen> createState() => _ShoeLabScreenState();
}

class _ShoeLabScreenState extends State<ShoeLabScreen> {
  final String _shoeName = "Apex Carbon Prototype";
  final ValueNotifier<double> _carbonRigidityNotifier = ValueNotifier<double>(
    0.85,
  );
  String _selectedPin = "Steel Needle (9mm Wet)";
  bool _show3DBiomechanics = false;
  int _selected3DMode = 0; // 0: Foot Strike, 1: Exploded Spike

  @override
  void dispose() {
    _carbonRigidityNotifier.dispose();
    super.dispose();
  }

  SpikePinType get _currentSpikePinType {
    if (_selectedPin.contains("Ceramic")) {
      return SpikePinType.ceramicPyramid;
    }
    if (_selectedPin.contains("Titanium")) {
      return SpikePinType.titaniumShark;
    }
    return SpikePinType.steelNeedle;
  }

  final Color _primaryColor = AppTheme.blueAccent;
  final Color _accentColor = const Color(0xFFB45309);

  final List<String> _pinOptions = [
    "Ceramic Pyramid (6mm Dry)",
    "Steel Needle (9mm Wet)",
    "Titanium OmniShark (7mm Spring)",
    "Cross Country (12mm Mud)",
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: AppBar(
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'SHOE LAB & CARBON FORGE'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),
        backgroundColor: AppTheme.shellBackground,
        foregroundColor: AppTheme.shellText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.shellBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ValueListenableBuilder<double>(
                valueListenable: _carbonRigidityNotifier,
                builder: (context, rigidity, _) {
                  final energyReturn = 1.02 + (rigidity * 0.065);
                  final weightGrams = 120.0 + (rigidity * 15.0) + 12.0;
                  return Column(
                    children: [
                      // Animated Carbon Plate Visualizer
                      RepaintBoundary(
                        child: ShoePlateFatigueVisualizer(
                          rigidity: rigidity,
                          mileageKm: 340.0,
                          maxMileageKm: 600.0,
                          accentColor: _primaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _shoeName,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.shellText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Carbon plate rigidity: {pct}%'.trWith({
                          'pct': (rigidity * 100).toStringAsFixed(0),
                        }),
                        style: const TextStyle(color: AppTheme.shellMuted),
                      ),
                      const SizedBox(height: 10),
                      AccessibleLegendItem(
                        swatch: const VisualGlyphBadge(
                          shape: VisualGlyphShape.triangle,
                          color: Color(0xFFD97706),
                          size: 12,
                        ),
                        label:
                            'Foam wear: ${UnitPreferencesService.instance.distanceInPreferredUnit(340).round()} / ${UnitPreferencesService.instance.formatDistance(600, decimals: 0)} (57% · Mid-Life)',
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.shellText,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildMetric(
                            'ENERGY RETURN'.tr(),
                            "+${((energyReturn - 1.0) * 100).toStringAsFixed(1)}%",
                            _accentColor,
                          ),
                          _buildMetric(
                            'WEIGHT'.tr(),
                            "${weightGrams.toStringAsFixed(0)}g",
                            AppTheme.shellText,
                          ),
                          _buildMetric(
                            'SPIKE PINS'.tr(),
                            _selectedPin.tr().split(' ')[0],
                            _primaryColor,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Carbon Rigidity Slider
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'CARBON PLATE RIGIDITY'.tr(),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.shellText,
                ),
              ),
            ),
            ValueListenableBuilder<double>(
              valueListenable: _carbonRigidityNotifier,
              builder: (context, rigidity, _) {
                return Semantics(
                  label: 'Carbon plate rigidity',
                  child: Slider(
                    semanticFormatterCallback: (double v) =>
                        v <= 1.0 ? '${(v * 100).round()}%' : '${v.round()}%',
                    value: rigidity,
                    min: 0.1,
                    max: 1.0,
                    divisions: 18,
                    activeColor: _primaryColor,
                    inactiveColor: AppTheme.shellSurfaceAlt,
                    onChangeStart: (_) => HapticService.selection(),
                    onChanged: (v) {
                      _carbonRigidityNotifier.value = v;
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // Spike Pin Selector
            Text(
              'SPIKE PIN CONFIGURATION'.tr(),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.shellText,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: DropdownButtonHideUnderline(
                child: Semantics(
                  label: 'SPIKE PIN CONFIGURATION'.tr(),
                  child: DropdownButton<String>(
                    value: _selectedPin,
                    isExpanded: true,
                    dropdownColor: AppTheme.shellSurface,
                    iconEnabledColor: AppTheme.shellText,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w600,
                    ),
                    items: _pinOptions
                        .map(
                          (p) =>
                              DropdownMenuItem(value: p, child: Text(p.tr())),
                        )
                        .toList(),
                    onChanged: (v) {
                      HapticService.selection();
                      setState(() => _selectedPin = v ?? _selectedPin);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 3D Outsole Biomechanics & Exploded Structure Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '3D FOOT STRIKE & OUTSOLE BIOMECHANICS'.tr(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.shellText,
                    ),
                  ),
                ),
                Semantics(
                  expanded: _show3DBiomechanics,
                  child: TextButton.icon(
                    onPressed: () {
                      HapticService.selection();
                      setState(
                        () => _show3DBiomechanics = !_show3DBiomechanics,
                      );
                    },
                    icon: Icon(
                      _show3DBiomechanics
                          ? Icons.expand_less
                          : Icons.view_in_ar,
                      color: _primaryColor,
                      size: 18,
                    ),
                    label: Text(
                      _show3DBiomechanics ? 'HIDE 3D'.tr() : 'SHOW 3D'.tr(),
                      style: TextStyle(
                        color: _primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_show3DBiomechanics) ...[
              const SizedBox(height: 10),
              // 3D Studio Selector Tabs
              CyraSelectorGroup.tabBar(
                semanticLabel: '3D studio view'.tr(),
                child: Row(
                  children: [
                    Expanded(
                      child: CyraFocusableTap(
                        selected: _selected3DMode == 0,
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selected3DMode = 0);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selected3DMode == 0
                                ? _primaryColor.withValues(alpha: 0.12)
                                : AppTheme.shellSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selected3DMode == 0
                                  ? _primaryColor
                                  : AppTheme.shellBorder,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'STRIKE MAP'.tr(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _selected3DMode == 0
                                    ? _primaryColor
                                    : AppTheme.shellMuted,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CyraFocusableTap(
                        selected: _selected3DMode == 1,
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selected3DMode = 1);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selected3DMode == 1
                                ? _primaryColor.withValues(alpha: 0.12)
                                : AppTheme.shellSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selected3DMode == 1
                                  ? _primaryColor
                                  : AppTheme.shellBorder,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '3D EXPLODED MODEL'.tr(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _selected3DMode == 1
                                    ? _primaryColor
                                    : AppTheme.shellMuted,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_selected3DMode == 0)
                const Spatial3DFootStrikeMap(
                  height: 320,
                  strikeType: FootStrikeType.midfootStrike,
                )
              else
                ValueListenableBuilder<double>(
                  valueListenable: _carbonRigidityNotifier,
                  builder: (context, rigidity, _) {
                    return Spatial3DExplodedShoe(
                      height: 380,
                      carbonRigidity: rigidity,
                      pinType: _currentSpikePinType,
                    );
                  },
                ),
            ],
            const SizedBox(height: 24),

            // Save Prototype Button
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: double.infinity,
                minHeight: 52,
              ),
              child: ElevatedButton(
                style: AppTheme.elevatedButtonStyleFor(
                  _primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  HapticService.heavy();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Prototype "{name}" has been forged for competition!'
                            .trWith({'name': _shoeName}),
                      ),
                    ),
                  );
                },
                child: Text(
                  'FORGE CUSTOM SPIKES'.tr(),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: AppType.metricSmall(color: color)),
        const SizedBox(height: 4),
        Text(label, style: AppType.eyebrow(color: AppTheme.shellMuted)),
      ],
    );
  }
}
