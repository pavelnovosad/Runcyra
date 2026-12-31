import 'package:flutter/material.dart' hide Split;
import 'package:flutter/semantics.dart';
import '../../models/split_data.dart';
import '../../models/training_session.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../cyra/cyra_focusable_tap.dart';

enum _AnalysisMetric { pace, heartRate, speed, elevation, power }

/// Combined Strava-like workout analysis and splits widget.
///
/// Shows a richer summary, interactive split metric switching, and
/// tap-to-focus split details in one place.
class WorkoutAnalysisWidget extends StatefulWidget {
  final TrainingSession session;

  const WorkoutAnalysisWidget({super.key, required this.session});

  @override
  State<WorkoutAnalysisWidget> createState() => _WorkoutAnalysisWidgetState();
}

class _WorkoutAnalysisWidgetState extends State<WorkoutAnalysisWidget> {
  _AnalysisMetric? _selectedMetric;
  int _selectedSplitIndex = 0;

  SplitsData? get _splitsData => widget.session.splitsData;
  List<Split> get _splits => _splitsData?.splits ?? const [];

  String _formatSplitDistance(Split split, SplitsData splitsData) {
    final km = splitsData.unit == SplitUnit.mile
        ? split.distance * UnitPreferencesService.milesToKm
        : split.distance;
    return UnitPreferencesService.instance.formatDistance(km, decimals: 2);
  }

  String _formatSpeed(double speedKmh) {
    final units = UnitPreferencesService.instance;
    return '${units.speedInPreferredUnit(speedKmh).toStringAsFixed(1)} ${units.speedUnit}';
  }

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _selectedMetric = _metricOptions().isNotEmpty
        ? _metricOptions().first
        : null;
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final splitsData = _splitsData;
    final splits = _splits;
    if (splitsData == null || splits.isEmpty) {
      return const SizedBox.shrink();
    }

    final metric = _selectedMetric ?? _metricOptions().first;
    final selectedSplit =
        splits[_selectedSplitIndex.clamp(0, splits.length - 1)];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, splitsData),
            const SizedBox(height: 14),
            _buildSummary(context, splitsData),
            const SizedBox(height: 14),
            _buildMetricSelector(),
            const SizedBox(height: 14),
            _buildInteractiveChart(context, splits, metric),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _buildSelectedSplitDetail(context, selectedSplit, metric),
            ),
            const SizedBox(height: 16),
            Text(
              'Splits'.tr(),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...splits.asMap().entries.map((entry) {
                    final index = entry.key;
                    final split = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildSplitCard(
                        context,
                        split: split,
                        index: index,
                        selected: index == _selectedSplitIndex,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, SplitsData splitsData) {
    final isCycling = widget.session.activityType == ActivityType.cycling;
    final subtitle = isCycling
        ? 'Pace, speed, heart rate and split details in one place'
        : 'Pace, effort, heart rate and split details in one place';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            Icons.auto_graph_rounded,
            color: AppTheme.resolveLightForeground(
              Colors.orange,
              AppTheme.shellSurface,
              tintAlpha: 0.12,
              minRatio: 3.0,
            ),
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Workout analysis'.tr(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.shellMuted,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            splitsData.unit == SplitUnit.km ? 'KM splits' : 'MI splits',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTheme.shellText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(BuildContext context, SplitsData splitsData) {
    final consistency = _calculateConsistency(splitsData);
    final trend = _calculateTrend(splitsData);
    final fatigue = _calculateFatigue(splitsData);
    final extras = <Widget>[
      _buildChip(
        'Avg pace',
        splitsData.computedAveragePaceSecondsPerKm != null
            ? UnitPreferencesService.instance.formatPaceSecondsPerKm(
                splitsData.computedAveragePaceSecondsPerKm!,
              )
            : splitsData.formattedAveragePace,
        Colors.blue,
      ),
      _buildChip(
        'Avg speed',
        splitsData.computedAverageSpeedKmh != null
            ? _formatSpeed(splitsData.computedAverageSpeedKmh!)
            : '--.- ${UnitPreferencesService.instance.speedUnit}',
        Colors.orange,
      ),
      _buildChip(
        'Fastest',
        splitsData.fastestKmSeconds != null
            ? UnitPreferencesService.instance.formatPaceSecondsPerKm(
                splitsData.fastestKmSeconds!,
              )
            : splitsData.formattedFastestPace,
        Colors.green,
      ),
      if (splitsData.slowestKmSeconds != null)
        _buildChip(
          'Slowest',
          UnitPreferencesService.instance.formatPaceSecondsPerKm(
            splitsData.slowestKmSeconds!,
          ),
          Colors.orange,
        ),
      if (consistency != null)
        _buildChip(
          'Consistency',
          '${consistency.toStringAsFixed(0)}%',
          Colors.purple,
        ),
      if (trend != null) _buildChip('Trend', trend, Colors.teal),
      if (fatigue != null) _buildChip('Fatigue', fatigue, Colors.red),
    ];

    return Wrap(spacing: 8, runSpacing: 8, children: extras);
  }

  Widget _buildMetricSelector() {
    final options = _metricOptions();
    if (options.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((metric) {
          final selected = metric == (_selectedMetric ?? options.first);
          final label = _metricLabel(metric);
          final icon = _metricIcon(metric);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              onSelected: (_) {
                setState(() {
                  _selectedMetric = metric;
                });
              },
              avatar: Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : AppTheme.shellMuted,
              ),
              label: Text(label),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppTheme.shellText,
              ),
              selectedColor: AppTheme.accessibleAmber,
              backgroundColor: AppTheme.shellBackground,
              side: BorderSide(
                color: selected
                    ? AppTheme.accessibleAmber
                    : AppTheme.inputBorderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildInteractiveChart(
    BuildContext context,
    List<Split> splits,
    _AnalysisMetric metric,
  ) {
    final values = splits
        .map((split) => _metricValue(split, metric))
        .whereType<double>()
        .toList();
    if (values.isEmpty) {
      return const SizedBox.shrink();
    }

    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = (maxValue - minValue).abs();
    final hasRange = range > 0.001;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _metricLabel(metric).toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: AppTheme.shellMuted,
                ),
              ),
              const Spacer(),
              Text(
                _metricSubtitle(metric),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.shellMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: splits.asMap().entries.map((entry) {
                    final index = entry.key;
                    final split = entry.value;
                    final value = _metricValue(split, metric) ?? 0;
                    final normalized = hasRange
                        ? (metric == _AnalysisMetric.pace
                              ? 1 - ((value - minValue) / range)
                              : (value - minValue) / range)
                        : 0.5;
                    final barHeight = 72 + normalized.clamp(0.0, 1.0) * 108;
                    final color = _metricColor(metric, value);
                    final isSelected = index == _selectedSplitIndex;

                    return CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        setState(() {
                          _selectedSplitIndex = index;
                        });
                      },
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              _formatMetricValue(metric, value),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: AppTheme.resolveLightForeground(
                                  color,
                                  AppTheme.shellBackground,
                                  minRatio: 4.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              height: barHeight,
                              width: isSelected ? 24 : 20,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppTheme.resolveLightForeground(
                                      color,
                                      AppTheme.shellBackground,
                                      minRatio: 4.5,
                                    ),
                                    AppTheme.resolveLightForeground(
                                      color,
                                      AppTheme.shellBackground,
                                      minRatio: 3.0,
                                    ),
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.15),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.shellText
                                      : Colors.transparent,
                                  width: 2.0,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.orange.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _splitLabel(split),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? AppTheme.accessibleAmber
                                      : AppTheme.shellMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedSplitDetail(
    BuildContext context,
    Split split,
    _AnalysisMetric metric,
  ) {
    final pace = split.computedPaceSecondsPerKm;
    final avgPace = _splitsData?.computedAveragePaceSecondsPerKm;
    final paceDelta = pace != null && avgPace != null ? pace - avgPace : null;
    final isFastest = split.number == _splitsData?.fastestSplitNumber;
    final isSlowest = split.number == _splitsData?.slowestSplitNumber;

    return Container(
      key: ValueKey('${split.number}-${metric.name}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _splitLabel(split),
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppTheme.resolveLightForeground(
                      Colors.orange,
                      AppTheme.shellBackground,
                      tintAlpha: 0.14,
                      minRatio: 4.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (isFastest)
                _flagChip('Fastest', Colors.green)
              else if (isSlowest)
                _flagChip('Slowest', Colors.deepOrange),
              const Spacer(),
              Text(
                _metricLabel(metric),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.shellMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _detailMetric('Pace', split.formattedPace)),
              Expanded(
                child: _detailMetric('Time', _formatDuration(split.time)),
              ),
              Expanded(
                child: _detailMetric(
                  'Distance',
                  _splitsData != null
                      ? _formatSplitDistance(split, _splitsData!)
                      : UnitPreferencesService.instance.formatDistance(
                          split.distance,
                          decimals: 2,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (split.activeTime != null)
                _miniMetric('Active', _formatDuration(split.activeTime!)),
              if (split.avgHeartRate != null)
                _miniMetric('HR', '${split.avgHeartRate!.toInt()} bpm'),
              if (split.cadence != null)
                _miniMetric('Cadence', '${split.cadence!.toInt()} spm'),
              if (split.computedAvgSpeedKmh != null)
                _miniMetric('Speed', _formatSpeed(split.computedAvgSpeedKmh!)),
              if (split.avgPower != null)
                _miniMetric('Power', '${split.avgPower} W'),
              if (split.elevationChange != null)
                _miniMetric(
                  'Elevation',
                  '${split.elevationChange! >= 0 ? '+' : ''}${split.elevationChange!.toStringAsFixed(0)} m',
                ),
              if (paceDelta != null)
                _miniMetric(
                  'Δ Pace',
                  '${paceDelta >= 0 ? '+' : '-'}${Split.formatPace(paceDelta.abs())}',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSplitCard(
    BuildContext context, {
    required Split split,
    required int index,
    required bool selected,
  }) {
    final color = selected ? Colors.orange : AppTheme.shellMuted;
    final metric = _selectedMetric ?? _metricOptions().first;
    final metricValue = _metricValue(split, metric);
    final metricText = metricValue != null
        ? _formatMetricValue(metric, metricValue)
        : '--';

    return Semantics(
      button: false,
      selected: selected,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedSplitIndex = index;
          });
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? Colors.orange.withValues(alpha: 0.10)
                : AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppTheme.accessibleAmber
                  : AppTheme.inputBorderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        '${split.number}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: color == Colors.orange
                              ? AppTheme.accessibleAmber
                              : AppTheme.shellText,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _splitLabel(split),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_splitsData != null ? _formatSplitDistance(split, _splitsData!) : UnitPreferencesService.instance.formatDistance(split.distance, decimals: 2)}  ·  ${_formatDuration(split.time)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.shellMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        metricText,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _metricLabel(metric),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.shellMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _miniMetric('Pace', split.formattedPace),
                  if (split.avgHeartRate != null)
                    _miniMetric('HR', '${split.avgHeartRate!.toInt()} bpm'),
                  if (split.computedAvgSpeedKmh != null)
                    _miniMetric(
                      'Speed',
                      _formatSpeed(split.computedAvgSpeedKmh!),
                    ),
                  if (split.avgPower != null)
                    _miniMetric('Power', '${split.avgPower} W'),
                  if (split.cadence != null)
                    _miniMetric('Cadence', '${split.cadence!.toInt()} spm'),
                  if (split.elevationChange != null)
                    _miniMetric(
                      'Elev',
                      '${split.elevationChange! >= 0 ? '+' : ''}${split.elevationChange!.toStringAsFixed(0)} m',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _flagChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: AppTheme.resolveLightForeground(
            color,
            AppTheme.shellBackground,
            tintAlpha: 0.12,
            minRatio: 4.5,
          ),
        ),
      ),
    );
  }

  Widget _detailMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTheme.shellMuted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _miniMetric(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Text.rich(
        TextSpan(
          style: const TextStyle(fontSize: 11),
          children: [
            TextSpan(
              text: '${label.tr()} ',
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text.rich(
        TextSpan(
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.resolveLightForeground(
              color,
              AppTheme.shellSurface,
              tintAlpha: 0.10,
              minRatio: 4.5,
            ),
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }

  List<_AnalysisMetric> _metricOptions() {
    final options = <_AnalysisMetric>[];
    final splits = _splits;
    final hasPace = splits.any((s) => s.computedPaceSecondsPerKm != null);
    final hasHR = splits.any((s) => s.avgHeartRate != null);
    final hasSpeed = splits.any((s) => s.computedAvgSpeedKmh != null);
    final hasElevation = splits.any((s) => s.elevationChange != null);
    final hasPower = splits.any((s) => s.avgPower != null);

    if (widget.session.activityType == ActivityType.running && hasPace) {
      options.add(_AnalysisMetric.pace);
    }
    if (widget.session.activityType == ActivityType.cycling && hasSpeed) {
      options.add(_AnalysisMetric.speed);
    }
    if (hasHR) options.add(_AnalysisMetric.heartRate);
    if (hasSpeed && !options.contains(_AnalysisMetric.speed)) {
      options.add(_AnalysisMetric.speed);
    }
    if (hasPace && !options.contains(_AnalysisMetric.pace)) {
      options.add(_AnalysisMetric.pace);
    }
    if (hasElevation) options.add(_AnalysisMetric.elevation);
    if (hasPower) options.add(_AnalysisMetric.power);

    return options.isEmpty ? [_AnalysisMetric.pace] : options;
  }

  double? _metricValue(Split split, _AnalysisMetric metric) {
    switch (metric) {
      case _AnalysisMetric.pace:
        return split.computedPaceSecondsPerKm;
      case _AnalysisMetric.heartRate:
        return split.avgHeartRate;
      case _AnalysisMetric.speed:
        return split.computedAvgSpeedKmh;
      case _AnalysisMetric.elevation:
        return split.elevationChange;
      case _AnalysisMetric.power:
        return split.avgPower?.toDouble();
    }
  }

  String _metricLabel(_AnalysisMetric metric) {
    switch (metric) {
      case _AnalysisMetric.pace:
        return 'Pace';
      case _AnalysisMetric.heartRate:
        return 'HR';
      case _AnalysisMetric.speed:
        return 'Speed';
      case _AnalysisMetric.elevation:
        return 'Elevation';
      case _AnalysisMetric.power:
        return 'Power';
    }
  }

  IconData _metricIcon(_AnalysisMetric metric) {
    switch (metric) {
      case _AnalysisMetric.pace:
        return Icons.speed_rounded;
      case _AnalysisMetric.heartRate:
        return Icons.favorite_rounded;
      case _AnalysisMetric.speed:
        return Icons.directions_run_rounded;
      case _AnalysisMetric.elevation:
        return Icons.terrain_rounded;
      case _AnalysisMetric.power:
        return Icons.bolt_rounded;
    }
  }

  String _metricSubtitle(_AnalysisMetric metric) {
    switch (metric) {
      case _AnalysisMetric.pace:
        return 'Faster splits are shown higher';
      case _AnalysisMetric.heartRate:
        return 'Measured in bpm';
      case _AnalysisMetric.speed:
        return 'Measured in ${UnitPreferencesService.instance.speedUnit}';
      case _AnalysisMetric.elevation:
        return 'Positive and negative changes';
      case _AnalysisMetric.power:
        return 'Measured in watts';
    }
  }

  Color _metricColor(_AnalysisMetric metric, double value) {
    switch (metric) {
      case _AnalysisMetric.pace:
        final avg = _splitsData?.computedAveragePaceSecondsPerKm;
        if (avg == null) return Colors.blue;
        if (value < avg * 0.95) return Colors.green;
        if (value > avg * 1.05) return Colors.red;
        return Colors.blue;
      case _AnalysisMetric.heartRate:
        return Colors.red;
      case _AnalysisMetric.speed:
        return Colors.orange;
      case _AnalysisMetric.elevation:
        return value >= 0 ? Colors.green : Colors.blue;
      case _AnalysisMetric.power:
        return Colors.purple;
    }
  }

  String _formatMetricValue(_AnalysisMetric metric, double value) {
    switch (metric) {
      case _AnalysisMetric.pace:
        return UnitPreferencesService.instance.formatPaceSecondsPerKm(value);
      case _AnalysisMetric.heartRate:
        return '${value.toInt()} bpm';
      case _AnalysisMetric.speed:
        return _formatSpeed(value);
      case _AnalysisMetric.elevation:
        return '${value >= 0 ? '+' : ''}${value.toStringAsFixed(0)} m';
      case _AnalysisMetric.power:
        return '${value.toInt()} W';
    }
  }

  String _splitLabel(Split split) {
    if (split.label != null && split.label!.trim().isNotEmpty) {
      return split.label!;
    }
    return 'Split ${split.number}';
  }

  double? _calculateConsistency(SplitsData splitsData) {
    final fastest = splitsData.fastestKmSeconds;
    final slowest = splitsData.slowestKmSeconds;
    if (fastest == null || slowest == null || fastest <= 0) return null;
    final spread = slowest - fastest;
    final avg = (slowest + fastest) / 2;
    return (100 - (spread / avg * 100)).clamp(0.0, 100.0);
  }

  String? _calculateTrend(SplitsData splitsData) {
    final paceSplits = splitsData.splits
        .where((split) => split.computedPaceSecondsPerKm != null)
        .toList();
    if (paceSplits.length < 2) return null;

    final first = paceSplits.first.computedPaceSecondsPerKm!;
    final last = paceSplits.last.computedPaceSecondsPerKm!;
    final delta = last - first;
    final threshold = first * 0.03;

    if (delta > threshold) return 'Fade';
    if (delta < -threshold) return 'Negative split';
    return 'Even';
  }

  String? _calculateFatigue(SplitsData splitsData) {
    final paceSplits = splitsData.splits
        .where((split) => split.computedPaceSecondsPerKm != null)
        .toList();
    if (paceSplits.length < 2) return null;

    final firstHalfAvg =
        paceSplits
            .take((paceSplits.length / 2).ceil())
            .map((split) => split.computedPaceSecondsPerKm!)
            .reduce((a, b) => a + b) /
        paceSplits.take((paceSplits.length / 2).ceil()).length;
    final secondHalfAvg =
        paceSplits
            .skip((paceSplits.length / 2).floor())
            .map((split) => split.computedPaceSecondsPerKm!)
            .reduce((a, b) => a + b) /
        paceSplits.skip((paceSplits.length / 2).floor()).length;

    final drift = secondHalfAvg - firstHalfAvg;
    if (drift > 30) return 'High';
    if (drift > 15) return 'Moderate';
    return 'Low';
  }

  String _formatDuration(Duration duration) =>
      RunCyraFormatters.formatVerboseDuration(duration);
}
