import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/effects/effects.dart';
import '../../widgets/gear/shoe_plate_fatigue_painter.dart';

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
  double _carbonRigidity = 0.85;
  String _selectedPin = "Steel Needle (9mm Wet)";
  bool _show3DBiomechanics = false;
  int _selected3DMode = 0; // 0: Foot Strike, 1: Exploded Spike

  SpikePinType get _currentSpikePinType {
    if (_selectedPin.contains("Ceramic")) {
      return SpikePinType.ceramicPyramid;
    }
    if (_selectedPin.contains("Titanium")) {
      return SpikePinType.titaniumShark;
    }
    return SpikePinType.steelNeedle;
  }

  final Color _primaryColor = AppTheme.cyanAccent;
  final Color _accentColor = const Color(0xFFFFD700);

  final List<String> _pinOptions = [
    "Ceramic Pyramid (6mm Dry)",
    "Steel Needle (9mm Wet)",
    "Titanium OmniShark (7mm Spring)",
    "Cross Country (12mm Mud)",
  ];

  @override
  Widget build(BuildContext context) {
    double energyReturn = 1.02 + (_carbonRigidity * 0.065);
    double weightGrams = 120.0 + (_carbonRigidity * 15.0) + 12.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'SHOE LAB & CARBON FORGE'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: AppCinematicBackground(
        variant: AppBackgroundVariant.gear,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Preview Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24.0),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _primaryColor.withValues(alpha: 0.25),
                      const Color(0xFF161A22),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _primaryColor.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    // Animated Carbon Plate Visualizer
                    ShoePlateFatigueVisualizer(
                      rigidity: _carbonRigidity,
                      mileageKm: 340.0,
                      maxMileageKm: 600.0,
                      accentColor: _primaryColor,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _shoeName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Carbon plate rigidity: {pct}%'.trWith({
                        'pct': (_carbonRigidity * 100).toStringAsFixed(0),
                      }),
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 16),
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
                          Colors.white,
                        ),
                        _buildMetric(
                          'SPIKE PINS'.tr(),
                          _selectedPin.tr().split(' ')[0],
                          _primaryColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Carbon Rigidity Slider
              Text(
                'CARBON PLATE RIGIDITY'.tr(),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
              Slider(
                value: _carbonRigidity,
                min: 0.1,
                max: 1.0,
                divisions: 18,
                activeColor: _primaryColor,
                inactiveColor: AppTheme.shellSurfaceAlt,
                onChangeStart: (_) => HapticService.selection(),
                onChanged: (v) => setState(() => _carbonRigidity = v),
              ),
              const SizedBox(height: 16),

              // Spike Pin Selector
              Text(
                'SPIKE PIN CONFIGURATION'.tr(),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.shellSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedPin,
                    isExpanded: true,
                    dropdownColor: AppTheme.shellSurface,
                    style: const TextStyle(
                      color: Colors.white,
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
              const SizedBox(height: 24),

              // 3D Outsole Biomechanics & Exploded Structure Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '3D FOOT STRIKE & OUTSOLE BIOMECHANICS'.tr(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white70,
                    ),
                  ),
                  TextButton.icon(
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
                ],
              ),
              if (_show3DBiomechanics) ...[
                const SizedBox(height: 10),
                // 3D Studio Selector Tabs
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selected3DMode = 0);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selected3DMode == 0
                                ? _primaryColor.withValues(alpha: 0.15)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selected3DMode == 0
                                  ? _primaryColor
                                  : Colors.white12,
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
                                    : Colors.white54,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selected3DMode = 1);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _selected3DMode == 1
                                ? _primaryColor.withValues(alpha: 0.15)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _selected3DMode == 1
                                  ? _primaryColor
                                  : Colors.white12,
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
                                    : Colors.white54,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_selected3DMode == 0)
                  const Spatial3DFootStrikeMap(
                    height: 320,
                    strikeType: FootStrikeType.midfootStrike,
                  )
                else
                  Spatial3DExplodedShoe(
                    height: 380,
                    carbonRigidity: _carbonRigidity,
                    pinType: _currentSpikePinType,
                  ),
              ],
              const SizedBox(height: 24),

              // Save Prototype Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: const Color(0xFF050A12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                    shadowColor: _primaryColor.withValues(alpha: 0.4),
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
