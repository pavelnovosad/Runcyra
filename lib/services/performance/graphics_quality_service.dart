import 'dart:async';
import '../crash_reporting_service.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game_mode/unity_bridge.dart';

/// Available graphical performance presets for RunCyra 3D Stadium.
enum GraphicsQualityPreset {
  /// 30 FPS lock, lower shadow draw distance and LOD, saves battery and reduces heat.
  batterySaver,

  /// 60 FPS lock, standard URP lighting, balanced mobile performance.
  balanced,

  /// 120 FPS high-refresh rate mode, maximum shadow distance and full stadium crowds.
  ultra,
}

extension GraphicsQualityPresetExt on GraphicsQualityPreset {
  int get qualityIndex => switch (this) {
    GraphicsQualityPreset.batterySaver => 0,
    GraphicsQualityPreset.balanced => 1,
    GraphicsQualityPreset.ultra => 2,
  };

  int get targetFps => switch (this) {
    GraphicsQualityPreset.batterySaver => 30,
    GraphicsQualityPreset.balanced => 60,
    GraphicsQualityPreset.ultra => 120,
  };

  String get label => switch (this) {
    GraphicsQualityPreset.batterySaver => 'Battery Saver (30 FPS)',
    GraphicsQualityPreset.balanced => 'Balanced (60 FPS)',
    GraphicsQualityPreset.ultra => 'Ultra Pro (120 FPS)',
  };

  String get description => switch (this) {
    GraphicsQualityPreset.batterySaver =>
      'Chrání baterii a snižuje zahřívání telefonu při delším tréninku či hraní.',
    GraphicsQualityPreset.balanced =>
      'Plynulý 60 FPS zážitek s vyváženým grafickým renderingem stadionu.',
    GraphicsQualityPreset.ultra =>
      'Maximální vizuální kvalita a vysoká obnovovací frekvence pro vlajkové lodě.',
  };
}

/// Service managing graphics performance, frame rates, and battery optimization.
class GraphicsQualityService {
  GraphicsQualityService._();
  static final GraphicsQualityService instance = GraphicsQualityService._();

  static const String _prefKey = 'app_graphics_preset';

  GraphicsQualityPreset _preset = GraphicsQualityPreset.balanced;
  final ValueNotifier<GraphicsQualityPreset> presetNotifier =
      ValueNotifier<GraphicsQualityPreset>(GraphicsQualityPreset.balanced);

  GraphicsQualityPreset get currentPreset => _preset;
  int get targetFps => _preset.targetFps;

  bool _isInitialized = false;
  Future<void>? _initFuture;

  bool get isInitialized => _isInitialized;

  /// Initialize preset from SharedPreferences (memoized and safe for concurrent calls).
  Future<void> init() {
    if (_isInitialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final index = prefs.getInt(_prefKey);
      if (index != null &&
          index >= 0 &&
          index < GraphicsQualityPreset.values.length) {
        _preset = GraphicsQualityPreset.values[index];
      } else {
        _preset = GraphicsQualityPreset.balanced;
      }
      presetNotifier.value = _preset;
      _isInitialized = true;
    } catch (_) {
      _preset = GraphicsQualityPreset.balanced;
      _isInitialized = true;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _preset = GraphicsQualityPreset.balanced;
    presetNotifier.value = GraphicsQualityPreset.balanced;
    _isInitialized = false;
    _initFuture = null;
  }

  /// Change active graphics quality preset and broadcast to Unity.
  Future<void> setPreset(GraphicsQualityPreset preset) async {
    _preset = preset;
    presetNotifier.value = preset;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefKey, preset.qualityIndex);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'graphics_quality_service_error',
        ),
      );
    }

    syncToUnity();
  }

  /// Send current preset to the Unity 3D engine.
  void syncToUnity() {
    try {
      UnityBridge.instance.send('system.quality', {
        'payload': _preset.qualityIndex.toString(),
      });
    } catch (e) {
      debugPrint('[GraphicsQualityService] Error syncing quality to Unity: $e');
    }
  }
}
