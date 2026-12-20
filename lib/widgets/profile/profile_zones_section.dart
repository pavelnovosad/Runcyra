import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../models/zone_data.dart';
import '../../models/training_session.dart';
import '../../services/training/zone_calculation_service.dart';
import '../../services/training/vo2max_estimation_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/zone_visualizer.dart';
import '../../widgets/profile_vo2_trend_chart.dart';
import '../../screens/training/zone_calibration_screen.dart';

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
  final ZoneCalculationService _zoneService = ZoneCalculationService();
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
    if (!widget.isActivityDataLoading) {
      _recomputeZoneCaches();
      _ensureVo2SummaryLoaded(_selectedVo2Range.value);
    }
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

  void _recomputeZoneCaches() {
    final zoneConfig = widget.profile.zoneConfig;
    _hrDistributions = _aggregateHeartRateDistributions(zoneConfig);
    _hrTrackedHours = _trackedHours(
      widget.sessions
          .where((session) => session.averageHeartRate != null)
          .toList(growable: false),
    );

    _paceDistributions = _aggregateRunningPaceDistributions(zoneConfig);
    final runningSessions = widget.sessions
        .where((session) => session.activityType.isRunningLike)
        .toList(growable: false);
    _runningSessionCount = runningSessions.length;
    _runningDistanceKm = runningSessions.fold<double>(
      0,
      (sum, item) => sum + item.distance,
    );
    _bestPaceLabelValue = _bestPaceLabel(runningSessions);

    _runPowerDistributions = _aggregatePowerDistributions(
      zoneConfig,
      isCycling: false,
    );
    final runPowerSessions = widget.sessions
        .where(
          (session) =>
              session.activityType.isRunningLike &&
              (session.powerBySecond?.isNotEmpty == true ||
                  session.avgPower != null),
        )
        .toList(growable: false);
    _runPowerSessionCount = runPowerSessions.length;
    _runAvgPowerLabel = _averagePowerLabel(runPowerSessions);
    _runMaxPowerLabel = _maxPowerLabel(runPowerSessions);

    _bikePowerDistributions = _aggregatePowerDistributions(
      zoneConfig,
      isCycling: true,
    );
    final bikePowerSessions = widget.sessions
        .where(
          (session) =>
              session.activityType.isCyclingLike &&
              (session.powerBySecond?.isNotEmpty == true ||
                  session.avgPower != null),
        )
        .toList(growable: false);
    _bikePowerSessionCount = bikePowerSessions.length;
    _bikeAvgPowerLabel = _averagePowerLabel(bikePowerSessions);
    _bikeMaxPowerLabel = _maxPowerLabel(bikePowerSessions);

    final nextSig = _computeSessionsSignature(widget.sessions, widget.profile);
    if (nextSig != _lastVo2Signature) {
      _lastVo2Signature = nextSig;
      _vo2Cache.clear();
      _vo2EvalToken++;
    }
    _hasComputedZones = true;
    _ensureVo2SummaryLoaded(_selectedVo2Range.value);
  }

  @override
  void dispose() {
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
            value: '${_runningDistanceKm.toStringAsFixed(0)} km',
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: Vo2TrendRange.values.map((range) {
              final selected = range == selectedRange;
              return InkWell(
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
                        ? const Color(0xFF007AFF)
                        : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF007AFF)
                          : Colors.black.withValues(alpha: 0.06),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    range.label,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF6C6C70),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }).toList(),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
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
                          color: isAutoCalibrate
                              ? const Color(0xFF34C759)
                              : accent,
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
              Material(
                color: Colors.transparent,
                child: InkWell(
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
          color: Color(0xFF007AFF),
        ),
        label: Text(
          label.tr(context),
          style: const TextStyle(
            color: Color(0xFF007AFF),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  List<ZoneDistribution> _aggregateHeartRateDistributions(
    UserZoneConfig zoneConfig,
  ) {
    final totals = _emptyZoneTotals();
    var totalSeconds = 0;

    for (final session in widget.sessions) {
      final stream = session.heartRateBySecond;
      if (stream != null && stream.isNotEmpty) {
        for (final hr in stream) {
          final zone = _zoneService.getZoneForHR(hr.round(), zoneConfig);
          totals[zone] = totals[zone]! + const Duration(seconds: 1);
          totalSeconds++;
        }
        continue;
      }

      if (session.averageHeartRate != null &&
          session.movingTime.inSeconds > 0) {
        final zone = _zoneService.getZoneForHR(
          session.averageHeartRate!.round(),
          zoneConfig,
        );
        totals[zone] = totals[zone]! + session.movingTime;
        totalSeconds += session.movingTime.inSeconds;
      }
    }

    return _buildHrZoneDistributions(totals, totalSeconds, zoneConfig.hrZones);
  }

  List<ZoneDistribution> _aggregateRunningPaceDistributions(
    UserZoneConfig zoneConfig,
  ) {
    final totals = _emptyZoneTotals();
    var totalSeconds = 0;

    for (final session in widget.sessions.where(
      (session) => session.activityType.isRunningLike,
    )) {
      final stream = session.paceBySecond;
      if (stream != null && stream.isNotEmpty) {
        for (final pace in stream.where((value) => value > 0 && value < 3600)) {
          final zone = _zoneService.getZoneForPace(pace, zoneConfig);
          totals[zone] = totals[zone]! + const Duration(seconds: 1);
          totalSeconds++;
        }
        continue;
      }

      if (session.averagePace != null && session.movingTime.inSeconds > 0) {
        final zone = _zoneService.getZoneForPace(
          session.averagePace!,
          zoneConfig,
        );
        totals[zone] = totals[zone]! + session.movingTime;
        totalSeconds += session.movingTime.inSeconds;
      }
    }

    return _buildPaceZoneDistributions(
      totals,
      totalSeconds,
      zoneConfig.paceZones,
    );
  }

  List<ZoneDistribution> _aggregatePowerDistributions(
    UserZoneConfig zoneConfig, {
    required bool isCycling,
  }) {
    final zones = isCycling
        ? zoneConfig.cyclingPowerZones
        : zoneConfig.runningPowerZones;
    final totals = {for (final zone in zones) zone.zone: Duration.zero};
    var totalSeconds = 0;

    for (final session in widget.sessions.where((session) {
      return isCycling
          ? session.activityType.isCyclingLike
          : session.activityType.isRunningLike;
    })) {
      final stream = session.powerBySecond;
      if (stream != null && stream.isNotEmpty) {
        for (final power in stream.where((value) => value >= 0)) {
          final zone = _zoneService.getZoneForPower(
            power,
            zoneConfig,
            isCycling: isCycling,
          );
          totals[zone] =
              (totals[zone] ?? Duration.zero) + const Duration(seconds: 1);
          totalSeconds++;
        }
        continue;
      }

      if (session.avgPower != null && session.movingTime.inSeconds > 0) {
        final zone = _zoneService.getZoneForPower(
          session.avgPower!.toDouble(),
          zoneConfig,
          isCycling: isCycling,
        );
        totals[zone] = (totals[zone] ?? Duration.zero) + session.movingTime;
        totalSeconds += session.movingTime.inSeconds;
      }
    }

    return _buildPowerZoneDistributions(totals, totalSeconds, zones);
  }

  Map<int, Duration> _emptyZoneTotals() => <int, Duration>{
    1: Duration.zero,
    2: Duration.zero,
    3: Duration.zero,
    4: Duration.zero,
    5: Duration.zero,
  };

  List<ZoneDistribution> _buildHrZoneDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
    List<HRZone> zones,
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
            rangeLabel: '${zone.minBpm}-${zone.maxBpm} bpm',
          );
        })
        .whereType<ZoneDistribution>()
        .toList();
  }

  List<ZoneDistribution> _buildPaceZoneDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
    List<PaceZone> zones,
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
            rangeLabel: _formatPaceRange(zone.minPace, zone.maxPace),
          );
        })
        .whereType<ZoneDistribution>()
        .toList();
  }

  List<ZoneDistribution> _buildPowerZoneDistributions(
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

  double _trackedHours(List<TrainingSession> sessions) {
    final seconds = sessions.fold<int>(
      0,
      (sum, session) => sum + session.movingTime.inSeconds,
    );
    return seconds / 3600;
  }

  String _bestPaceLabel(List<TrainingSession> sessions) {
    final bestPaces = sessions
        .map((session) => session.bestPace)
        .whereType<double>()
        .toList();
    if (bestPaces.isEmpty) return '--';
    return _formatPace(bestPaces.reduce(math.min));
  }

  String _averagePowerLabel(List<TrainingSession> sessions) {
    final powers = sessions
        .map((session) => session.avgPower)
        .whereType<int>()
        .toList();
    if (powers.isEmpty) return '--';
    final avg = powers.reduce((a, b) => a + b) / powers.length;
    return '${avg.round()} W';
  }

  String _maxPowerLabel(List<TrainingSession> sessions) {
    final powers = sessions
        .map((session) => session.maxPower ?? session.avgPower)
        .whereType<int>()
        .toList();
    if (powers.isEmpty) return '--';
    return '${powers.reduce(math.max)} W';
  }

  String _formatPaceRange(double minPace, double maxPace) {
    return '${_formatPace(minPace)} - ${_formatPace(maxPace)} /km';
  }

  String _formatPace(double secondsPerKm) {
    final mins = (secondsPerKm / 60).floor();
    final secs = (secondsPerKm % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String _formatVo2Delta(double? delta) {
    if (delta == null) return '--';
    final sign = delta >= 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(1)}';
  }

  void _showEditHRDialog() {
    final maxHRController = TextEditingController(
      text: (widget.profile.zoneConfig.maxHeartRate).toString(),
    );
    final restHRController = TextEditingController(
      text: (widget.profile.zoneConfig.restingHeartRate).toString(),
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Edit Heart Rate Settings'.tr(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('max_hr_input'),
              controller: maxHRController,
              decoration: InputDecoration(
                labelText: 'Max HR (bpm)'.tr(context),
                border: const OutlineInputBorder(),
                hintText: 'e.g., 190'.tr(context),
              ),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('rest_hr_input'),
              controller: restHRController,
              decoration: InputDecoration(
                labelText: 'Resting HR (bpm)'.tr(context),
                border: const OutlineInputBorder(),
                hintText: 'e.g., 60'.tr(context),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            Text(
              'Formula: Max HR = 220 - Age is just an estimate. For accurate zones, do a max HR test.'
                  .tr(),
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel'.tr(context)),
          ),
          ElevatedButton(
            onPressed: () async {
              final maxHR = int.tryParse(maxHRController.text);
              final restHR = int.tryParse(restHRController.text);
              if (maxHR != null &&
                  restHR != null &&
                  maxHR > 100 &&
                  maxHR < 250 &&
                  restHR > 30 &&
                  restHR < 120 &&
                  restHR < maxHR) {
                final newConfig = widget.profile.zoneConfig.copyWith(
                  maxHeartRate: maxHR,
                  restingHeartRate: restHR,
                );
                await _profileService.saveProfile(
                  widget.profile.copyWith(zoneConfig: newConfig),
                );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                widget.onReloadProfile();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Invalid values entered. Please check that Max HR and Resting HR are in standard ranges.'
                          .tr(),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: Text('Save'.tr(context)),
          ),
        ],
      ),
    );
  }

  void _openZoneCalibrationScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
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

    showModalBottomSheet(
      context: context,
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
          child: DraggableScrollableSheet(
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
                      Text(
                        'Edit Pace Zones'.tr(sheetContext),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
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
                    'Z${zone.zone}'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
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
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 4),
                    _buildPaceInput(
                      zone.minPace,
                      (value) => onUpdate(zone.copyWith(minPace: value)),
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
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 4),
                    _buildPaceInput(
                      zone.maxPace,
                      (value) => onUpdate(zone.copyWith(maxPace: value)),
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

  Widget _buildPaceInput(double paceSeconds, Function(double) onUpdate) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Remove'.tr(),
          icon: const Icon(Icons.remove, size: 18),
          onPressed: () {
            if (paceSeconds > 60) {
              onUpdate(paceSeconds - 5);
            }
          },
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        Expanded(
          child: TextField(
            controller: TextEditingController(text: _formatPace(paceSeconds)),
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onChanged: (value) {
              final parts = value.split(':'.tr());
              if (parts.length == 2) {
                final mins = int.tryParse(parts[0]);
                final secs = int.tryParse(parts[1]);
                if (mins != null && secs != null) {
                  final totalSecs = mins * 60 + secs;
                  if (totalSecs >= 60 && totalSecs <= 600) {
                    onUpdate(totalSecs.toDouble());
                  }
                }
              }
            },
          ),
        ),
        IconButton(
          tooltip: 'Add'.tr(),
          icon: const Icon(Icons.add, size: 18),
          onPressed: () {
            if (paceSeconds < 600) {
              onUpdate(paceSeconds + 5);
            }
          },
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  void _showEditPowerZonesDialog({required bool isCycling}) {
    final zoneConfig = widget.profile.zoneConfig;
    List<PowerZone> powerZones = List<PowerZone>.from(
      isCycling ? zoneConfig.cyclingPowerZones : zoneConfig.runningPowerZones,
    );
    int ftp = isCycling ? 250 : 300;

    showModalBottomSheet(
      context: context,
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
          child: DraggableScrollableSheet(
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
                      Text(
                        'Edit ${isCycling ? 'Cycling' : 'Running'} Power'.tr(
                          sheetContext,
                        ),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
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
                                  color: Colors.blue,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 80,
                                    child: TextField(
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                      decoration: InputDecoration(
                                        suffixText: 'W',
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 8,
                                              horizontal: 12,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                      onChanged: (v) =>
                                          ftp = int.tryParse(v) ?? ftp,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Enter your result to auto-calculate Scientific 5-Zones.'
                                          .tr(),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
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
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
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

  Widget _buildZoneValueEdit(String label, int value, Function(int) onUpdate) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.tr(context),
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                tooltip: 'Remove'.tr(),
                onPressed: () => onUpdate(value - 5),
                icon: const Icon(Icons.remove, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              Expanded(
                child: TextField(
                  controller: TextEditingController(text: '$value'),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.all(8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  onChanged: (v) => onUpdate(int.tryParse(v) ?? value),
                ),
              ),
              IconButton(
                tooltip: 'Add'.tr(),
                onPressed: () => onUpdate(value + 5),
                icon: const Icon(Icons.add, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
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
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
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
