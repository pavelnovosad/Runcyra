import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../performance/performance_center_service.dart';
import '../wellness/wellness_service.dart';

class DataTruthService {
  DataTruthService({
    WellnessService? wellnessService,
    PerformanceCenterService? performanceService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _performanceService = performanceService ?? PerformanceCenterService();

  final WellnessService _wellnessService;
  final PerformanceCenterService _performanceService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static DataTruthSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<DataTruthSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  Future<DataTruthSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final profileKey =
        '${profile.name}|${profile.totalXp}|${profile.unlockedChallenges.length}';
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        _cachedProfileKey == profileKey &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh &&
        _inFlightBuild != null &&
        _inFlightProfileKey == profileKey) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild(profile: profile)
        .then((snapshot) {
          if (_cacheEpoch == epoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
            _cachedProfileKey = profileKey;
          }
          return snapshot;
        })
        .whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == profileKey) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = profileKey;
    return future;
  }

  Future<DataTruthSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final wellnessFuture = _wellnessService.getSnapshot();
    final sourcesFuture = _wellnessService.getSources();
    final performanceFuture = _performanceService.build(profile: profile);
    await Future.wait([wellnessFuture, sourcesFuture, performanceFuture]);
    final wellness = await wellnessFuture;
    final sources = await sourcesFuture;
    final performance = await performanceFuture;

    final summaries = wellness.dailySummaries;
    final sleepDays = summaries.where((day) => day.sleepMinutes > 0).length;
    final hrvDays = summaries.where((day) => day.hrv != null).length;
    final restingHrDays = summaries
        .where((day) => day.restingHr != null)
        .length;
    final liveSources = sources.where((source) => source.isConnected).length;
    final coverageScore =
        ((sleepDays / 7).clamp(0.0, 1.0) * 42 +
                (hrvDays / 7).clamp(0.0, 1.0) * 28 +
                (restingHrDays / 7).clamp(0.0, 1.0) * 20 +
                (liveSources / sources.length).clamp(0.0, 1.0) * 10)
            .round()
            .clamp(0, 100);
    final score =
        ((wellness.confidence.score * 0.44) +
                (coverageScore * 0.34) +
                ((wellness.isLive ? 100 : 35) * 0.12) +
                (performance.connectedSources.clamp(0, 4) / 4 * 100 * 0.10))
            .round()
            .clamp(0, 100);

    return DataTruthSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Truth Layer Strong'
          : score >= 64
          ? 'Truth Layer Usable'
          : 'Truth Layer Thin',
      commandSummary:
          'This layer is stronger than a normal integrations screen because it makes every important number traceable to synced inputs, coverage windows, and current signal depth.',
      metrics: <DataTruthMetric>[
        DataTruthMetric(
          label: 'Signal confidence',
          value: '${wellness.confidence.score}',
          unit: '/100',
          status: wellness.confidence.label,
          summary:
              'This is the first gate. If synced physiology is thin, the product should say so instead of pretending certainty.',
          progress: wellness.confidence.score / 100,
          accent: const Color(0xFF38BDF8),
        ),
        DataTruthMetric(
          label: '7-day coverage',
          value: '$coverageScore',
          unit: '/100',
          status: coverageScore >= 80
              ? 'Dense'
              : coverageScore >= 60
              ? 'Usable'
              : 'Sparse',
          summary:
              'A score can only be trusted if the recent coverage is deep enough across sleep, HRV, and resting heart rate.',
          progress: coverageScore / 100,
          accent: const Color(0xFF22C55E),
        ),
        DataTruthMetric(
          label: 'Live sync state',
          value: wellness.isLive ? '1' : '0',
          unit: '/1',
          status: wellness.isLive ? 'Live' : 'Fallback',
          summary:
              'Derived layers should know whether they are reading live synced health data or operating with degraded signal depth.',
          progress: wellness.isLive ? 1 : 0.35,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      sources: sources
          .map(
            (source) => DataTruthSourceCard(
              title: source.name,
              status: source.isConnected
                  ? 'Connected'
                  : source.isDetected
                  ? 'Detected'
                  : 'Missing',
              summary: source.detail,
              accent: source.isConnected
                  ? const Color(0xFF22C55E)
                  : source.isDetected
                  ? const Color(0xFF38BDF8)
                  : const Color(0xFFF59E0B),
              progress: source.isConnected
                  ? 1
                  : source.isDetected
                  ? 0.58
                  : 0.18,
            ),
          )
          .toList(growable: false),
      inputs: _buildInputs(wellness),
    );
  }

  List<DataTruthInputRow> _buildInputs(WellnessSnapshot wellness) {
    final latest = wellness.dailySummaries.isNotEmpty
        ? wellness.dailySummaries.last
        : null;
    return <DataTruthInputRow>[
      DataTruthInputRow(
        label: 'Sleep duration',
        value: latest == null ? 'Missing' : _formatMinutes(latest.sleepMinutes),
        source: 'Platform health sync',
        windowLabel: 'Last valid night',
        isLive: latest != null && latest.sleepMinutes > 0,
        accent: const Color(0xFF8B5CF6),
      ),
      DataTruthInputRow(
        label: 'HRV',
        value: latest?.hrv == null
            ? 'Missing'
            : latest!.hrv!.toStringAsFixed(0),
        source: 'Platform health sync',
        windowLabel: 'Latest valid sample',
        isLive: latest?.hrv != null,
        accent: const Color(0xFF38BDF8),
      ),
      DataTruthInputRow(
        label: 'Resting HR',
        value: latest?.restingHr == null
            ? 'Missing'
            : latest!.restingHr!.toStringAsFixed(0),
        source: 'Platform health sync',
        windowLabel: 'Latest valid sample',
        isLive: latest?.restingHr != null,
        accent: const Color(0xFF22C55E),
      ),
      DataTruthInputRow(
        label: 'Steps',
        value: latest == null ? 'Missing' : '${latest.steps}',
        source: 'Platform health sync',
        windowLabel: 'Today / last synced day',
        isLive: latest != null && latest.steps > 0,
        accent: const Color(0xFF06B6D4),
      ),
    ];
  }

  String _formatMinutes(double minutes) {
    final total = minutes.round();
    final hours = total ~/ 60;
    final mins = total % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }
}
