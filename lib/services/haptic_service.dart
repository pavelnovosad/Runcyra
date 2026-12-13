import 'crash_reporting_service.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralised haptic feedback service.
///
/// Usage:
///   HapticService.selection()   – tab switches, row taps
///   HapticService.light()       – toggles, chip selects
///   HapticService.medium()      – button presses, confirms
///   HapticService.heavy()       – destructive actions, strong confirms
///   HapticService.success()     – XP gain, achievement unlock, save
///   HapticService.warning()     – alert, overload detected
///   HapticService.error()       – failed action
///   HapticService.trigger(name) – trigger dynamically by string name
///
/// All methods are safe to call from any context and respect [isEnabled].
/// They silently no-op on platforms that don't support haptics.
abstract class HapticService {
  HapticService._();

  static const String _prefKey = 'app_haptics_enabled';
  static bool _isEnabled = true;
  static bool _initialized = false;
  static Future<void>? _initFuture;

  /// Whether haptic feedback is globally enabled by user settings.
  static bool get isEnabled {
    if (!_initialized && _initFuture == null) {
      unawaited(init());
    }
    return _isEnabled;
  }

  /// Initialize state from SharedPreferences (memoized and safe for concurrent calls).
  static Future<void> init() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  static Future<void> _doInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isEnabled = prefs.getBool(_prefKey) ?? true;
      _initialized = true;
    } catch (_) {
      _isEnabled = true;
      _initialized = true;
    }
  }

  @visibleForTesting
  static void resetForTesting() {
    _isEnabled = true;
    _initialized = false;
    _initFuture = null;
  }

  /// Update and persist haptics enabled state.
  static Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'haptic_service_error',
        ),
      );
    }
  }

  /// Subtle tick – ideal for selection changes (tab bar, chip, segmented).
  static Future<void> selection() async {
    if (!_isEnabled) return;
    await HapticFeedback.selectionClick();
  }

  /// Very soft tap – toggles, small interactions.
  static Future<void> light() async {
    if (!_isEnabled) return;
    await HapticFeedback.lightImpact();
  }

  /// Medium tap – primary button presses, card opens.
  static Future<void> medium() async {
    if (!_isEnabled) return;
    await HapticFeedback.mediumImpact();
  }

  /// Strong thud – destructive confirms, hard resets, starting gun.
  static Future<void> heavy() async {
    if (!_isEnabled) return;
    await HapticFeedback.heavyImpact();
  }

  /// Double-tap success pattern.
  static Future<void> success() async {
    if (!_isEnabled) return;
    await HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await HapticFeedback.lightImpact();
  }

  /// Warning pulse (medium + pause + light).
  static Future<void> warning() async {
    if (!_isEnabled) return;
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await HapticFeedback.lightImpact();
  }

  /// Error pattern (heavy + pause + medium).
  static Future<void> error() async {
    if (!_isEnabled) return;
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.mediumImpact();
  }

  /// Trigger haptic style by name (useful for bridge events).
  static Future<void> trigger(String style) async {
    if (!_isEnabled) return;
    switch (style.toLowerCase()) {
      case 'light':
        await light();
        break;
      case 'medium':
        await medium();
        break;
      case 'heavy':
        await heavy();
        break;
      case 'success':
        await success();
        break;
      case 'warning':
        await warning();
        break;
      case 'error':
        await error();
        break;
      case 'selection':
        await selection();
        break;
      default:
        await medium();
        break;
    }
  }
}
