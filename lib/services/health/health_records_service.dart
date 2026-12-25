import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/health_records_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_functional_age.dart';
import '../aws/aws_backup_service.dart';
import '../crash_reporting_service.dart';

enum HealthRecordTemplateKind { performance, recovery, metabolic }

class HealthRecordsService {
  static const String _storageKey = 'health_records_vault_v1';
  static const int _isolateThresholdChars = 4096;

  static List<HealthRecordPanel>? _cachedRecords;
  static String? _cachedRawRecords;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedRecords = null;
    _cachedRawRecords = null;
  }

  static List<HealthRecordPanel> _decodePanelsIsolate(String raw) {
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(HealthRecordPanel.fromJson)
        .toList(growable: false);
  }

  static String _encodePanelsIsolate(List<HealthRecordPanel> records) =>
      jsonEncode(records.map((item) => item.toJson()).toList(growable: false));

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  Future<HealthRecordsSnapshot> build({
    required UserProfile profile,
    WellnessFunctionalAgeInsight? functionalAgeInsight,
  }) async {
    final records = await loadRecords();
    final sortedRecords = records.toList(growable: false)
      ..sort((a, b) => b.collectedAt.compareTo(a.collectedAt));
    final readingGroups = _groupReadings(sortedRecords);

    final priorityCards = <BiomarkerPriorityCard>[];
    final trendCards = <BiomarkerTrendCard>[];
    final missingSignals = <String>[];

    for (final entry in readingGroups.entries) {
      final label = entry.key;
      final readings = entry.value;
      if (readings.isEmpty) {
        continue;
      }
      final latest = readings.first;
      final accent = _statusAccent(latest);
      final statusLabel = _statusLabel(latest);
      final optimalCenter = (latest.optimalLow + latest.optimalHigh) / 2;
      final latestLabel =
          '${latest.value.toStringAsFixed(_decimalsFor(latest.value))} ${latest.unit}';
      final bestWindowLabel =
          '${latest.optimalLow.toStringAsFixed(_decimalsFor(latest.optimalLow))}-${latest.optimalHigh.toStringAsFixed(_decimalsFor(latest.optimalHigh))} ${latest.unit}';
      final delta = latest.value - optimalCenter;
      final deltaPrefix = delta > 0 ? '+' : '';

      trendCards.add(
        BiomarkerTrendCard(
          label: label,
          latestLabel: latestLabel,
          bestWindowLabel: bestWindowLabel,
          deltaLabel:
              '$deltaPrefix${delta.toStringAsFixed(_decimalsFor(delta.abs()))} ${latest.unit}',
          summary: _trendSummary(latest),
          accent: accent,
        ),
      );

      if (statusLabel != 'Optimal') {
        priorityCards.add(
          BiomarkerPriorityCard(
            label: label,
            valueLabel: latestLabel,
            statusLabel: statusLabel,
            summary: _prioritySummary(latest),
            accent: accent,
          ),
        );
      }
    }

    const expectedSignals = <String>[
      'Ferritin',
      'Vitamin D',
      'HbA1c',
      'Resting glucose',
      'hs-CRP',
      'TSH',
      'B12',
      'Magnesium',
    ];
    final availableLabels = readingGroups.keys.toSet();
    for (final signal in expectedSignals) {
      if (!availableLabels.contains(signal)) {
        missingSignals.add(signal);
      }
    }

    priorityCards.sort(
      (a, b) =>
          _priorityRank(b.statusLabel).compareTo(_priorityRank(a.statusLabel)),
    );
    trendCards.sort(
      (a, b) => _trendRank(b.accent).compareTo(_trendRank(a.accent)),
    );

    final freshnessScore = sortedRecords.isEmpty
        ? 0.0
        : _freshnessScore(sortedRecords.first.collectedAt);
    final coverageScore = (readingGroups.length.clamp(0, 8) / 8).toDouble();
    final recordsScore = (sortedRecords.length.clamp(0, 4) / 4).toDouble();
    final issuePenalty = math.min(priorityCards.length, 4) / 4;

    final biologyScore =
        ((freshnessScore * 28) +
                (coverageScore * 26) +
                (recordsScore * 20) +
                ((1 - issuePenalty) * 26))
            .round()
            .clamp(0, 100);

    final dataConfidence =
        ((freshnessScore * 46) + (coverageScore * 34) + (recordsScore * 20))
            .round()
            .clamp(0, 100);

    final age = profile.ageOn(DateTime.now());
    final bridge = functionalAgeInsight == null
        ? 'Add bloodwork to connect wearable trends with deeper biology signals.'
        : age == null
        ? '${functionalAgeInsight.statusLabel} functional age now has room for deeper lab validation.'
        : 'Chronological ${age.toStringAsFixed(0)} • functional ${functionalAgeInsight.functionalAge.toStringAsFixed(1)} • labs can explain whether recovery drift is nutritional, inflammatory, or metabolic.';

    return HealthRecordsSnapshot(
      biologyScore: biologyScore,
      biologyLabel: biologyScore >= 80
          ? 'Biology Under Control'
          : biologyScore >= 62
          ? 'Good Visibility'
          : 'Need Deeper Labs',
      biologySummary: sortedRecords.isEmpty
          ? 'Track blood test panels and biomarker trends to understand how recovery, nutrition, and metabolic health impact your performance.'
          : priorityCards.isEmpty
          ? 'Your tracked biomarkers are within optimal target ranges.'
          : 'Priority markers requiring optimization based on current training load.',
      dataConfidence: dataConfidence,
      dataConfidenceLabel: dataConfidence >= 80
          ? 'High trust'
          : dataConfidence >= 60
          ? 'Building trust'
          : 'Thin lab coverage',
      priorityCards: priorityCards.take(4).toList(growable: false),
      trendCards: trendCards.take(8).toList(growable: false),
      records: sortedRecords,
      missingSignals: missingSignals,
      functionalAgeBridge: bridge,
    );
  }

  Future<List<HealthRecordPanel>> loadRecords() async {
    try {
      final epoch = _cacheEpoch;
      final cached = _cachedRecords;
      if (cached != null) {
        return List<HealthRecordPanel>.from(cached, growable: false);
      }

      final securedRaw = await _secureStorage.read(key: _storageKey);
      if (securedRaw != null && securedRaw.isNotEmpty) {
        if (_cachedRecords != null && _cachedRawRecords == securedRaw) {
          return List<HealthRecordPanel>.from(_cachedRecords!, growable: false);
        }
        final parsed = securedRaw.length >= _isolateThresholdChars
            ? await compute(_decodePanelsIsolate, securedRaw)
            : _decodePanelsIsolate(securedRaw);
        if (epoch == _cacheEpoch) {
          _cachedRecords = List<HealthRecordPanel>.unmodifiable(parsed);
          _cachedRawRecords = securedRaw;
        }
        return List<HealthRecordPanel>.from(parsed, growable: false);
      }

      // Safe migration path: Fallback to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final records = raw
            .map((item) => jsonDecode(item) as Map<String, dynamic>)
            .map(HealthRecordPanel.fromJson)
            .toList(growable: false);

        await saveRecordsSecurely(records);
        await prefs.remove(_storageKey);
        return records;
      }
      if (epoch == _cacheEpoch) {
        _cachedRecords = const <HealthRecordPanel>[];
        _cachedRawRecords = securedRaw;
      }
    } catch (e) {
      debugPrint(
        '[HealthRecordsService] Medical Vault decryption/read error: $e',
      );
    }
    return <HealthRecordPanel>[];
  }

  Future<void> saveRecordsSecurely(
    List<HealthRecordPanel> records, {
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    final snapshot = List<HealthRecordPanel>.from(records, growable: false);
    final rawJson = snapshot.length >= 16
        ? await compute(_encodePanelsIsolate, snapshot)
        : _encodePanelsIsolate(snapshot);
    if (epoch != _cacheEpoch) return;
    await _secureStorage.write(key: _storageKey, value: rawJson);
    if (epoch == _cacheEpoch) {
      _cachedRecords = List<HealthRecordPanel>.unmodifiable(records);
      _cachedRawRecords = rawJson;
    }
  }

  Future<void> addTemplateRecord(HealthRecordTemplateKind kind) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final records = await loadRecords();
    if (epoch != _cacheEpoch) return;
    final now = DateTime.now();
    final panel = switch (kind) {
      HealthRecordTemplateKind.performance => HealthRecordPanel(
        id: 'record_${now.microsecondsSinceEpoch}',
        title: 'Performance Bloodwork',
        source: 'Imported clinic panel',
        collectedAt: now,
        note:
            'Built to connect energy, oxygen carrying capacity, and recovery resilience in one read.',
        readings: const <BiomarkerReading>[
          BiomarkerReading(
            key: 'ferritin',
            label: 'Ferritin',
            category: 'Recovery',
            value: 31,
            unit: 'ug/L',
            optimalLow: 40,
            optimalHigh: 120,
            warningLow: 20,
          ),
          BiomarkerReading(
            key: 'vitamin_d',
            label: 'Vitamin D',
            category: 'Recovery',
            value: 71,
            unit: 'nmol/L',
            optimalLow: 75,
            optimalHigh: 140,
            warningLow: 50,
          ),
          BiomarkerReading(
            key: 'b12',
            label: 'B12',
            category: 'Recovery',
            value: 420,
            unit: 'pmol/L',
            optimalLow: 350,
            optimalHigh: 700,
            warningLow: 220,
          ),
          BiomarkerReading(
            key: 'magnesium',
            label: 'Magnesium',
            category: 'Recovery',
            value: 0.79,
            unit: 'mmol/L',
            optimalLow: 0.8,
            optimalHigh: 0.95,
            warningLow: 0.7,
          ),
        ],
      ),
      HealthRecordTemplateKind.recovery => HealthRecordPanel(
        id: 'record_${now.microsecondsSinceEpoch}',
        title: 'Inflammation & Recovery Panel',
        source: 'Manual lab entry',
        collectedAt: now,
        note:
            'Targets recovery bottlenecks, inflammation drift, and thyroid-related fatigue.',
        readings: const <BiomarkerReading>[
          BiomarkerReading(
            key: 'hscrp',
            label: 'hs-CRP',
            category: 'Inflammation',
            value: 2.4,
            unit: 'mg/L',
            optimalLow: 0,
            optimalHigh: 1,
            warningHigh: 3,
          ),
          BiomarkerReading(
            key: 'tsh',
            label: 'TSH',
            category: 'Hormonal',
            value: 3.2,
            unit: 'mIU/L',
            optimalLow: 0.5,
            optimalHigh: 2.5,
            warningHigh: 4.5,
          ),
          BiomarkerReading(
            key: 'cortisol_am',
            label: 'AM Cortisol',
            category: 'Hormonal',
            value: 445,
            unit: 'nmol/L',
            optimalLow: 250,
            optimalHigh: 500,
          ),
        ],
      ),
      HealthRecordTemplateKind.metabolic => HealthRecordPanel(
        id: 'record_${now.microsecondsSinceEpoch}',
        title: 'Metabolic Resilience Panel',
        source: 'Wellness screen import',
        collectedAt: now,
        note:
            'Built to make glucose control, lipid pressure, and long-range cardiovascular risk readable.',
        readings: const <BiomarkerReading>[
          BiomarkerReading(
            key: 'hba1c',
            label: 'HbA1c',
            category: 'Metabolic',
            value: 5.5,
            unit: '%',
            optimalLow: 4.8,
            optimalHigh: 5.3,
            warningHigh: 5.7,
          ),
          BiomarkerReading(
            key: 'glucose',
            label: 'Resting glucose',
            category: 'Metabolic',
            value: 5.3,
            unit: 'mmol/L',
            optimalLow: 4.2,
            optimalHigh: 5.1,
            warningHigh: 5.6,
          ),
          BiomarkerReading(
            key: 'triglycerides',
            label: 'Triglycerides',
            category: 'Metabolic',
            value: 1.4,
            unit: 'mmol/L',
            optimalLow: 0.4,
            optimalHigh: 1.1,
            warningHigh: 1.7,
          ),
          BiomarkerReading(
            key: 'hdl',
            label: 'HDL',
            category: 'Metabolic',
            value: 1.2,
            unit: 'mmol/L',
            optimalLow: 1.3,
            optimalHigh: 2.0,
            warningLow: 1.0,
          ),
        ],
      ),
    };

    records.insert(0, panel);
    await saveRecordsSecurely(records, expectedEpoch: epoch);
    if (epoch != _cacheEpoch) return;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  Map<String, List<BiomarkerReading>> _groupReadings(
    List<HealthRecordPanel> records,
  ) {
    final result = <String, List<BiomarkerReading>>{};
    for (final record in records) {
      for (final reading in record.readings) {
        result
            .putIfAbsent(reading.label, () => <BiomarkerReading>[])
            .add(reading);
      }
    }
    return result;
  }

  String _statusLabel(BiomarkerReading reading) {
    if (_isOptimal(reading)) {
      return 'Optimal';
    }
    if (_isWarning(reading)) {
      return 'Attention';
    }
    return 'Watch';
  }

  bool _isOptimal(BiomarkerReading reading) =>
      reading.value >= reading.optimalLow &&
      reading.value <= reading.optimalHigh;

  bool _isWarning(BiomarkerReading reading) {
    if (reading.warningLow != null && reading.value < reading.warningLow!) {
      return true;
    }
    if (reading.warningHigh != null && reading.value > reading.warningHigh!) {
      return true;
    }
    return false;
  }

  Color _statusAccent(BiomarkerReading reading) {
    if (_isOptimal(reading)) {
      return const Color(0xFF22C55E);
    }
    if (_isWarning(reading)) {
      return const Color(0xFFEF4444);
    }
    return const Color(0xFFF59E0B);
  }

  String _trendSummary(BiomarkerReading reading) {
    if (_isOptimal(reading)) {
      return 'Inside the preferred operating window right now.';
    }
    if (_isWarning(reading)) {
      return 'Far enough from the target zone that this marker deserves priority attention.';
    }
    return 'Close to the target band, but not stable enough to ignore yet.';
  }

  String _prioritySummary(BiomarkerReading reading) {
    return switch (reading.label) {
      'Ferritin' =>
        'Low ferritin can quietly flatten power, motivation, and recovery even when training looks normal on the outside.',
      'Vitamin D' =>
        'Vitamin D drift often shows up as poor resilience, lower mood, and weaker immune margin.',
      'hs-CRP' =>
        'Inflammation pressure can explain why readiness feels worse than sleep and load alone would suggest.',
      'HbA1c' =>
        'This marker can reveal recovery and appetite instability long before it feels obviously metabolic.',
      'TSH' =>
        'Thyroid friction can look like vague fatigue, flatness, and slower bounce-back across the week.',
      _ =>
        'This marker is outside the preferred band and deserves a clearer recovery plan or a follow-up panel.',
    };
  }

  int _priorityRank(String label) {
    switch (label) {
      case 'Attention':
        return 3;
      case 'Watch':
        return 2;
      default:
        return 1;
    }
  }

  int _trendRank(Color color) {
    if (color == const Color(0xFFEF4444)) {
      return 3;
    }
    if (color == const Color(0xFFF59E0B)) {
      return 2;
    }
    return 1;
  }

  double _freshnessScore(DateTime latestAt) {
    final days = DateTime.now().difference(latestAt).inDays;
    if (days <= 45) {
      return 1;
    }
    if (days <= 90) {
      return 0.78;
    }
    if (days <= 180) {
      return 0.52;
    }
    return 0.24;
  }

  /// Erases all clinical health records and biomarkers from vault and legacy prefs.
  static Future<void> clearAll() async {
    final failedSteps = <String>[];
    try {
      await _secureStorage.delete(key: _storageKey);
    } catch (e, st) {
      failedSteps.add('secure_storage');
      await CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'health_records_clear_secure_storage',
      );
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (e, st) {
      failedSteps.add('shared_preferences');
      await CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'health_records_clear_prefs',
      );
    }
    if (failedSteps.isNotEmpty) {
      await CrashReportingService.instance.recordError(
        StateError(
          'HealthRecordsService.clearAll failed steps: ${failedSteps.join(", ")}',
        ),
        StackTrace.current,
        reason: 'health_records_clear_partial_failure',
      );
    }
  }

  int _decimalsFor(double value) {
    final normalized = value.abs();
    if ((normalized - normalized.round()).abs() < 0.01) {
      return 0;
    }
    if (normalized < 10) {
      return 1;
    }
    return 0;
  }
}
