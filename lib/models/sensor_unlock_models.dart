import 'package:flutter/material.dart';

enum SensorUnlockStatus {
  unlocked, // All required telemetry data is flowing
  pendingData, // Telemetry supported, but athlete needs to record required sessions
  hardwareRequirement, // Requires external sensor (e.g. chest strap, CGM, Stryd, bloodwork)
}

enum TelemetryRequirementType {
  gpsRun,
  heartRateNight,
  continuousGlucose,
  bloodBiomarkers,
  runningDynamicsPower,
  lactateThreshold,
  gearMileage,
}

class TelemetryUnlockFeature {
  final String id;
  final String title;
  final String
  category; // 'Kardio & Výkon', 'Spánek & Regenerace', 'Biologie & Krev', 'Biomechanika & Výbava'
  final String description;
  final SensorUnlockStatus status;
  final double progress; // 0.0 to 1.0 (e.g. 2/3 nights sleep logged)
  final String progressLabel; // e.g. "2 ze 3 nocí zaznamenány"
  final String requirementExplanation; // Exactly what data is needed
  final String
  hardwareNote; // e.g. "Kompatibilní s Apple Watch, Garmin, Coros, Polar, Whoop"
  final IconData icon;
  final Color accentColor;
  final String? actionButtonLabel; // e.g. "Zahájit běh", "Otevřít Health Vault"
  final String? actionRoute;

  const TelemetryUnlockFeature({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.status,
    required this.progress,
    required this.progressLabel,
    required this.requirementExplanation,
    required this.hardwareNote,
    required this.icon,
    required this.accentColor,
    this.actionButtonLabel,
    this.actionRoute,
  });
}

enum DeviceSignalQuality {
  connected, // 🟢 Live Data Sync
  partial, // 🟡 Needs Permission or background refresh
  disconnected, // ⚪ Not Paired
}

class ConnectedDeviceSignal {
  final String id;
  final String deviceName;
  final String brand; // Apple, Garmin, Dexcom, Polar, Whoop, Oura, Stryd
  final DeviceSignalQuality quality;
  final String lastSyncTimeFormatted;
  final List<String> providedSignals; // e.g. ['GPS', 'Tep', 'HRV', 'Výkon W']
  final IconData icon;

  const ConnectedDeviceSignal({
    required this.id,
    required this.deviceName,
    required this.brand,
    required this.quality,
    required this.lastSyncTimeFormatted,
    required this.providedSignals,
    required this.icon,
  });
}

class SensorUnlockSnapshot {
  final List<TelemetryUnlockFeature> features;
  final List<ConnectedDeviceSignal> devices;
  final int unlockedCount;
  final int totalCount;
  final double unlockedRatio;

  const SensorUnlockSnapshot({
    required this.features,
    required this.devices,
    required this.unlockedCount,
    required this.totalCount,
    required this.unlockedRatio,
  });
}
