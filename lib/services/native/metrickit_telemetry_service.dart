import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../crash_reporting_service.dart';
import '../offline/offline_mode_service.dart';
import '../privacy/privacy_consent_service.dart';

@immutable
class MetricKitSummary {
  const MetricKitSummary({
    required this.isSupported,
    required this.metricReportCount,
    required this.diagnosticReportCount,
    required this.crashDiagnosticCount,
    required this.hangDiagnosticCount,
    required this.cpuExceptionCount,
    required this.diskWriteExceptionCount,
    this.lastReceivedAt,
    this.outboxDirectory = '',
  });

  const MetricKitSummary.unsupported()
    : isSupported = false,
      metricReportCount = 0,
      diagnosticReportCount = 0,
      crashDiagnosticCount = 0,
      hangDiagnosticCount = 0,
      cpuExceptionCount = 0,
      diskWriteExceptionCount = 0,
      lastReceivedAt = null,
      outboxDirectory = '';

  final bool isSupported;
  final int metricReportCount;
  final int diagnosticReportCount;
  final int crashDiagnosticCount;
  final int hangDiagnosticCount;
  final int cpuExceptionCount;
  final int diskWriteExceptionCount;
  final DateTime? lastReceivedAt;
  final String outboxDirectory;

  int get totalDiagnostics =>
      crashDiagnosticCount +
      hangDiagnosticCount +
      cpuExceptionCount +
      diskWriteExceptionCount;

  bool get hasDiagnostics => totalDiagnostics > 0 || diagnosticReportCount > 0;

  factory MetricKitSummary.fromMap(Map<Object?, Object?>? raw) {
    if (raw == null || raw.isEmpty) {
      return const MetricKitSummary.unsupported();
    }
    final lastRaw = raw['lastReceivedAt']?.toString() ?? '';
    return MetricKitSummary(
      isSupported: raw['isSupported'] == true,
      metricReportCount: (raw['metricReportCount'] as num?)?.toInt() ?? 0,
      diagnosticReportCount:
          (raw['diagnosticReportCount'] as num?)?.toInt() ?? 0,
      crashDiagnosticCount: (raw['crashDiagnosticCount'] as num?)?.toInt() ?? 0,
      hangDiagnosticCount: (raw['hangDiagnosticCount'] as num?)?.toInt() ?? 0,
      cpuExceptionCount: (raw['cpuExceptionCount'] as num?)?.toInt() ?? 0,
      diskWriteExceptionCount:
          (raw['diskWriteExceptionCount'] as num?)?.toInt() ?? 0,
      lastReceivedAt: lastRaw.isEmpty ? null : DateTime.tryParse(lastRaw),
      outboxDirectory: raw['outboxDirectory']?.toString() ?? '',
    );
  }
}

class MetricKitTelemetryService {
  MetricKitTelemetryService._({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('runcyra/metrickit');

  static final MetricKitTelemetryService instance =
      MetricKitTelemetryService._();

  @visibleForTesting
  static MetricKitTelemetryService createForTesting(MethodChannel channel) {
    return MetricKitTelemetryService._(channel: channel);
  }

  final MethodChannel _channel;

  Future<MetricKitSummary> getSummary() async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'getSummary',
      );
      return MetricKitSummary.fromMap(raw);
    } on MissingPluginException {
      return const MetricKitSummary.unsupported();
    } catch (e) {
      debugPrint('[MetricKitTelemetryService] getSummary failed: $e');
      return const MetricKitSummary.unsupported();
    }
  }

  static const String lastReportedWatermarkKey =
      'metrickit_last_reported_watermark';

  Future<bool> clearOutbox() async {
    try {
      final cleared = await _channel.invokeMethod<bool>('clearOutbox');
      return cleared ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[MetricKitTelemetryService] clearOutbox failed: $e');
      return false;
    }
  }

  /// Forwards new Apple MetricKit diagnostics to [CrashReportingService] once per watermark.
  Future<bool> forwardDiagnosticsToCrashReporting({
    SharedPreferences? prefs,
    CrashReportingService? crashReporting,
    Future<bool> Function()? hasAnalyticsConsent,
  }) async {
    try {
      if (OfflineModeService.instance.isOfflineMode) {
        return false;
      }
      final consentCheck =
          hasAnalyticsConsent ??
          (() => PrivacyConsentService.instance.canSendAnalytics);
      if (!(await consentCheck())) {
        return false;
      }
      final summary = await getSummary();
      if (!summary.isSupported || !summary.hasDiagnostics) {
        return false;
      }

      final watermark =
          '${summary.lastReceivedAt?.toIso8601String() ?? ''}'
          '|${summary.diagnosticReportCount}'
          '|${summary.crashDiagnosticCount}'
          '|${summary.hangDiagnosticCount}'
          '|${summary.cpuExceptionCount}'
          '|${summary.diskWriteExceptionCount}';

      final storage = prefs ?? await SharedPreferences.getInstance();
      if (storage.getString(lastReportedWatermarkKey) == watermark) {
        return false;
      }

      final reporter = crashReporting ?? CrashReportingService.instance;
      await reporter.recordError(
        'Apple MetricKit diagnostics received '
        '(crashes=${summary.crashDiagnosticCount}, '
        'hangs=${summary.hangDiagnosticCount}, '
        'cpu=${summary.cpuExceptionCount}, '
        'disk=${summary.diskWriteExceptionCount})',
        null,
        reason: 'metrickit_diagnostics',
        severity: summary.crashDiagnosticCount > 0
            ? ErrorSeverity.error
            : ErrorSeverity.warning,
        customContext: <String, dynamic>{
          'metricReportCount': summary.metricReportCount,
          'diagnosticReportCount': summary.diagnosticReportCount,
          'crashDiagnosticCount': summary.crashDiagnosticCount,
          'hangDiagnosticCount': summary.hangDiagnosticCount,
          'cpuExceptionCount': summary.cpuExceptionCount,
          'diskWriteExceptionCount': summary.diskWriteExceptionCount,
          'lastReceivedAt': summary.lastReceivedAt?.toIso8601String(),
        },
      );
      await storage.setString(lastReportedWatermarkKey, watermark);
      return true;
    } catch (e) {
      debugPrint(
        '[MetricKitTelemetryService] forwardDiagnosticsToCrashReporting failed: $e',
      );
      return false;
    }
  }
}
