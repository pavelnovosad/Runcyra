import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Singleton service tracking device network reachability via `connectivity_plus`.
///
/// Safe in headless unit/widget tests where platform channels may be absent.
class ConnectivityService {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();
  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _initialized = false;

  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await checkNow();

    try {
      _subscription = _connectivity.onConnectivityChanged.listen(
        _updateFromResults,
        onError: (Object error) {
          debugPrint('[ConnectivityService] stream error: $error');
        },
      );
    } on MissingPluginException {
      // Keep default online status in test environments.
    } catch (e) {
      debugPrint('[ConnectivityService] listen failed: $e');
    }
  }

  Future<bool> checkNow() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
      return isOnline.value;
    } on MissingPluginException {
      return isOnline.value;
    } catch (e) {
      debugPrint('[ConnectivityService] checkNow failed: $e');
      return isOnline.value;
    }
  }

  void _updateFromResults(List<ConnectivityResult> results) {
    final connected = results.any((r) => r != ConnectivityResult.none);
    if (isOnline.value != connected) {
      isOnline.value = connected;
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _initialized = false;
  }
}
