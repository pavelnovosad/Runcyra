import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../localization/app_strings.dart';
import 'offline_mutation_queue.dart';

/// Central controller for Offline-First operation across the entire RunCyra app.
///
/// In Offline Mode (default for mobile/standalone):
/// - Zero external network calls are made.
/// - Weather uses standard/cached athletic stadium climate models.
/// - AI coach uses high-precision on-device biomechanical heuristics in Czech.
/// - Food and nutrition queries use the extensive on-device database (150+ items).
/// - 3D stadium billboard ads render high-fidelity procedural neon graphics locally.
/// - All athlete profiles, workouts, biometrics, XP, and career progress persist locally in AES-encrypted storage.
/// - SPKI certificate pinning exceptions and network timeouts are completely avoided.
///
/// In Online Mode (for local desktop development):
/// - Synchronizes with the local Node.js/AWS backend running on the developer computer.
class OfflineModeService {
  OfflineModeService._();
  static final OfflineModeService instance = OfflineModeService._();

  static const String _kOfflinePrefKey = 'app_offline_mode_enabled';

  /// Compile-time default: true unless explicitly overridden via --dart-define=OFFLINE_MODE=false
  static const bool _kDefaultOffline = bool.fromEnvironment(
    'OFFLINE_MODE',
    defaultValue: true,
  );

  bool _isOfflineMode = _kDefaultOffline;
  bool _isInitialized = false;

  final ValueNotifier<bool> offlineModeNotifier = ValueNotifier<bool>(
    _kDefaultOffline,
  );

  bool get isOfflineMode => _isOfflineMode;
  bool get isOffline => _isOfflineMode;
  bool get isOnline => !_isOfflineMode;
  bool get isInitialized => _isInitialized;

  /// Direct reference to the persistent offline mutation queue.
  OfflineMutationQueue get mutationQueue => OfflineMutationQueue.instance;

  Future<void>? _initFuture;

  /// Initializes the offline mode service from persistent storage (memoized for concurrent calls).
  Future<void> init() {
    if (_isInitialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_kOfflinePrefKey)) {
        _isOfflineMode = prefs.getBool(_kOfflinePrefKey) ?? _kDefaultOffline;
      } else {
        _isOfflineMode = _kDefaultOffline;
        await prefs.setBool(_kOfflinePrefKey, _kDefaultOffline);
      }
    } catch (e) {
      debugPrint('[OfflineModeService] SharedPreferences init error: $e');
      _isOfflineMode = _kDefaultOffline;
    }
    offlineModeNotifier.value = _isOfflineMode;
    _isInitialized = true;
    debugPrint(
      '[OfflineModeService] Initialized: isOfflineMode=$_isOfflineMode (default=$_kDefaultOffline)',
    );
  }

  @visibleForTesting
  void resetForTesting() {
    _isOfflineMode = _kDefaultOffline;
    _isInitialized = false;
    _initFuture = null;
    offlineModeNotifier.value = _kDefaultOffline;
  }

  /// Toggles or sets offline mode at runtime.
  Future<void> setOfflineMode(bool enabled) async {
    _isOfflineMode = enabled;
    offlineModeNotifier.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kOfflinePrefKey, enabled);
    } catch (e) {
      debugPrint('[OfflineModeService] Failed to persist offline setting: $e');
    }
    debugPrint('[OfflineModeService] Offline mode set to: $enabled');
  }

  /// Localized title describing the current mode.
  String get statusTitle => _isOfflineMode
      ? 'Offline Mode (On-device)'.tr()
      : 'Online Mode (Cloud Sync)'.tr();

  /// Localized description of the current mode.
  String get statusDescription => _isOfflineMode
      ? 'The app works 100% offline. Disciplines, local biometrics, and workouts are saved directly on your device.'
            .tr()
      : 'Syncs account settings and allowlisted cloud backups. Workouts, GPS routes, and health logs stay encrypted on-device.'
            .tr();
}
