import 'dart:async';
import '../aws/aws_backup_service.dart';
import '../crash_reporting_service.dart';
import '../health/health_records_service.dart';
import '../native_surface_export_service.dart';
import '../sync/health_sync_worker.dart';
import '../wellness/wellness_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Categories of data the app collects, each requiring a separate user consent.
enum DataCategory {
  /// GPS routes, distance, pace — core app functionality
  activityTracking,

  /// Heart rate, HRV, sleep, steps from Apple Health / Google Health Connect
  healthMetrics,

  /// Nutrition logs, barcode scans, meal history
  nutritionTracking,

  /// Body weight, menstrual cycle, biometric markers
  sensitiveHealth,

  /// Anonymous feature usage analytics
  analytics,

  /// Behavioural data for personalised AI coaching
  aiPersonalisation,
}

/// Stores and retrieves GDPR/privacy consent decisions.
///
/// All consent records are kept in encrypted secure storage so they survive
/// app reinstalls on iOS (Keychain backup) and are inaccessible on rooted
/// Android devices.
class PrivacyConsentService {
  PrivacyConsentService._();
  static final PrivacyConsentService instance = PrivacyConsentService._();

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static const String _consentVersionKey = 'privacy_consent_version';
  // Increment this whenever the privacy policy or data categories change.
  static const int _currentConsentVersion = 1;

  String _consentKey(DataCategory cat) => 'privacy_consent_${cat.name}';
  String _consentTimestampKey(DataCategory cat) =>
      'privacy_consent_ts_${cat.name}';

  /// Optional test-only overrides checked before secure storage in [hasConsented].
  @visibleForTesting
  Map<DataCategory, bool>? testConsentOverrides;

  @visibleForTesting
  void clearTestConsentOverrides() {
    testConsentOverrides = null;
  }

  // ─── Consent read / write ──────────────────────────────────────────────────

  Future<bool> hasConsented(DataCategory category) async {
    final overrides = testConsentOverrides;
    if (overrides != null && overrides.containsKey(category)) {
      return overrides[category] ?? false;
    }
    try {
      final val = await _secureStorage.read(key: _consentKey(category));
      return val == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setConsent(
    DataCategory category, {
    required bool granted,
  }) async {
    try {
      await _secureStorage.write(
        key: _consentKey(category),
        value: granted ? 'true' : 'false',
      );
      await _secureStorage.write(
        key: _consentTimestampKey(category),
        value: DateTime.now().toUtc().toIso8601String(),
      );
      if (category == DataCategory.healthMetrics) {
        if (!granted) {
          WellnessService.instance.clearCache();
          await HealthSyncWorker.instance.cancelPeriodicSync();
        } else {
          await HealthSyncWorker.instance.registerPeriodicSync();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[Privacy] Failed to store consent for ${category.name}: $e',
        );
      }
    }
  }

  /// Stores multiple consent decisions concurrently to avoid sequential keychain stalls.
  Future<void> setConsentsBatch(Map<DataCategory, bool> consents) async {
    if (consents.isEmpty) return;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await Future.wait(
      consents.entries.map((entry) async {
        try {
          await Future.wait([
            _secureStorage.write(
              key: _consentKey(entry.key),
              value: entry.value ? 'true' : 'false',
            ),
            _secureStorage.write(
              key: _consentTimestampKey(entry.key),
              value: nowIso,
            ),
          ]);
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[Privacy] Failed to store consent for ${entry.key.name}: $e',
            );
          }
        }
      }),
    );
    final healthConsent = consents[DataCategory.healthMetrics];
    if (healthConsent != null) {
      if (!healthConsent) {
        WellnessService.instance.clearCache();
        await HealthSyncWorker.instance.cancelPeriodicSync();
      } else {
        await HealthSyncWorker.instance.registerPeriodicSync();
      }
    }
  }

  Future<Map<DataCategory, bool>> getAllConsents() async {
    final values = await Future.wait(DataCategory.values.map(hasConsented));
    final result = <DataCategory, bool>{};
    for (var i = 0; i < DataCategory.values.length; i++) {
      result[DataCategory.values[i]] = values[i];
    }
    return result;
  }

  // ─── Consent version / freshness ──────────────────────────────────────────

  /// Returns true when consent has been given for the current policy version.
  Future<bool> isConsentUpToDate() async {
    try {
      final raw = await _secureStorage.read(key: _consentVersionKey);
      if (raw == null) return false;
      return int.tryParse(raw) == _currentConsentVersion;
    } catch (_) {
      return false;
    }
  }

  Future<void> markConsentVersionAccepted() async {
    try {
      await _secureStorage.write(
        key: _consentVersionKey,
        value: _currentConsentVersion.toString(),
      );
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'privacy_consent_service_error',
        ),
      );
    }
  }

  // ─── Right to erasure (GDPR Art. 17) ──────────────────────────────────────

  /// Wipes all consent records and local user data.
  ///
  /// The caller is responsible for:
  ///  1. Sending a deletion request to the backend API
  ///  2. Signing the user out after this completes
  /// Deletes all per-subject GDPR consent records, timestamps, and version key
  /// from secure storage (safe to call from account sign-out wipes without
  /// recursing into export/health cleanup).
  Future<void> clearConsents() async {
    try {
      await Future.wait([
        for (final cat in DataCategory.values) ...[
          _secureStorage.delete(key: _consentKey(cat)),
          _secureStorage.delete(key: _consentTimestampKey(cat)),
        ],
        _secureStorage.delete(key: _consentVersionKey),
      ]);
      await HealthSyncWorker.instance.cancelPeriodicSync();
      if (kDebugMode) {
        debugPrint('[Privacy] All local consent records cleared.');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Privacy] Consent clear error: $e');
    }
  }

  Future<void> eraseAllLocalData() async {
    try {
      await clearConsents();
      await HealthRecordsService.clearAll();
      await NativeSurfaceExportService().clearAll();
      await AwsBackupService.instance.clearTemporaryExportFiles();

      if (kDebugMode) debugPrint('[Privacy] All local consent records erased.');
    } catch (e) {
      if (kDebugMode) debugPrint('[Privacy] Erasure error: $e');
    }
  }

  // ─── Convenience guards ────────────────────────────────────────────────────

  /// Whether the app may upload health metrics to the backend.
  Future<bool> get canSyncHealthData async =>
      await hasConsented(DataCategory.healthMetrics);

  /// Whether the app may personalise AI coaching responses.
  Future<bool> get canUseAiPersonalisation async =>
      await hasConsented(DataCategory.aiPersonalisation);

  /// Whether the app may send analytics events.
  Future<bool> get canSendAnalytics async =>
      await hasConsented(DataCategory.analytics);
}
