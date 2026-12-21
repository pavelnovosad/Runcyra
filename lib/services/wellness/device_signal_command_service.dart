import 'package:flutter/material.dart';

import '../../models/device_signal_command_models.dart';
import '../../models/wellness_snapshot.dart';
import 'wellness_service.dart';

class DeviceSignalCommandService {
  DeviceSignalCommandService({WellnessService? wellnessService})
    : _wellnessService = wellnessService ?? WellnessService.instance;

  final WellnessService _wellnessService;

  static DeviceSignalSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static Future<DeviceSignalSnapshot>? _inFlightBuild;
  static const Duration _cacheTtl = Duration(seconds: 5);
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _inFlightBuild = null;
  }

  Future<DeviceSignalSnapshot> build({bool forceRefresh = false}) {
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh && _inFlightBuild != null) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild()
        .then((snapshot) {
          if (epoch == _cacheEpoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
          }
          return snapshot;
        })
        .whenComplete(() {
          if (epoch == _cacheEpoch) {
            _inFlightBuild = null;
          }
        });
    _inFlightBuild = future;
    return future;
  }

  Future<DeviceSignalSnapshot> _computeBuild() async {
    final snapshotFuture = _wellnessService.getSnapshot();
    final sourcesFuture = _wellnessService.getSources();
    await Future.wait([snapshotFuture, sourcesFuture]);
    final snapshot = await snapshotFuture;
    final sources = await sourcesFuture;

    final connectedCount = sources.where((source) => source.isConnected).length;
    final detectedCount = sources.where((source) => source.isDetected).length;
    final platformSource = sources.firstWhere(
      (source) =>
          source.type == WellnessSourceType.appleHealth ||
          source.type == WellnessSourceType.healthConnect,
    );
    final missingSignals = snapshot.confidence.missingSignals.length;
    final sourceTrust = snapshot.confidence.score;
    final syncFreshness = _freshnessScore(
      snapshot.refreshedAt,
      snapshot.isLive,
    );
    final connectedCoverage = sources.isEmpty
        ? 0
        : ((connectedCount / sources.length) * 100).round();
    final detectedCoverage = sources.isEmpty
        ? 0
        : ((detectedCount / sources.length) * 100).round();
    final commandScore =
        ((sourceTrust * 0.34) +
                (syncFreshness * 0.24) +
                (connectedCoverage * 0.22) +
                (detectedCoverage * 0.20))
            .round()
            .clamp(0, 100);

    final metrics = <DeviceSignalMetric>[
      DeviceSignalMetric(
        label: 'Signal trust',
        value: '$sourceTrust',
        unit: '/100',
        status: snapshot.confidence.label,
        summary:
            'This score reflects whether the command layers are working with deep enough sleep, recovery, and cardio signals to make sharp decisions.',
        progress: sourceTrust / 100,
        accent: const Color(0xFF38BDF8),
      ),
      DeviceSignalMetric(
        label: 'Sync freshness',
        value: '$syncFreshness',
        unit: '/100',
        status: syncFreshness >= 80 ? 'Live' : 'Watch this',
        summary:
            'A premium health system is not only connected. It also knows whether the latest readings are recent enough to trust today.',
        progress: syncFreshness / 100,
        accent: const Color(0xFF22C55E),
      ),
      DeviceSignalMetric(
        label: 'Source coverage',
        value: '$connectedCoverage',
        unit: '/100',
        status: connectedCoverage >= 60 ? 'Multi-layer' : 'Thin',
        summary:
            'Coverage tracks whether the app is relying on one narrow pipeline or a broader source layer that can absorb sync gaps.',
        progress: connectedCoverage / 100,
        accent: const Color(0xFFF59E0B),
      ),
      DeviceSignalMetric(
        label: 'Blind spot pressure',
        value: '$missingSignals',
        unit: 'gaps',
        status: missingSignals <= 1 ? 'Contained' : 'Elevated',
        summary:
            'The best products surface exactly which missing signals are lowering confidence before the user misreads the dashboard.',
        progress: (1 - (missingSignals / 6)).clamp(0.0, 1.0),
        accent: const Color(0xFFF97316),
      ),
    ];

    final sourceLanes = sources
        .map((source) => _buildSourceLane(source: source))
        .toList(growable: false);

    final coverage = <DeviceSignalCoverageLane>[
      DeviceSignalCoverageLane(
        title: 'Recovery layer',
        summary: missingSignals == 0
            ? 'Recovery is running on a complete enough signal stack right now.'
            : 'Recovery confidence is being capped by missing physiology signals.',
        coverageScore: sourceTrust,
        status: sourceTrust >= 78 ? 'Operational' : 'Needs depth',
        accent: const Color(0xFF38BDF8),
      ),
      DeviceSignalCoverageLane(
        title: 'Sleep layer',
        summary: snapshot.sleepNeed.recommendedMinutes > 0
            ? 'Sleep orchestration is active and can drive bedtime and wake logic.'
            : 'Sleep protection gets stronger once the platform source starts sending full sessions.',
        coverageScore: (sourceTrust - missingSignals * 5).clamp(0, 100),
        status: snapshot.sleepNeed.recommendedMinutes > 0
            ? 'Guided'
            : 'Partial',
        accent: const Color(0xFF8B5CF6),
      ),
      DeviceSignalCoverageLane(
        title: 'Training load layer',
        summary: connectedCount >= 2
            ? 'Training decisions can lean on multiple device pathways instead of a single pipe.'
            : 'Load guidance works, but a second source path would reduce fragility.',
        coverageScore: ((connectedCoverage * 0.65) + (syncFreshness * 0.35))
            .round()
            .clamp(0, 100),
        status: connectedCount >= 2 ? 'Resilient' : 'Single path',
        accent: const Color(0xFF22C55E),
      ),
      DeviceSignalCoverageLane(
        title: 'Vendor depth',
        summary: detectedCount >= 2
            ? 'Multiple device ecosystems have already been detected in the health layer.'
            : 'The app can see one ecosystem clearly, but vendor diversity is still shallow.',
        coverageScore: ((detectedCoverage * 0.7) + (connectedCoverage * 0.3))
            .round()
            .clamp(0, 100),
        status: detectedCount >= 2 ? 'Stacked' : 'Limited',
        accent: const Color(0xFFF59E0B),
      ),
    ];

    final recommendations = _buildRecommendations(
      platformSource: platformSource,
      connectedCount: connectedCount,
      detectedCount: detectedCount,
      snapshot: snapshot,
    );

    return DeviceSignalSnapshot(
      commandScore: commandScore,
      commandLabel: commandScore >= 82
          ? 'Signal Engine Strong'
          : commandScore >= 64
          ? 'Signal Engine Building'
          : 'Signal Engine Fragile',
      commandSummary:
          'This layer is stronger than a normal integrations page because it explains not only what is connected, but how that changes decision quality across recovery, sleep, and training.',
      metrics: metrics,
      sources: sourceLanes,
      coverage: coverage,
      recommendations: recommendations,
      platformSourceLabel: platformSource.name,
      platformConnected: platformSource.isConnected,
      platformBuiltIn: platformSource.type == WellnessSourceType.appleHealth,
      connectedCount: connectedCount,
      detectedCount: detectedCount,
    );
  }

  DeviceSignalSourceLane _buildSourceLane({
    required WellnessSourceInfo source,
  }) {
    final isPlatform =
        source.type == WellnessSourceType.appleHealth ||
        source.type == WellnessSourceType.healthConnect;
    final healthScore = source.isConnected
        ? (isPlatform ? 92 : 76)
        : source.isDetected
        ? 62
        : source.status == WellnessSourceStatus.partial
        ? 44
        : 28;

    final tags = switch (source.type) {
      WellnessSourceType.appleHealth => <String>[
        'Sleep sessions',
        'Recovery vitals',
        'Workout history',
      ],
      WellnessSourceType.healthConnect => <String>[
        'Android hub',
        'Cross-app ingest',
        'Background sync',
      ],
      WellnessSourceType.garmin => <String>[
        'Endurance load',
        'Daily activity',
        'Wearable depth',
      ],
      WellnessSourceType.coros => <String>[
        'Training device',
        'Sleep routing',
        'Cardio feed',
      ],
      WellnessSourceType.manual => <String>[
        'Fallback input',
        'Gap cover',
        'User-entered',
      ],
    };

    return DeviceSignalSourceLane(
      source: source,
      healthScore: healthScore,
      reliabilityLabel: healthScore >= 85
          ? 'Primary engine'
          : healthScore >= 65
          ? 'Useful layer'
          : healthScore >= 45
          ? 'Partial lane'
          : 'Weak lane',
      summary: source.detail,
      contributionTags: tags,
      gapLabel: source.isConnected
          ? 'No urgent gap'
          : isPlatform
          ? 'Permissions incomplete'
          : 'Needs system sync',
    );
  }

  List<DeviceSignalRecommendation> _buildRecommendations({
    required WellnessSourceInfo platformSource,
    required int connectedCount,
    required int detectedCount,
    required WellnessSnapshot snapshot,
  }) {
    final cards = <DeviceSignalRecommendation>[];

    if (!platformSource.isConnected) {
      cards.add(
        DeviceSignalRecommendation(
          title: 'Lock the platform source first',
          body:
              '${platformSource.name} is the command backbone. Until it is fully authorized, every downstream score carries avoidable uncertainty.',
          priorityLabel: 'Highest leverage',
          accent: const Color(0xFF38BDF8),
        ),
      );
    }

    if (snapshot.confidence.missingSignals.isNotEmpty) {
      cards.add(
        DeviceSignalRecommendation(
          title: 'Close the biggest blind spots',
          body:
              'Missing signals right now: ${snapshot.confidence.missingSignals.take(3).join(', ')}. Filling those gaps improves the trust of recovery and sleep guidance faster than adding more UI.',
          priorityLabel: 'Confidence gain',
          accent: const Color(0xFFF97316),
        ),
      );
    }

    if (connectedCount < 2) {
      cards.add(
        DeviceSignalRecommendation(
          title: 'Add a second signal path',
          body:
              'A single-source health stack is easy to break with one sync miss. The app becomes visibly stronger when device and platform layers reinforce each other.',
          priorityLabel: 'Resilience upgrade',
          accent: const Color(0xFF22C55E),
        ),
      );
    }

    if (detectedCount < 2) {
      cards.add(
        const DeviceSignalRecommendation(
          title: 'Deepen vendor routing',
          body:
              'Wearable ecosystems differ in what they push into the system health store. Making that explicit helps users understand why some metrics feel richer than others.',
          priorityLabel: 'Depth upgrade',
          accent: Color(0xFFF59E0B),
        ),
      );
    }

    if (cards.isEmpty) {
      cards.add(
        const DeviceSignalRecommendation(
          title: 'Signal stack is in a strong state',
          body:
              'The next advantage is not another connection. It is better interpretation of already-healthy data across the command centers.',
          priorityLabel: 'Stable',
          accent: Color(0xFF8B5CF6),
        ),
      );
    }

    return cards.take(4).toList(growable: false);
  }

  int _freshnessScore(DateTime refreshedAt, bool isLive) {
    final age = DateTime.now().difference(refreshedAt);
    final minutes = age.inMinutes;
    if (isLive && minutes <= 60) {
      return 94;
    }
    if (minutes <= 240) {
      return 82;
    }
    if (minutes <= 720) {
      return 68;
    }
    if (minutes <= 1440) {
      return 54;
    }
    return 36;
  }
}
