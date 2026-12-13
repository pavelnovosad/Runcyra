import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'spatial_3d_engine.dart';

/// Preset 3D athletic and biological GLB assets available in the app.
enum Spatial3DGlbPreset {
  stadium(
    title: 'Olympic Stadium',
    subtitle: 'Full 3D athletic track & arena',
    assetPath: 'assets/models/athletics_stadium.glb',
    fallbackModel: Spatial3DModelType.athleticsStadium,
    accentColor: Color(0xFF00D1FA),
  ),
  runnerAnatomy(
    title: 'Runner Anatomy',
    subtitle: 'Musculoskeletal biomechanics',
    assetPath: 'assets/models/runner_anatomy.glb',
    fallbackModel: Spatial3DModelType.quantumSphere,
    accentColor: Color(0xFF10B981),
  ),
  dnaHelix(
    title: 'DNA Double Helix',
    subtitle: 'Genomic cellular sequencing',
    assetPath: 'assets/models/dna_helix.glb',
    fallbackModel: Spatial3DModelType.dnaHelix,
    accentColor: Color(0xFF8B5CF6),
  ),
  heartHologram(
    title: 'Cardiovascular Core',
    subtitle: 'Real-time cardiac hemodynamic 3D',
    assetPath: 'assets/models/heart_hologram.glb',
    fallbackModel: Spatial3DModelType.quantumSphere,
    accentColor: Color(0xFFFF5252),
  ),
  brainHologram(
    title: 'Neural Cortex',
    subtitle: 'Cognitive EEG flow state telemetry',
    assetPath: 'assets/models/brain_hologram.glb',
    fallbackModel: Spatial3DModelType.particleVortex,
    accentColor: Color(0xFFF59E0B),
  );

  final String title;
  final String subtitle;
  final String assetPath;
  final Spatial3DModelType fallbackModel;
  final Color accentColor;

  const Spatial3DGlbPreset({
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.fallbackModel,
    required this.accentColor,
  });
}

/// A versatile 3D GLB Model Deck with embedded 3D viewer support on mobile/web,
/// and automatic high-performance pure-Dart 3D wireframe fallback on other platforms.
class Spatial3DGlbDeck extends StatefulWidget {
  const Spatial3DGlbDeck({
    super.key,
    this.initialPreset = Spatial3DGlbPreset.stadium,
    this.height = 360.0,
    this.autoRotate = true,
    this.cameraControls = true,
    this.showHologramBase = true,
  });

  final Spatial3DGlbPreset initialPreset;
  final double height;
  final bool autoRotate;
  final bool cameraControls;
  final bool showHologramBase;

  @override
  State<Spatial3DGlbDeck> createState() => _Spatial3DGlbDeckState();
}

class _Spatial3DGlbDeckState extends State<Spatial3DGlbDeck> {
  late Spatial3DGlbPreset _selectedPreset;
  bool _forceWireframeFallback = false;

  bool get _canUseEmbeddedWebview {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();
    _selectedPreset = widget.initialPreset;
  }

  @override
  Widget build(BuildContext context) {
    final bool useGlb = _canUseEmbeddedWebview && !_forceWireframeFallback;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0E),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: _selectedPreset.accentColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _selectedPreset.accentColor.withValues(alpha: 0.18),
            blurRadius: 28.0,
            spreadRadius: 1.0,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // 3D Content (GLB or Pure Dart Engine)
          Positioned.fill(
            child: useGlb
                ? ModelViewer(
                    key: ValueKey(_selectedPreset.assetPath),
                    src: _selectedPreset.assetPath,
                    alt: _selectedPreset.title,
                    autoRotate: widget.autoRotate,
                    cameraControls: widget.cameraControls,
                    backgroundColor: Colors.transparent,
                    shadowIntensity: 1.5,
                    exposure: 1.2,
                  )
                : Spatial3DEngineView(
                    key: ValueKey('${_selectedPreset.fallbackModel}_fallback'),
                    modelType: _selectedPreset.fallbackModel,
                    primaryColor: _selectedPreset.accentColor,
                    accentColor: Colors.white,
                    autoRotate: widget.autoRotate,
                    height: widget.height,
                  ),
          ),

          // Header HUD Overlay
          Positioned(
            top: 16.0,
            left: 16.0,
            right: 16.0,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10.0,
                    vertical: 4.0,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedPreset.accentColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8.0),
                    border: Border.all(
                      color: _selectedPreset.accentColor.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        useGlb ? Icons.view_in_ar : Icons.grain,
                        size: 14.0,
                        color: _selectedPreset.accentColor,
                      ),
                      const SizedBox(width: 6.0),
                      Text(
                        useGlb ? 'GLB 3D HOLO' : 'PURE MATH 3D',
                        style: TextStyle(
                          color: _selectedPreset.accentColor,
                          fontSize: 10.0,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Toggle between GLB and Math Engine
                if (_canUseEmbeddedWebview)
                  IconButton(
                    icon: Icon(
                      _forceWireframeFallback
                          ? Icons.view_in_ar
                          : Icons.polyline,
                      color: Colors.white70,
                      size: 20.0,
                    ),
                    tooltip: 'Toggle Wireframe / GLB',
                    onPressed: () {
                      setState(() {
                        _forceWireframeFallback = !_forceWireframeFallback;
                      });
                    },
                  ),
              ],
            ),
          ),

          // Bottom Model Selector Pills
          Positioned(
            bottom: 12.0,
            left: 12.0,
            right: 12.0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: Spatial3DGlbPreset.values.map((preset) {
                  final bool isSelected = preset == _selectedPreset;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(preset.title),
                      selected: isSelected,
                      selectedColor: preset.accentColor.withValues(alpha: 0.25),
                      backgroundColor: const Color(0xFF1E293B),
                      labelStyle: TextStyle(
                        color: isSelected ? preset.accentColor : Colors.white60,
                        fontSize: 11.0,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? preset.accentColor
                            : Colors.white.withValues(alpha: 0.12),
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedPreset = preset;
                          });
                        }
                      },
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
}
