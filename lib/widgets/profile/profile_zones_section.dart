import 'dart:async';
import '../cyra/accessible_draggable_sheet.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../models/zone_data.dart';
import '../../models/training_session.dart';
import '../../services/accessibility_announcer.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../services/training/zone_calculation_service.dart';
import '../../services/training/vo2max_estimation_service.dart';
import '../../utils/numeric_form_validators.dart';
import '../../localization/app_strings.dart';
import '../../widgets/zone_visualizer.dart';
import '../../widgets/profile_vo2_trend_chart.dart';
import '../../screens/training/zone_calibration_screen.dart';
import '../cyra/cyra_route_title.dart';

String _formatZonePace(double secondsPerKm, {bool isImperial = false}) {
  final adjusted = isImperial
      ? secondsPerKm / UnitPreferencesService.kmToMiles
      : secondsPerKm;
  return RunCyraFormatters.formatPaceSeconds(
    adjusted,
    fallback: '0:00',
    respectUnitPreference: false,
  );
}

String _formatZonePaceRange(
  double minPace,
  double maxPace, {
  bool isImperial = false,
}) {
  final unit = isImperial ? '/mi' : '/km';
  return '${_formatZonePace(minPace, isImperial: isImperial)} - ${_formatZonePace(maxPace, isImperial: isImperial)} $unit';
}

class _ZoneCacheBundle {
  final List<ZoneDistribution> hrDistributions;
  final double hrTrackedHours;
  final List<ZoneDistribution> paceDistributions;
  final int runningSessionCount;
  final double runningDistanceKm;
  final String bestPaceLabel;
  final List<ZoneDistribution> runPowerDistributions;
  final int runPowerSessionCount;
  final String runAvgPowerLabel;
  final String runMaxPowerLabel;
  final List<ZoneDistribution> bikePowerDistributions;
  final int bikePowerSessionCount;
  final String bikeAvgPowerLabel;
  final String bikeMaxPowerLabel;

  const _ZoneCacheBundle({
    required this.hrDistributions,
    required this.hrTrackedHours,
    required this.paceDistributions,
    required this.runningSessionCount,
    required this.runningDistanceKm,
    required this.bestPaceLabel,
    required this.runPowerDistributions,
    required this.runPowerSessionCount,
    required this.runAvgPowerLabel,
    required this.runMaxPowerLabel,
    required this.bikePowerDistributions,
    required this.bikePowerSessionCount,
    required this.bikeAvgPowerLabel,
    required this.bikeMaxPowerLabel,
  });
}

_ZoneCacheBundle _computeZoneCacheBundleIsolate(
  ({List<TrainingSession> sessions, UserZoneConfig zoneConfig, bool isImperial})
  args,
) {
  final zoneService = ZoneCalculationService();
  final zoneConfig = args.zoneConfig;
  final sessions = args.sessions;
  final isImperial = args.isImperial;

  Map<int, Duration> emptyTotals() => <int, Duration>{
    1: Duration.zero,
    2: Duration.zero,
    3: Duration.zero,
    4: Duration.zero,
    5: Duration.zero,
  };

  // Single-pass aggregation across HR, running pace, running power, and cycling power streams.
  final hrTotals = emptyTotals();
  int hrTotalSeconds = 0;
  int hrTrackedSeconds = 0;

  final paceTotals = emptyTotals();
  int paceTotalSeconds = 0;
  int runningSessionCount = 0;
  double runningDistanceKm = 0.0;
  double? bestPace;

  final runPowerZones = zoneConfig.runningPowerZones;
  final runPowerTotals = {for (final z in runPowerZones) z.zone: Duration.zero};
  int runPowerTotalSeconds = 0;
  int runPowerSessionCount = 0;
  int runPowerSum = 0;
  int runPowerAvgCount = 0;
  int? runMaxPower;

  final bikePowerZones = zoneConfig.cyclingPowerZones;
  final bikePowerTotals = {
    for (final z in bikePowerZones) z.zone: Duration.zero,
  };
  int bikePowerTotalSeconds = 0;
  int bikePowerSessionCount = 0;
  int bikePowerSum = 0;
  int bikePowerAvgCount = 0;
  int? bikeMaxPower;

  for (final session in sessions) {
    final movingSeconds = session.movingTime.inSeconds;
    if (session.averageHeartRate != null) {
      hrTrackedSeconds += movingSeconds;
    }

    // 1. Heart rate zones
    final hrStream = session.heartRateBySecond;
    if (hrStream != null && hrStream.isNotEmpty) {
      for (final hr in hrStream) {
        final zone = zoneService.getZoneForHR(hr.round(), zoneConfig);
        hrTotals[zone] = hrTotals[zone]! + const Duration(seconds: 1);
        hrTotalSeconds++;
      }
    } else if (session.averageHeartRate != null && movingSeconds > 0) {
      final zone = zoneService.getZoneForHR(
        session.averageHeartRate!.round(),
        zoneConfig,
      );
      hrTotals[zone] = hrTotals[zone]! + session.movingTime;
      hrTotalSeconds += movingSeconds;
    }

    // 2. Running pace + running power zones
    if (session.activityType.isRunningLike) {
      runningSessionCount++;
      runningDistanceKm += session.distance;
      final bp = session.bestPace;
      if (bp != null && (bestPace == null || bp < bestPace)) {
        bestPace = bp;
      }

      final paceStream = session.paceBySecond;
      if (paceStream != null && paceStream.isNotEmpty) {
        for (final pace in paceStream) {
          if (pace <= 0 || pace >= 3600) continue;
          final zone = zoneService.getZoneForPace(pace, zoneConfig);
          paceTotals[zone] = paceTotals[zone]! + const Duration(seconds: 1);
          paceTotalSeconds++;
        }
      } else if (session.averagePaceSecondsPerKm != null && movingSeconds > 0) {
        final zone = zoneService.getZoneForPace(
          session.averagePaceSecondsPerKm!,
          zoneConfig,
        );
        paceTotals[zone] = paceTotals[zone]! + session.movingTime;
        paceTotalSeconds += movingSeconds;
      }

      final powerStream = session.powerBySecond;
      final hasRunPower =
          (powerStream != null && powerStream.isNotEmpty) ||
          session.avgPower != null;
      if (hasRunPower) {
        runPowerSessionCount++;
        final ap = session.avgPower;
        if (ap != null) {
          runPowerSum += ap;
          runPowerAvgCount++;
        }
        final mp = session.maxPower ?? ap;
        if (mp != null && (runMaxPower == null || mp > runMaxPower)) {
          runMaxPower = mp;
        }
      }
      if (powerStream != null && powerStream.isNotEmpty) {
        for (final power in powerStream) {
          if (power < 0) continue;
          final zone = zoneService.getZoneForPower(
            power,
            zoneConfig,
            isCycling: false,
          );
          runPowerTotals[zone] =
              (runPowerTotals[zone] ?? Duration.zero) +
              const Duration(seconds: 1);
          runPowerTotalSeconds++;
        }
      } else if (session.avgPower != null && movingSeconds > 0) {
        final zone = zoneService.getZoneForPower(
          session.avgPower!.toDouble(),
          zoneConfig,
          isCycling: false,
        );
        runPowerTotals[zone] =
            (runPowerTotals[zone] ?? Duration.zero) + session.movingTime;
        runPowerTotalSeconds += movingSeconds;
      }
    }

    // 3. Cycling power zones
    if (session.activityType.isCyclingLike) {
      final powerStream = session.powerBySecond;
      final hasBikePower =
          (powerStream != null && powerStream.isNotEmpty) ||
          session.avgPower != null;
      if (hasBikePower) {
        bikePowerSessionCount++;
        final ap = session.avgPower;
        if (ap != null) {
          bikePowerSum += ap;
          bikePowerAvgCount++;
        }
        final mp = session.maxPower ?? ap;
        if (mp != null && (bikeMaxPower == null || mp > bikeMaxPower)) {
          bikeMaxPower = mp;
        }
      }
      if (powerStream != null && powerStream.isNotEmpty) {
        for (final power in powerStream) {
          if (power < 0) continue;
          final zone = zoneService.getZoneForPower(
            power,
            zoneConfig,
            isCycling: true,
          );
          bikePowerTotals[zone] =
              (bikePowerTotals[zone] ?? Duration.zero) +
              const Duration(seconds: 1);
          bikePowerTotalSeconds++;
        }
      } else if (session.avgPower != null && movingSeconds > 0) {
        final zone = zoneService.getZoneForPower(
          session.avgPower!.toDouble(),
          zoneConfig,
          isCycling: true,
        );
        bikePowerTotals[zone] =
            (bikePowerTotals[zone] ?? Duration.zero) + session.movingTime;
        bikePowerTotalSeconds += movingSeconds;
      }
    }
  }

  List<ZoneDistribution> buildPowerDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
    List<PowerZone> zones,
  ) {
    if (totalSeconds == 0) return const <ZoneDistribution>[];
    return zones
        .map((zone) {
          final duration = totals[zone.zone] ?? Duration.zero;
          if (duration.inSeconds == 0) return null;
          return ZoneDistribution(
            zone: zone.zone,
            name: zone.name,
            duration: duration,
            percentage: duration.inSeconds / totalSeconds * 100,
            color: zone.color,
            rangeLabel: '${zone.minWatts}-${zone.maxWatts} W',
          );
        })
        .whereType<ZoneDistribution>()
        .toList();
  }

  return _ZoneCacheBundle(
    hrDistributions: hrTotalSeconds == 0
        ? const <ZoneDistribution>[]
        : zoneConfig.hrZones
              .map((zone) {
                final duration = hrTotals[zone.zone] ?? Duration.zero;
                if (duration.inSeconds == 0) return null;
                return ZoneDistribution(
                  zone: zone.zone,
                  name: zone.name,
                  duration: duration,
                  percentage: duration.inSeconds / hrTotalSeconds * 100,
                  color: zone.color,
                  rangeLabel: '${zone.minBpm}-${zone.maxBpm} bpm',
                );
              })
              .whereType<ZoneDistribution>()
              .toList(),
    hrTrackedHours: hrTrackedSeconds / 3600,
    paceDistributions: paceTotalSeconds == 0
        ? const <ZoneDistribution>[]
        : zoneConfig.paceZones
              .map((zone) {
                final duration = paceTotals[zone.zone] ?? Duration.zero;
                if (duration.inSeconds == 0) return null;
                return ZoneDistribution(
                  zone: zone.zone,
                  name: zone.name,
                  duration: duration,
                  percentage: duration.inSeconds / paceTotalSeconds * 100,
                  color: zone.color,
                  rangeLabel: _formatZonePaceRange(
                    zone.minPace,
                    zone.maxPace,
                    isImperial: isImperial,
                  ),
                );
              })
              .whereType<ZoneDistribution>()
              .toList(),
    runningSessionCount: runningSessionCount,
    runningDistanceKm: runningDistanceKm,
    bestPaceLabel: bestPace == null
        ? '--'
        : _formatZonePace(bestPace, isImperial: isImperial),
    runPowerDistributions: buildPowerDistributions(
      runPowerTotals,
      runPowerTotalSeconds,
      runPowerZones,
    ),
    runPowerSessionCount: runPowerSessionCount,
    runAvgPowerLabel: runPowerAvgCount == 0
        ? '--'
        : '${(runPowerSum / runPowerAvgCount).round()} W',
    runMaxPowerLabel: runMaxPower == null ? '--' : '$runMaxPower W',
    bikePowerDistributions: buildPowerDistributions(
      bikePowerTotals,
      bikePowerTotalSeconds,
      bikePowerZones,
    ),
    bikePowerSessionCount: bikePowerSessionCount,
    bikeAvgPowerLabel: bikePowerAvgCount == 0
        ? '--'
        : '${(bikePowerSum / bikePowerAvgCount).round()} W',
    bikeMaxPowerLabel: bikeMaxPower == null ? '--' : '$bikeMaxPower W',
  );
}

Vo2TrendSummary _buildProfileVo2SummaryIsolate(
  ({
    List<TrainingSession> activities,
    DateTime referenceDate,
    Vo2TrendRange range,
    UserProfile profile,
  })
  args,
) {
  return Vo2MaxEstimationService().buildSummary(
    activities: args.activities,
    referenceDate: args.referenceDate,
    range: args.range,
    profile: args.profile,
  );
}

class ProfileZonesSection extends StatefulWidget {
  const ProfileZonesSection({
    super.key,
    required this.profile,
    required this.sessions,
    required this.isActivityDataLoading,
    required this.onReloadProfile,
  });

  final UserProfile profile;
  final List<TrainingSession> sessions;
  final bool isActivityDataLoading;
  final VoidCallback onReloadProfile;

  @override
  State<ProfileZonesSection> createState() => _ProfileZonesSectionState();
}

class _ProfileZonesSectionState extends State<ProfileZonesSection> {
  final UserProfileService _profileService = UserProfileService();
  final Vo2MaxEstimationService _vo2Service = Vo2MaxEstimationService();
  final _selectedVo2Range = ValueNotifier<Vo2TrendRange>(Vo2TrendRange.quarter);

  bool _hasComputedZones = false;
  List<ZoneDistribution> _hrDistributions = const [];
  double _hrTrackedHours = 0;
  List<ZoneDistribution> _paceDistributions = const [];
  int _runningSessionCount = 0;
  double _runningDistanceKm = 0;
  String _bestPaceLabelValue = '--';
  List<ZoneDistribution> _runPowerDistributions = const [];
  int _runPowerSessionCount = 0;
  String _runAvgPowerLabel = '--';
  String _runMaxPowerLabel = '--';
  List<ZoneDistribution> _bikePowerDistributions = const [];
  int _bikePowerSessionCount = 0;
  String _bikeAvgPowerLabel = '--';
  String _bikeMaxPowerLabel = '--';
  final Map<Vo2TrendRange, Vo2TrendSummary> _vo2Cache = {};
  String? _lastVo2Signature;
  int _vo2EvalToken = 0;
  int _zoneEvalToken = 0;

  String _computeSessionsSignature(
    List<TrainingSession> sessions,
    UserProfile profile,
  ) {
    int latestMs = 0;
    for (final s in sessions) {
      final ms = s.dateTime.millisecondsSinceEpoch;
      if (ms > latestMs) latestMs = ms;
    }
    return '${sessions.length}:$latestMs:${profile.birthYear}:${profile.zoneConfig.maxHeartRate}:${profile.zoneConfig.restingHeartRate}';
  }

  void _onVo2RangeChanged() {
    if (!mounted || widget.isActivityDataLoading) return;
    _ensureVo2SummaryLoaded(_selectedVo2Range.value);
  }

  void _ensureVo2SummaryLoaded(Vo2TrendRange range) {
    if (_vo2Cache.containsKey(range)) return;
    final token = ++_vo2EvalToken;
    final activities = widget.sessions;
    final profile = widget.profile;
    final now = DateTime.now();

    if (activities.length < 10) {
      _vo2Cache[range] = _vo2Service.buildSummary(
        activities: activities,
        referenceDate: now,
        range: range,
        profile: profile,
      );
      if (mounted) setState(() {});
      return;
    }

    unawaited(
      compute(_buildProfileVo2SummaryIsolate, (
        activities: activities,
        referenceDate: now,
        range: range,
        profile: profile,
      )).then((summary) {
        if (!mounted || token != _vo2EvalToken) return;
        _vo2Cache[range] = summary;
        setState(() {});
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedVo2Range.addListener(_onVo2RangeChanged);
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    if (!widget.isActivityDataLoading) {
      _recomputeZoneCaches();
      _ensureVo2SummaryLoaded(_selectedVo2Range.value);
    }
  }

  void _onUnitPreferenceChanged() {
    if (!mounted) return;
    setState(() {
      if (!widget.isActivityDataLoading) {
        _recomputeZoneCaches();
      }
    });
  }

  @override
  void didUpdateWidget(covariant ProfileZonesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActivityDataLoading &&
        (!_hasComputedZones ||
            oldWidget.isActivityDataLoading ||
            !identical(oldWidget.profile, widget.profile) ||
            !identical(oldWidget.sessions, widget.sessions))) {
      _recomputeZoneCaches();
    }
  }

  void _applyZoneBundle(_ZoneCacheBundle bundle) {
    _hrDistributions = bundle.hrDistributions;
    _hrTrackedHours = bundle.hrTrackedHours;
    _paceDistributions = bundle.paceDistributions;
    _runningSessionCount = bundle.runningSessionCount;
    _runningDistanceKm = bundle.runningDistanceKm;
    _bestPaceLabelValue = bundle.bestPaceLabel;
    _runPowerDistributions = bundle.runPowerDistributions;
    _runPowerSessionCount = bundle.runPowerSessionCount;
    _runAvgPowerLabel = bundle.runAvgPowerLabel;
    _runMaxPowerLabel = bundle.runMaxPowerLabel;
    _bikePowerDistributions = bundle.bikePowerDistributions;
    _bikePowerSessionCount = bundle.bikePowerSessionCount;
    _bikeAvgPowerLabel = bundle.bikeAvgPowerLabel;
    _bikeMaxPowerLabel = bundle.bikeMaxPowerLabel;
  }

  void _recomputeZoneCaches() {
    final zoneConfig = widget.profile.zoneConfig;
    final sessions = widget.sessions;
    final token = ++_zoneEvalToken;

    final nextSig = _computeSessionsSignature(sessions, widget.profile);
    if (nextSig != _lastVo2Signature) {
      _lastVo2Signature = nextSig;
      _vo2Cache.clear();
      _vo2EvalToken++;
    }
    _hasComputedZones = true;
    _ensureVo2SummaryLoaded(_selectedVo2Range.value);

    // Count samples quickly; offload stream aggregation to a background isolate when non-trivial.
    int sampleEstimate = 0;
    for (final s in sessions) {
      sampleEstimate +=
          (s.heartRateBySecond?.length ?? 0) +
          (s.paceBySecond?.length ?? 0) +
          (s.powerBySecond?.length ?? 0);
      if (sampleEstimate >= 500) break;
    }

    final isImperial = UnitPreferencesService.instance.isImperial;
    if (sampleEstimate < 500 && sessions.length < 15) {
      _applyZoneBundle(
        _computeZoneCacheBundleIsolate((
          sessions: sessions,
          zoneConfig: zoneConfig,
          isImperial: isImperial,
        )),
      );
      return;
    }

    unawaited(
      compute(_computeZoneCacheBundleIsolate, (
        sessions: sessions,
        zoneConfig: zoneConfig,
        isImperial: isImperial,
      )).then((bundle) {
        if (!mounted || token != _zoneEvalToken) return;
        setState(() => _applyZoneBundle(bundle));
      }),
    );
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _selectedVo2Range.removeListener(_onVo2RangeChanged);
    _selectedVo2Range.dispose();
    super.dispose();
  }

  Widget _buildHRZonesCard() {
    final zoneConfig = widget.profile.zoneConfig;

    return _buildZoneCardShell(
      title: 'Heart Rate Zones',
      subtitle:
          'Your saved Max HR and custom thresholds are now used when activities are analyzed.',
      onEdit: _openZoneCalibrationScreen,
      accent: const Color(0xFFE53935),
      icon: Icons.favorite_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZoneVisualizer(
            type: 'hr',
            embedded: true,
            zoneDistributions: _hrDistributions,
            userZoneConfig: zoneConfig,
            headerMetrics: [
              ZoneHeaderMetric(
                label: 'MAX HR',
                value: '${zoneConfig.maxHeartRate} bpm',
              ),
              ZoneHeaderMetric(
                label: 'REST HR',
                value: '${zoneConfig.restingHeartRate} bpm',
              ),
              ZoneHeaderMetric(
                label: 'TRACKED',
                value: '${_hrTrackedHours.toStringAsFixed(1)} h',
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInlineActionRow(
            label: 'Edit heart rate parameters',
            onTap: _showEditHRDialog,
          ),
        ],
      ),
    );
  }

  Widget _buildPaceZonesCard() {
    final zoneConfig = widget.profile.zoneConfig;

    return _buildZoneCardShell(
      title: 'Pace Zones',
      subtitle:
          'Based on running activities. Custom pace thresholds feed straight into the activity zone view.',
      onEdit: _showEditPaceZonesDialog,
      accent: const Color(0xFF2563EB),
      icon: Icons.speed_rounded,
      child: ZoneVisualizer(
        type: 'pace',
        embedded: true,
        zoneDistributions: _paceDistributions,
        userZoneConfig: zoneConfig,
        headerMetrics: [
          ZoneHeaderMetric(label: 'RUNS', value: '$_runningSessionCount'),
          ZoneHeaderMetric(
            label: 'DISTANCE',
            value: UnitPreferencesService.instance.formatDistance(
              _runningDistanceKm,
              decimals: 0,
            ),
          ),
          ZoneHeaderMetric(label: 'BEST PACE', value: _bestPaceLabelValue),
        ],
      ),
    );
  }

  Widget _buildPowerZonesCard({required bool isCycling}) {
    final zoneConfig = widget.profile.zoneConfig;
    final powerDistributions = isCycling
        ? _bikePowerDistributions
        : _runPowerDistributions;
    final sessionCount = isCycling
        ? _bikePowerSessionCount
        : _runPowerSessionCount;
    final avgPowerLabel = isCycling ? _bikeAvgPowerLabel : _runAvgPowerLabel;
    final maxPowerLabel = isCycling ? _bikeMaxPowerLabel : _runMaxPowerLabel;

    return _buildZoneCardShell(
      title: '${isCycling ? 'Cycling' : 'Running'} Power Zones',
      subtitle:
          'Your power zone settings now drive how supported activities are grouped.',
      onEdit: () => _showEditPowerZonesDialog(isCycling: isCycling),
      accent: isCycling ? const Color(0xFF7C3AED) : const Color(0xFFF97316),
      icon: isCycling ? Icons.directions_bike_rounded : Icons.bolt_rounded,
      child: ZoneVisualizer(
        type: 'power',
        embedded: true,
        zoneDistributions: powerDistributions,
        userZoneConfig: zoneConfig,
        isCyclingPower: isCycling,
        headerMetrics: [
          ZoneHeaderMetric(label: 'SESSIONS', value: '$sessionCount'),
          ZoneHeaderMetric(label: 'AVG POWER', value: avgPowerLabel),
          ZoneHeaderMetric(label: 'MAX POWER', value: maxPowerLabel),
        ],
      ),
    );
  }

  Widget _buildVo2MaxCard() {
    return ValueListenableBuilder<Vo2TrendRange>(
      valueListenable: _selectedVo2Range,
      builder: (context, selectedRange, _) {
        final summary = _vo2Cache[selectedRange];
        if (summary == null) {
          _ensureVo2SummaryLoaded(selectedRange);
        }
        final resolvedSummary =
            summary ??
            Vo2TrendSummary(
              range: selectedRange,
              totalActivities: widget.sessions,
              filteredActivities: const [],
              usedActivities: const [],
              points: const [],
              currentVo2max: null,
              delta: null,
              bestVo2max: null,
              lastEstimateDate: null,
            );

        return _buildVo2CardWithSummary(selectedRange, resolvedSummary);
      },
    );
  }

  Widget _buildVo2CardWithSummary(
    Vo2TrendRange selectedRange,
    Vo2TrendSummary summary,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF14B8A6).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF14B8A6).withValues(alpha: 0.22),
                    width: 0.8,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: Color(0xFF0D9488),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VO2 Max Estimate'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'The same improved engine as in activities, but reading your full profile history.'
                          .tr(),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Vo2TrendRange.values.map((range) {
                final selected = range == selectedRange;
                return CyraFocusableTap(
                  selected: selected,
                  checked: selected,
                  inMutuallyExclusiveGroup: true,
                  useMaterialInk: true,
                  enforceMinTargetSize: false,
                  onTap: () => _selectedVo2Range.value = range,
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.accessibleBlue
                          : const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? AppTheme.accessibleBlue
                            : Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      range.label,
                      style: TextStyle(
                        color: selected
                            ? Colors.white
                            : const Color(0xFF6C6C70),
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          if (!summary.hasData)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.05),
                  width: 0.8,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Color(0xFF6C6C70),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Not enough quality running data yet. VO2max is now estimated mainly from your strongest usable efforts, so easy recovery runs should not drag the value down as much.'
                          .tr(),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _buildVo2MetricTile(
                    'Current',
                    summary.currentVo2max!.toStringAsFixed(1),
                    'ml/kg/min',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildVo2MetricTile(
                    'Trend',
                    _formatVo2Delta(summary.delta),
                    'vs start',
                    positive: (summary.delta ?? 0) >= 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildVo2SubMetric(
                    'Used runs',
                    '${summary.usedActivities.length}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildVo2SubMetric(
                    'Best',
                    summary.bestVo2max?.toStringAsFixed(1) ?? '--',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildVo2SubMetric(
                    'Updated',
                    summary.lastEstimateDate != null
                        ? DateFormat('d MMM').format(summary.lastEstimateDate!)
                        : '--',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.05),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tap the chart to inspect each point.'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 180,
                    child: ProfileVo2TrendChart(
                      points: summary.points,
                      lineColor: const Color(0xFF0D9488),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '{count} quality runs contributed to this estimate in {range}. The model now leans on your best recent valid efforts, so rebuilding fitness after a break should look more like a controlled rise instead of being flattened by easy days.'
                  .trWith({
                    'count': summary.usedActivities.length,
                    'range': summary.range.description.toLowerCase(),
                  }, context),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVo2MetricTile(
    String label,
    String value,
    String suffix, {
    bool positive = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.tr(context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              value,
              style: TextStyle(
                color: positive
                    ? const Color(0xFF1C1C1E)
                    : const Color(0xFFFF3B30),
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            suffix.tr(context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildVo2SubMetric(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.tr(context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildZoneCardShell({
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required VoidCallback onEdit,
    required Widget child,
  }) {
    final isAutoCalibrate = widget.profile.zoneConfig.autoCalibrate;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.22),
                    width: 0.8,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isAutoCalibrate
                            ? const Color(0xFF34C759).withValues(alpha: 0.12)
                            : accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isAutoCalibrate
                            ? 'Auto-Adaptive: Active'.tr(context)
                            : 'Activity-linked'.tr(context),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.resolveLightStatusTone(
                            isAutoCalibrate ? const Color(0xFF34C759) : accent,
                            surface: AppTheme.shellSurface,
                            tintAlpha: 0.12,
                          ),
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title.tr(context),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1C1C1E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle.tr(context),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF6C6C70),
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Edit zones',
                excludeFromSemantics: true,
                child: CyraFocusableTap(
                  semanticLabel: 'Edit zones',
                  excludeSemantics: true,
                  useMaterialInk: true,
                  onTap: onEdit,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.tune_rounded,
                      color: Color(0xFF1C1C1E),
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildInlineActionRow({
    required String label,
    required VoidCallback onTap,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(
          Icons.tune_rounded,
          size: 16,
          color: AppTheme.accessibleBlue,
        ),
        label: Text(
          label.tr(context),
          style: const TextStyle(
            color: AppTheme.accessibleBlue,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  String _formatPace(double secondsPerKm) => _formatZonePace(
    secondsPerKm,
    isImperial: UnitPreferencesService.instance.isImperial,
  );

  String _formatVo2Delta(double? delta) {
    if (delta == null) return '--';
    final sign = delta >= 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(1)}';
  }

  void _showEditHRDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => _EditHeartRateDialog(
        initialMaxHeartRate: widget.profile.zoneConfig.maxHeartRate,
        initialRestingHeartRate: widget.profile.zoneConfig.restingHeartRate,
        onSave: (maxHR, restHR) async {
          final newConfig = widget.profile.zoneConfig.copyWith(
            maxHeartRate: maxHR,
            restingHeartRate: restHR,
          );
          await _profileService.saveProfile(
            widget.profile.copyWith(zoneConfig: newConfig),
          );
          widget.onReloadProfile();
        },
      ),
    );
  }

  void _openZoneCalibrationScreen() {
    Navigator.of(context).push(
      cyraPageRoute(
        routeName: '/zone_calibration_screen',
        title: 'Zone Calibration',
        builder: (context) => ZoneCalibrationScreen(
          profile: widget.profile,
          sessions: widget.sessions,
          onSave: (newConfig) async {
            final updated = widget.profile.copyWith(zoneConfig: newConfig);
            await _profileService.saveProfile(updated);
            widget.onReloadProfile();
          },
        ),
      ),
    );
  }

  void _showEditPaceZonesDialog() {
    final paceZones = List<PaceZone>.from(widget.profile.zoneConfig.paceZones);

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Edit Pace Zones'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          margin: const EdgeInsets.only(top: 40),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: AccessibleDraggableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (sheetContext, scrollController) => Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Edit Pace Zones'.tr(sheetContext),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () async {
                          final newConfig = widget.profile.zoneConfig.copyWith(
                            paceZones: paceZones,
                          );
                          await _profileService.saveProfile(
                            widget.profile.copyWith(zoneConfig: newConfig),
                          );
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                          widget.onReloadProfile();
                        },
                        child: Text('Save'.tr(sheetContext)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: paceZones.length,
                    itemBuilder: (sheetContext, index) {
                      final zone = paceZones[index];
                      return _buildEditPaceZoneRow(zone, (updated) {
                        setSheetState(() {
                          paceZones[index] = updated;
                        });
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditPaceZoneRow(PaceZone zone, Function(PaceZone) onUpdate) {
    final rowSurface = Color.alphaBlend(
      zone.color.withValues(alpha: 0.1),
      AppTheme.shellSurface,
    );
    final labelColor = AppTheme.ensureContrast(
      AppTheme.shellMuted,
      rowSurface,
      minRatio: 4.5,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: zone.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: zone.color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: zone.color,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    'Z${zone.zone}',
                    style: TextStyle(
                      color: AppTheme.onSurfaceForBackground(
                        zone.color,
                        minRatio: 4.5,
                      ),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  zone.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Min (faster)'.tr(context),
                      style: TextStyle(fontSize: 11, color: labelColor),
                    ),
                    const SizedBox(height: 4),
                    _buildPaceInput(
                      zone.minPace,
                      (value) => onUpdate(zone.copyWith(minPace: value)),
                      label: 'Min (faster)'.tr(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Max (slower)'.tr(context),
                      style: TextStyle(fontSize: 11, color: labelColor),
                    ),
                    const SizedBox(height: 4),
                    _buildPaceInput(
                      zone.maxPace,
                      (value) => onUpdate(zone.copyWith(maxPace: value)),
                      label: 'Max (slower)'.tr(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaceInput(
    double paceSeconds,
    Function(double) onUpdate, {
    String? label,
  }) {
    final resolvedLabel = label ?? 'Pace'.tr(context);
    final canDecrease = paceSeconds > 60;
    final canIncrease = paceSeconds < 600;
    return AccessibleStepperScope(
      label: resolvedLabel,
      valueText: _formatPace(paceSeconds),
      decreasedValueText: canDecrease ? _formatPace(paceSeconds - 5) : null,
      increasedValueText: canIncrease ? _formatPace(paceSeconds + 5) : null,
      announceOnChange: false,
      onDecrease: canDecrease
          ? () {
              final next = paceSeconds - 5;
              onUpdate(next);
              AccessibilityAnnouncer.announce(
                context,
                '$resolvedLabel: ${_formatPace(next)}',
              );
            }
          : null,
      onIncrease: canIncrease
          ? () {
              final next = paceSeconds + 5;
              onUpdate(next);
              AccessibilityAnnouncer.announce(
                context,
                '$resolvedLabel: ${_formatPace(next)}',
              );
            }
          : null,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Decrease {label}'.trWith({'label': resolvedLabel}),
            icon: const Icon(Icons.remove, size: 18),
            onPressed: canDecrease
                ? () {
                    final next = paceSeconds - 5;
                    onUpdate(next);
                    AccessibilityAnnouncer.announce(
                      context,
                      '$resolvedLabel: ${_formatPace(next)}',
                    );
                  }
                : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Expanded(
            child: _PaceZoneTextField(
              formattedPace: _formatPace(paceSeconds),
              label: resolvedLabel,
              onValidPaceSeconds: (totalSecs) => onUpdate(totalSecs.toDouble()),
            ),
          ),
          IconButton(
            tooltip: 'Increase {label}'.trWith({'label': resolvedLabel}),
            icon: const Icon(Icons.add, size: 18),
            onPressed: canIncrease
                ? () {
                    final next = paceSeconds + 5;
                    onUpdate(next);
                    AccessibilityAnnouncer.announce(
                      context,
                      '$resolvedLabel: ${_formatPace(next)}',
                    );
                  }
                : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  void _showEditPowerZonesDialog({required bool isCycling}) {
    final zoneConfig = widget.profile.zoneConfig;
    List<PowerZone> powerZones = List<PowerZone>.from(
      isCycling ? zoneConfig.cyclingPowerZones : zoneConfig.runningPowerZones,
    );
    int ftp = isCycling ? 250 : 300;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Edit power zones'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          margin: const EdgeInsets.only(top: 40),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: AccessibleDraggableSheet(
            initialChildSize: 0.8,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (sheetContext, scrollController) => Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Edit ${isCycling ? 'Cycling' : 'Running'} Power'.tr(
                            sheetContext,
                          ),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () async {
                          final newConfig = isCycling
                              ? widget.profile.zoneConfig.copyWith(
                                  cyclingPowerZones: powerZones,
                                )
                              : widget.profile.zoneConfig.copyWith(
                                  runningPowerZones: powerZones,
                                );
                          await _profileService.saveProfile(
                            widget.profile.copyWith(zoneConfig: newConfig),
                          );
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                            widget.onReloadProfile();
                          }
                        },
                        child: Text(
                          'Save'.tr(sheetContext),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.blue.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isCycling
                                    ? 'Functional Threshold Power (FTP)'.tr(
                                        sheetContext,
                                      )
                                    : 'Critical Power (CP)'.tr(sheetContext),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.accessibleBlue,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 110,
                                    child: _PositiveIntZoneTextField(
                                      value: ftp,
                                      label: 'Critical Power (CP)'.tr(
                                        sheetContext,
                                      ),
                                      suffixText: 'W',
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 8,
                                            horizontal: 12,
                                          ),
                                      borderRadius: 8,
                                      textStyle: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                      onValidValue: (val) => ftp = val,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Enter your result to auto-calculate Scientific 5-Zones.'
                                          .tr(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.ensureContrast(
                                          AppTheme.shellMuted,
                                          Color.alphaBlend(
                                            Colors.blue.withValues(alpha: 0.05),
                                            AppTheme.shellSurface,
                                          ),
                                          minRatio: 4.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () {
                            setSheetState(() {
                              powerZones = isCycling
                                  ? UserZoneConfig.calculateCyclingPowerZones(
                                      ftp,
                                    )
                                  : UserZoneConfig.calculateRunningPowerZones(
                                      ftp,
                                    );
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: AppTheme.onSurfaceForBackground(
                              Colors.blue,
                            ),
                            iconColor: AppTheme.onSurfaceForBackground(
                              Colors.blue,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ).withDualContrastFocus(),
                          child: Text(
                            'Calculate'.tr(sheetContext),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: powerZones.length,
                    itemBuilder: (sheetContext, index) {
                      final zone = powerZones[index];
                      final rowSurface = Color.alphaBlend(
                        zone.color.withValues(alpha: 0.1),
                        AppTheme.shellSurface,
                      );
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: zone.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: zone.color.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              zone.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _buildZoneValueEdit(
                                  "Min W",
                                  zone.minWatts,
                                  (val) => setSheetState(
                                    () => powerZones[index] = zone.copyWith(
                                      minWatts: val,
                                    ),
                                  ),
                                  surfaceColor: rowSurface,
                                ),
                                const SizedBox(width: 16),
                                _buildZoneValueEdit(
                                  "Max W",
                                  zone.maxWatts,
                                  (val) => setSheetState(
                                    () => powerZones[index] = zone.copyWith(
                                      maxWatts: val,
                                    ),
                                  ),
                                  surfaceColor: rowSurface,
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildZoneValueEdit(
    String label,
    int value,
    Function(int) onUpdate, {
    Color surfaceColor = AppTheme.shellSurface,
  }) {
    final resolvedLabel = label.tr(context);
    final labelColor = AppTheme.ensureContrast(
      AppTheme.shellMuted,
      surfaceColor,
      minRatio: 4.5,
    );
    return Expanded(
      child: AccessibleStepperScope(
        label: resolvedLabel,
        valueText: '$value',
        decreasedValueText: '${value - 5}',
        increasedValueText: '${value + 5}',
        announceOnChange: false,
        onDecrease: () {
          final next = value - 5;
          onUpdate(next);
          AccessibilityAnnouncer.announce(context, '$resolvedLabel: $next');
        },
        onIncrease: () {
          final next = value + 5;
          onUpdate(next);
          AccessibilityAnnouncer.announce(context, '$resolvedLabel: $next');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              resolvedLabel,
              style: TextStyle(fontSize: 11, color: labelColor),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                IconButton(
                  tooltip: 'Decrease {label}'.trWith({'label': resolvedLabel}),
                  onPressed: () {
                    final next = value - 5;
                    onUpdate(next);
                    AccessibilityAnnouncer.announce(
                      context,
                      '$resolvedLabel: $next',
                    );
                  },
                  icon: const Icon(Icons.remove, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
                Expanded(
                  child: _PositiveIntZoneTextField(
                    value: value,
                    label: resolvedLabel,
                    onValidValue: onUpdate,
                  ),
                ),
                IconButton(
                  tooltip: 'Increase {label}'.trWith({'label': resolvedLabel}),
                  onPressed: () {
                    final next = value + 5;
                    onUpdate(next);
                    AccessibilityAnnouncer.announce(
                      context,
                      '$resolvedLabel: $next',
                    );
                  },
                  icon: const Icon(Icons.add, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isActivityDataLoading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.favorite_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Training zones'.tr(context),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Recent activity data is loading...'.tr(context),
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 18,
                height: 18,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        _buildHRZonesCard(),
        const SizedBox(height: 16),
        _buildPaceZonesCard(),
        const SizedBox(height: 16),
        _buildPowerZonesCard(isCycling: false),
        const SizedBox(height: 16),
        _buildPowerZonesCard(isCycling: true),
        const SizedBox(height: 16),
        _buildVo2MaxCard(),
      ],
    );
  }
}

class _EditHeartRateDialog extends StatefulWidget {
  const _EditHeartRateDialog({
    required this.initialMaxHeartRate,
    required this.initialRestingHeartRate,
    required this.onSave,
  });

  final int initialMaxHeartRate;
  final int initialRestingHeartRate;
  final Future<void> Function(int maxHR, int restHR) onSave;

  @override
  State<_EditHeartRateDialog> createState() => _EditHeartRateDialogState();
}

class _EditHeartRateDialogState extends State<_EditHeartRateDialog> {
  late final TextEditingController _maxHRController;
  late final TextEditingController _restHRController;
  late final FocusNode _maxHRFocus;
  late final FocusNode _restHRFocus;
  String? _maxHRError;
  String? _restHRError;

  @override
  void initState() {
    super.initState();
    _maxHRController = TextEditingController(
      text: widget.initialMaxHeartRate.toString(),
    );
    _restHRController = TextEditingController(
      text: widget.initialRestingHeartRate.toString(),
    );
    _maxHRFocus = FocusNode();
    _restHRFocus = FocusNode();
  }

  @override
  void dispose() {
    _maxHRController.dispose();
    _restHRController.dispose();
    _maxHRFocus.dispose();
    _restHRFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text('Edit Heart Rate Settings'.tr(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('max_hr_input'),
            controller: _maxHRController,
            focusNode: _maxHRFocus,
            decoration: InputDecoration(
              labelText: 'Max HR (bpm)'.tr(context),
              border: const OutlineInputBorder(),
              hintText: 'e.g., 190'.tr(context),
              errorText: _maxHRError,
              errorMaxLines: 2,
            ),
            keyboardType: TextInputType.number,
            autofocus: true,
            onChanged: (_) {
              if (_maxHRError != null) {
                setState(() => _maxHRError = null);
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('rest_hr_input'),
            controller: _restHRController,
            focusNode: _restHRFocus,
            decoration: InputDecoration(
              labelText: 'Resting HR (bpm)'.tr(context),
              border: const OutlineInputBorder(),
              hintText: 'e.g., 60'.tr(context),
              errorText: _restHRError,
              errorMaxLines: 2,
            ),
            keyboardType: TextInputType.number,
            onChanged: (_) {
              if (_restHRError != null) {
                setState(() => _restHRError = null);
              }
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.'
                .tr(context),
            style: const TextStyle(fontSize: 12, color: AppTheme.shellMuted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'.tr(context)),
        ),
        ElevatedButton(
          onPressed: () async {
            final maxHR = int.tryParse(_maxHRController.text.trim());
            final restHR = int.tryParse(_restHRController.text.trim());
            String? nextMaxErr;
            String? nextRestErr;
            if (maxHR == null || maxHR <= 100 || maxHR >= 250) {
              nextMaxErr = 'Enter a whole number between 101 and 249 bpm.'.tr(
                context,
              );
            }
            if (restHR == null || restHR <= 30 || restHR >= 120) {
              nextRestErr = 'Enter a whole number between 31 and 119 bpm.'.tr(
                context,
              );
            } else if (maxHR != null && nextMaxErr == null && restHR >= maxHR) {
              nextRestErr = 'Resting HR must be lower than Max HR.'.tr(context);
            }
            if (nextMaxErr != null || nextRestErr != null) {
              setState(() {
                _maxHRError = nextMaxErr;
                _restHRError = nextRestErr;
              });
              if (nextMaxErr != null) {
                _maxHRFocus.requestFocus();
              } else {
                _restHRFocus.requestFocus();
              }
              return;
            }
            await widget.onSave(maxHR!, restHR!);
            if (context.mounted) {
              Navigator.pop(context);
            }
          },
          child: Text('Save'.tr(context)),
        ),
      ],
    );
  }
}

class _PaceZoneTextField extends StatefulWidget {
  const _PaceZoneTextField({
    required this.formattedPace,
    required this.label,
    required this.onValidPaceSeconds,
  });

  final String formattedPace;
  final String label;
  final ValueChanged<int> onValidPaceSeconds;

  @override
  State<_PaceZoneTextField> createState() => _PaceZoneTextFieldState();
}

class _PaceZoneTextFieldState extends State<_PaceZoneTextField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.formattedPace);
  }

  @override
  void didUpdateWidget(covariant _PaceZoneTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.formattedPace != widget.formattedPace &&
        !_focusNode.hasFocus) {
      _controller.text = widget.formattedPace;
      _errorText = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.datetime,
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: _errorText,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      ),
      onChanged: (value) {
        final err = NumericFormValidators.paceMmSs(value, context: context);
        if (err != null) {
          setState(() => _errorText = err);
          return;
        }
        final secs = NumericFormValidators.parsePaceSeconds(value)!;
        if (_errorText != null) setState(() => _errorText = null);
        widget.onValidPaceSeconds(secs);
      },
      onEditingComplete: () {
        final err = NumericFormValidators.paceMmSs(
          _controller.text,
          context: context,
        );
        if (err != null) {
          setState(() => _errorText = err);
          NumericFormValidators.reportError(
            context,
            err,
            focusNode: _focusNode,
          );
        }
      },
    );
  }
}

class _PositiveIntZoneTextField extends StatefulWidget {
  const _PositiveIntZoneTextField({
    required this.value,
    required this.label,
    required this.onValidValue,
    this.suffixText,
    this.contentPadding = const EdgeInsets.all(8),
    this.borderRadius = 6,
    this.textStyle,
  });

  final int value;
  final String label;
  final ValueChanged<int> onValidValue;
  final String? suffixText;
  final EdgeInsetsGeometry contentPadding;
  final double borderRadius;
  final TextStyle? textStyle;

  @override
  State<_PositiveIntZoneTextField> createState() =>
      _PositiveIntZoneTextFieldState();
}

class _PositiveIntZoneTextFieldState extends State<_PositiveIntZoneTextField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
  }

  @override
  void didUpdateWidget(covariant _PositiveIntZoneTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_focusNode.hasFocus) {
      _controller.text = '${widget.value}';
      _errorText = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      style: widget.textStyle,
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: _errorText,
        suffixText: widget.suffixText,
        isDense: true,
        contentPadding: widget.contentPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      ),
      onChanged: (v) {
        final err = NumericFormValidators.boundedInt(
          v,
          fieldLabel: widget.label,
          min: 1,
          max: 2500,
          unit: widget.suffixText,
          context: context,
        );
        if (err != null) {
          setState(() => _errorText = err);
          return;
        }
        if (_errorText != null) setState(() => _errorText = null);
        widget.onValidValue(NumericFormValidators.parseInt(v)!);
      },
      onEditingComplete: () {
        final err = NumericFormValidators.boundedInt(
          _controller.text,
          fieldLabel: widget.label,
          min: 1,
          max: 2500,
          unit: widget.suffixText,
          context: context,
        );
        if (err != null) {
          setState(() => _errorText = err);
          NumericFormValidators.reportError(
            context,
            err,
            focusNode: _focusNode,
          );
        }
      },
    );
  }
}
