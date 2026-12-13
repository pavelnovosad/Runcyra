import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mirrors iOS `ATTrackingManager.AuthorizationStatus`.
enum TrackingAuthorizationStatus {
  notDetermined,
  restricted,
  denied,
  authorized,
  notApplicable,
}

/// Manages App Tracking Transparency (ATT) prompts on iOS before initializing ads.
class TrackingTransparencyService {
  TrackingTransparencyService._internal();

  static final TrackingTransparencyService instance =
      TrackingTransparencyService._internal();

  static const MethodChannel _channel = MethodChannel('runcyra/privacy');
  static const String _onboardingCompleteKey = 'has_completed_apple_onboarding';
  static const String _debugSkipAttKey = 'debug_skip_att_prompt';

  Future<TrackingAuthorizationStatus>? _inFlightRequest;
  TrackingAuthorizationStatus? _cachedStatus;

  /// Requests ATT authorization at most once per completed session,
  /// returning early when not on iOS or before onboarding completes.
  Future<TrackingAuthorizationStatus> requestAuthorizationIfNeeded() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return Future.value(TrackingAuthorizationStatus.notApplicable);
    }
    if (_cachedStatus != null) {
      return Future.value(_cachedStatus!);
    }
    final inFlight = _inFlightRequest;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _performRequest();
    _inFlightRequest = future;
    future.whenComplete(() {
      if (identical(_inFlightRequest, future)) {
        _inFlightRequest = null;
      }
    });
    return future;
  }

  /// Queries the current platform ATT status without showing a system prompt.
  Future<TrackingAuthorizationStatus> getStatus() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return TrackingAuthorizationStatus.notApplicable;
    }
    try {
      final raw = await _channel.invokeMethod<int>(
        'trackingAuthorizationStatus',
      );
      return _mapRawStatus(raw);
    } on MissingPluginException {
      return TrackingAuthorizationStatus.notApplicable;
    } on PlatformException {
      return TrackingAuthorizationStatus.notApplicable;
    }
  }

  Future<TrackingAuthorizationStatus> _performRequest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (kDebugMode && (prefs.getBool(_debugSkipAttKey) ?? false)) {
        return TrackingAuthorizationStatus.notDetermined;
      }
      final onboardingDone = prefs.getBool(_onboardingCompleteKey) ?? false;
      if (!onboardingDone) {
        return TrackingAuthorizationStatus.notDetermined;
      }

      final raw = await _channel.invokeMethod<int>(
        'requestTrackingAuthorization',
      );
      final mapped = _mapRawStatus(raw);
      if (mapped != TrackingAuthorizationStatus.notApplicable) {
        _cachedStatus = mapped;
      }
      return mapped;
    } on MissingPluginException {
      return TrackingAuthorizationStatus.notApplicable;
    } on PlatformException {
      return TrackingAuthorizationStatus.notApplicable;
    }
  }

  static TrackingAuthorizationStatus _mapRawStatus(int? raw) {
    switch (raw) {
      case 0:
        return TrackingAuthorizationStatus.notDetermined;
      case 1:
        return TrackingAuthorizationStatus.restricted;
      case 2:
        return TrackingAuthorizationStatus.denied;
      case 3:
        return TrackingAuthorizationStatus.authorized;
      default:
        return TrackingAuthorizationStatus.notApplicable;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _inFlightRequest = null;
    _cachedStatus = null;
  }
}
