import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../crash_reporting_service.dart';

/// Live state of a Bluetooth Low Energy (BLE) chest-strap / optical heart rate monitor.
@immutable
class BleHrSensorState {
  final bool isScanning;
  final bool isConnected;
  final String? deviceName;
  final int? heartRateBpm;
  final int? batteryPercent;
  final int? rrIntervalMs;
  final String statusMessage;

  const BleHrSensorState({
    this.isScanning = false,
    this.isConnected = false,
    this.deviceName,
    this.heartRateBpm,
    this.batteryPercent,
    this.rrIntervalMs,
    this.statusMessage = 'Odpojeno',
  });

  BleHrSensorState copyWith({
    bool? isScanning,
    bool? isConnected,
    String? deviceName,
    int? heartRateBpm,
    int? batteryPercent,
    int? rrIntervalMs,
    String? statusMessage,
    bool clearDevice = false,
  }) {
    return BleHrSensorState(
      isScanning: isScanning ?? this.isScanning,
      isConnected: isConnected ?? this.isConnected,
      deviceName: clearDevice ? null : (deviceName ?? this.deviceName),
      heartRateBpm: clearDevice ? null : (heartRateBpm ?? this.heartRateBpm),
      batteryPercent: clearDevice
          ? null
          : (batteryPercent ?? this.batteryPercent),
      rrIntervalMs: clearDevice ? null : (rrIntervalMs ?? this.rrIntervalMs),
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

/// Manages direct BLE Heart Rate Profile (0x180D) connections (Polar H10, Garmin HRM, etc.)
/// over the `runcyra/ble_hr` native MethodChannel with safe fallback when offline/simulator.
class BleHeartRateService {
  BleHeartRateService._({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('runcyra/ble_hr');

  static final BleHeartRateService instance = BleHeartRateService._();

  @visibleForTesting
  static BleHeartRateService createForTesting(MethodChannel channel) {
    return BleHeartRateService._(channel: channel);
  }

  final MethodChannel _channel;
  bool _handlerRegistered = false;
  int _resetEpoch = 0;
  bool _sessionActive = false;

  final ValueNotifier<BleHrSensorState> state = ValueNotifier<BleHrSensorState>(
    const BleHrSensorState(),
  );

  /// Synchronously clears in-memory sensor state and invalidates any in-flight
  /// scan completion so signed-out telemetry cannot leak across accounts.
  void clearCache() {
    _resetEpoch++;
    _sessionActive = false;
    state.value = const BleHrSensorState(statusMessage: 'Disconnected');
  }

  void ensureListening() {
    if (_handlerRegistered) return;
    try {
      _channel.setMethodCallHandler(_onMethodCall);
      _handlerRegistered = true;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'ble_hr_handler_registration_failed',
        ),
      );
    }
  }

  Future<void> _onMethodCall(MethodCall call) async {
    if (call.method == 'onHeartRateSample' && call.arguments is Map) {
      if (!_sessionActive) return;
      final map = Map<Object?, Object?>.from(call.arguments as Map);
      final bpm = (map['bpm'] as num?)?.toInt();
      final rr = (map['rrMs'] as num?)?.toInt();
      final bat = (map['battery'] as num?)?.toInt();
      final name = map['deviceName']?.toString();
      if (bpm != null && bpm > 25 && bpm < 240) {
        state.value = state.value.copyWith(
          isConnected: true,
          isScanning: false,
          deviceName: name ?? state.value.deviceName ?? 'BLE HR Senzor',
          heartRateBpm: bpm,
          rrIntervalMs: rr,
          batteryPercent: bat,
          statusMessage: 'Připojeno (${name ?? 'HR pás'})',
        );
      }
    }
  }

  Future<bool> scanAndConnect() async {
    ensureListening();
    final epoch = _resetEpoch;
    _sessionActive = true;
    state.value = state.value.copyWith(
      isScanning: true,
      statusMessage: 'Hledám BLE HR pás (Polar/Garmin)...',
    );
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'scanAndConnect',
      );
      if (epoch != _resetEpoch) {
        return false;
      }
      final connected = result?['connected'] == true;
      final name = result?['deviceName']?.toString();
      if (connected) {
        state.value = state.value.copyWith(
          isScanning: false,
          isConnected: true,
          deviceName: name ?? 'BLE HR Senzor',
          statusMessage: 'Připojeno (${name ?? 'BLE HR'})',
        );
        return true;
      }
      _sessionActive = false;
      state.value = state.value.copyWith(
        isScanning: false,
        isConnected: false,
        statusMessage: 'Žádný BLE pás nenalezen',
      );
      return false;
    } on MissingPluginException {
      if (epoch != _resetEpoch) {
        return false;
      }
      _sessionActive = false;
      state.value = state.value.copyWith(
        isScanning: false,
        isConnected: false,
        statusMessage: 'BLE vyžaduje fyzický telefon s Bluetooth',
      );
      return false;
    } catch (e, st) {
      if (epoch != _resetEpoch) {
        return false;
      }
      _sessionActive = false;
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'ble_hr_scan_connect_failed',
        ),
      );
      state.value = state.value.copyWith(
        isScanning: false,
        isConnected: false,
        statusMessage: 'Chyba BLE připojení',
      );
      return false;
    }
  }

  /// Clears in-memory state immediately and attempts a best-effort native
  /// disconnect for account sign-out without blocking or throwing.
  Future<void> resetForSignOut() async {
    clearCache();
    try {
      await _channel.invokeMethod<void>('disconnect');
    } on MissingPluginException {
      // Safe no-op on platforms/tests without native BLE channel.
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'ble_hr_signout_disconnect_failed',
        ),
      );
    } finally {
      state.value = const BleHrSensorState(statusMessage: 'Disconnected');
    }
  }

  Future<void> disconnect() async {
    _resetEpoch++;
    _sessionActive = false;
    try {
      await _channel.invokeMethod<void>('disconnect');
      state.value = const BleHrSensorState(statusMessage: 'Disconnected');
    } on MissingPluginException {
      state.value = const BleHrSensorState(statusMessage: 'Disconnected');
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'ble_hr_disconnect_failed',
        ),
      );
      state.value = const BleHrSensorState(
        statusMessage: 'BLE disconnect failed',
      );
    }
  }

  @visibleForTesting
  void simulateHeartRateForTesting(
    int bpm, {
    String deviceName = 'Polar H10',
    int? rrIntervalMs = 410,
  }) {
    state.value = BleHrSensorState(
      isScanning: false,
      isConnected: true,
      deviceName: deviceName,
      heartRateBpm: bpm,
      rrIntervalMs: rrIntervalMs,
      batteryPercent: 92,
      statusMessage: 'Připojeno ($deviceName)',
    );
  }
}
