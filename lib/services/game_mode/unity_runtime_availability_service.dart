import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'unity_sync_manager.dart';

/// Shared cached lookup for whether the native Unity 3D runtime is supported,
/// enabled by user preferences, and bundled on the current device.
class UnityRuntimeAvailabilityService {
  UnityRuntimeAvailabilityService._();

  static final UnityRuntimeAvailabilityService instance =
      UnityRuntimeAvailabilityService._();

  static const MethodChannel _channel = MethodChannel('runcyra/unity_runtime');
  static const bool _unityRuntimeDisabled = bool.fromEnvironment(
    'DISABLE_UNITY_RUNTIME',
    defaultValue: false,
  );

  bool? _cachedAvailability;
  Future<bool>? _inFlightCheck;

  @visibleForTesting
  Future<bool> Function()? availabilityOverrideForTesting;

  /// Whether this build/platform can potentially host the Unity runtime.
  bool get isPlatformSupported =>
      !_unityRuntimeDisabled &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// Returns `true` only when platform support, user preference
  /// (`enable_3d_background`), and the native `isUnityRuntimeAvailable` probe
  /// all succeed.
  Future<bool> isAvailable({bool forceRefresh = false}) {
    final override = availabilityOverrideForTesting;
    if (override != null) {
      if (!forceRefresh && _cachedAvailability != null) {
        return Future<bool>.value(_cachedAvailability);
      }
      return override().then((value) {
        _cachedAvailability = value;
        return value;
      });
    }

    if (!forceRefresh && _cachedAvailability != null) {
      return Future<bool>.value(_cachedAvailability);
    }

    if (!forceRefresh && _inFlightCheck != null) {
      return _inFlightCheck!;
    }

    final future = _probeAvailability();
    _inFlightCheck = future;
    future.whenComplete(() {
      if (identical(_inFlightCheck, future)) {
        _inFlightCheck = null;
      }
    });
    return future;
  }

  Future<bool> _probeAvailability() async {
    if (!isPlatformSupported) {
      _cachedAvailability = false;
      return false;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final global3DEnabled = prefs.getBool('enable_3d_background') ?? true;
      if (!global3DEnabled) {
        _cachedAvailability = false;
        return false;
      }

      await UnitySyncManager.instance.provisionNativeBridgeKey();
      final available =
          await _channel.invokeMethod<bool>('isUnityRuntimeAvailable') ?? false;
      if (!available) {
        debugPrint(
          '[UnityRuntimeAvailabilityService] isUnityRuntimeAvailable returned false.',
        );
      }
      _cachedAvailability = available;
      return available;
    } catch (e) {
      debugPrint(
        '[UnityRuntimeAvailabilityService] isUnityRuntimeAvailable threw $e.',
      );
      _cachedAvailability = false;
      return false;
    }
  }

  /// Clears cached lookup state (used after settings change or in tests).
  void invalidate() {
    _cachedAvailability = null;
    _inFlightCheck = null;
  }

  @visibleForTesting
  void resetForTesting() {
    _cachedAvailability = null;
    _inFlightCheck = null;
    availabilityOverrideForTesting = null;
  }
}
