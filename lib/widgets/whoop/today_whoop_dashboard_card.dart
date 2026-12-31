import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../screens/profile/device_signal_command_screen.dart';
import '../../services/wellness/wellness_service.dart';
import '../../services/wellness/whoop_biometrics_engine_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/juice_metrics.dart';
import '../../theme/app_theme.dart';
import 'habit_impact_journal_sheet.dart';
import 'habit_impact_analytics_sheet.dart';
import '../cyra/cyra_route_title.dart';

/// The CYRA PULSE Tri-Dial Master Card for Today Dashboard.
///
/// Features:
/// 1. Branded CYRA PULSE readiness & biometrics badge
/// 2. Dominant Recovery Ring (0–100%) with ambient chromatic glow
/// 3. Day Cardio Load Ring (0.0–21.0) with recommended target range indicator
/// 4. Sleep Performance Ring (0–100%) with restorative sleep need fulfillment
/// 5. 3 Tactile Biometric Telemetry Cards: Resting HR, HRV (ms), Sleep Respiratory Rate
/// 6. Sickness warning badge (if nocturnal respiratory rate > 1.2 rpm above baseline)
/// 7. Quick launcher for Habit Impact Journal
class CyraPulseDashboardCard extends StatefulWidget {
  const CyraPulseDashboardCard({
    super.key,
    this.initialSnapshot,
    this.onTap,
    this.skipInitialFetch = false,
  });

  final WhoopBiometricsSnapshot? initialSnapshot;
  final VoidCallback? onTap;
  final bool skipInitialFetch;

  @override
  State<CyraPulseDashboardCard> createState() => _CyraPulseDashboardCardState();
}

/// Backward compatibility alias for legacy references

class _CyraPulseDashboardCardState extends State<CyraPulseDashboardCard> {
  final WhoopBiometricsEngineService _engine =
      WhoopBiometricsEngineService.instance;

  WhoopBiometricsSnapshot? _snapshot;
  bool _isLoading = false;
  bool _isConnectingHealth = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSnapshot != null) {
      _snapshot = widget.initialSnapshot;
    } else if (!widget.skipInitialFetch) {
      _loadSnapshot();
    } else {
      _snapshot = _engine.calculateSnapshot(
        todayHrv: 0.0,
        pastHrvs: const [],
        todayRhr: 0.0,
        pastRhrs: const [],
        actualSleepMinutes: 0,
        hasSufficientData: false,
      );
    }
  }

  @override
  void didUpdateWidget(covariant CyraPulseDashboardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSnapshot != null &&
        !identical(oldWidget.initialSnapshot, widget.initialSnapshot)) {
      _snapshot = widget.initialSnapshot;
      _isLoading = false;
    }
  }

  Future<void> _loadSnapshot() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await _engine.buildLiveSnapshot();
      if (mounted) {
        setState(() {
          _snapshot = snapshot;
          _isLoading = false;
        });
      }
    } catch (_) {
      // Graceful fallback to insufficient data state
      if (mounted) {
        setState(() {
          _snapshot = _engine.calculateSnapshot(
            todayHrv: 0.0,
            pastHrvs: const [],
            todayRhr: 0.0,
            pastRhrs: const [],
            actualSleepMinutes: 0,
            hasSufficientData: false,
          );
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _connectPlatformHealth() async {
    if (_isConnectingHealth) return;
    HapticFeedback.mediumImpact();
    setState(() => _isConnectingHealth = true);
    try {
      final result = await WellnessService.instance.authorizePlatformSource();
      if (!mounted) return;
      if (result.success) {
        await _loadSnapshot();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connected. Loading biometric data…'.tr())),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              defaultTargetPlatform == TargetPlatform.iOS
                  ? 'Apple Health access was not granted. Check Permissions in Settings.'
                        .tr()
                  : 'Health Connect is not connected. Check device permissions.'
                        .tr(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isConnectingHealth = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final bool isBaseline = snapshot == null || !snapshot.hasSufficientData;
    final resolved = !isBaseline
        ? snapshot
        : _engine.calculateSnapshot(
            todayHrv: 0.0,
            pastHrvs: const [],
            todayRhr: 0.0,
            pastRhrs: const [],
            actualSleepMinutes: 0,
            yesterdayStrain: 0.0,
            explicitDayStrain: 0.0,
            hasSufficientData: false,
          );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      padding: const EdgeInsets.all(20),
      child: _isLoading && snapshot == null
          ? SizedBox(
              height: 240,
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                    color: AppTheme.resolveLightForeground(
                      AppTheme.recoveryEmerald,
                      AppTheme.shellSurface,
                      minRatio: 4.5,
                    ),
                  ),
                ),
              ),
            )
          : _buildCardContent(resolved, isBaseline: isBaseline),
    );
  }

  Widget _buildCardContent(
    WhoopBiometricsSnapshot snapshot, {
    bool isBaseline = false,
  }) {
    final recoveryScore = snapshot.recoveryScore;
    final zone = snapshot.recoveryZone;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Editorial Header Row
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'Readiness'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            CyraFocusableTap(
              useMaterialInk: true,
              onTap: () {
                HapticFeedback.lightImpact();
                HabitImpactJournalSheet.show(context, onSaved: _loadSnapshot);
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  'Habit journal'.tr(context),
                  style: TextStyle(
                    color: AppTheme.resolveLightForeground(
                      const Color(0xFFFF5E3A),
                      AppTheme.shellSurface,
                      minRatio: 4.5,
                    ),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Sickness Warning Banner if triggered
        if (snapshot.isSicknessWarning) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppTheme.alertCoral.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.alertCoral.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.resolveLightForeground(
                    AppTheme.alertCoral,
                    AppTheme.shellSurface,
                    tintAlpha: 0.12,
                    minRatio: 3.0,
                  ),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    snapshot.sicknessWarningMessage ??
                        'Elevated sleeping respiratory rate. Possible infection or inflammation.'
                            .tr(context),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // VitalSync-inspired Radial Tick-Mark Arc Gauge
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadialTickArcGauge(
                progress: isBaseline ? 0.0 : recoveryScore / 100.0,
                activeColor: isBaseline
                    ? const Color(0xFF8E8E93)
                    : snapshot.zoneColor,
                valueText: isBaseline ? '—' : '$recoveryScore',
                unitText: isBaseline ? '' : '%',
                statusLabel: isBaseline
                    ? 'WAITING FOR DATA'.tr(context)
                    : zone.label.toUpperCase(),
              ),
              if (!isBaseline) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTelemetryStripColumn(
                          label: 'Recovery'.tr(context),
                          metric: DimmedFractionMetric(
                            integerPart: '$recoveryScore',
                            fractionOrUnitPart: '%',
                            primaryColor: const Color(0xFF111111),
                            fontSize: 18,
                            dimmedScale: 0.68,
                          ),
                        ),
                      ),
                      Container(
                        width: 0.5,
                        height: 28,
                        color: const Color(0xFFE5E5EA),
                      ),
                      Expanded(
                        child: _buildTelemetryStripColumn(
                          label: 'Strain'.tr(context),
                          metric: DimmedFractionMetric.fromNumber(
                            snapshot.dayStrain,
                            fractionDigits: 1,
                            primaryColor: const Color(0xFF111111),
                            fontSize: 18,
                            dimmedScale: 0.72,
                          ),
                        ),
                      ),
                      Container(
                        width: 0.5,
                        height: 28,
                        color: const Color(0xFFE5E5EA),
                      ),
                      Expanded(
                        child: _buildTelemetryStripColumn(
                          label: 'Sleep'.tr(context),
                          metric: DimmedFractionMetric(
                            integerPart: '${snapshot.sleepPerformancePercent}',
                            fractionOrUnitPart: '%',
                            primaryColor: const Color(0xFF111111),
                            fontSize: 18,
                            dimmedScale: 0.68,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isBaseline) ...[
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Connect Apple Health to track recovery, HRV, resting HR, and sleep.'
                  .tr(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _isConnectingHealth
                      ? null
                      : _connectPlatformHealth,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF111111),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF8E8E93),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).withDualContrastFocus(),
                  child: _isConnectingHealth
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: Semantics(
                            liveRegion: true,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Loading'.tr(),
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          defaultTargetPlatform == TargetPlatform.iOS
                              ? 'Connect Apple Health'.tr(context)
                              : 'Connect Health Connect'.tr(context),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Sensors & data sources'.tr(context),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.push(
                    context,
                    cyraPageRoute(
                      routeName: '/device_signal_command_screen',
                      title: 'Device Signal Command',
                      builder: (_) => DeviceSignalCommandScreen(
                        onUpdated: () async {
                          await _loadSnapshot();
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.tune_rounded,
                  color: Color(0xFF111111),
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ] else ...[
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Target strain {min}–{max} · {zone}'.trWith({
                'min': snapshot.strainTargetMin.toStringAsFixed(1),
                'max': snapshot.strainTargetMax.toStringAsFixed(1),
                'zone': zone.label,
              }, context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
        _buildVo2MaxCapsule(context, isBaseline: isBaseline),
        const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
        if (!isBaseline) ...[
          const SizedBox(height: 10),

          // Typographic 2x2 Biometrics Matrix
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'HRV',
                    value: '${snapshot.todayHrv.round()}',
                    unit: ' ms',
                    deltaText: _deltaString(
                      snapshot.todayHrv - snapshot.baselineHrvMean,
                      invertGood: false,
                    ),
                    deltaColor: _deltaColor(
                      snapshot.todayHrv - snapshot.baselineHrvMean,
                      invertGood: false,
                    ),
                    subtitle: snapshot.todayHrv >= snapshot.baselineHrvMean
                        ? 'ANS'
                        : 'Suppressed'.tr(context),
                  ),
                ),
                const VerticalDivider(
                  width: 24,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'Resting HR'.tr(context),
                    value: '${snapshot.todayRhr.round()}',
                    unit: ' bpm',
                    deltaText: _deltaString(
                      snapshot.todayRhr - snapshot.baselineRhrMean,
                      invertGood: true,
                    ),
                    deltaColor: _deltaColor(
                      snapshot.todayRhr - snapshot.baselineRhrMean,
                      invertGood: true,
                    ),
                    subtitle: snapshot.todayRhr <= snapshot.baselineRhrMean
                        ? 'Normal'.tr(context)
                        : 'Elevated'.tr(context),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'Sleep'.tr(context),
                    value:
                        '${snapshot.actualSleepMinutes ~/ 60}h ${(snapshot.actualSleepMinutes % 60).toString().padLeft(2, '0')}m',
                    unit: '',
                    deltaText: '{pct}% of need'.trWith({
                      'pct': '${snapshot.sleepPerformancePercent}',
                    }, context),
                    deltaColor: snapshot.sleepPerformancePercent >= 85
                        ? AppTheme.recoveryEmerald
                        : AppTheme.warningAmber,
                    subtitle: snapshot.sleepDebtMinutes > 0
                        ? 'Debt +{min}m'.trWith({
                            'min': '${snapshot.sleepDebtMinutes}',
                          }, context)
                        : 'No debt'.tr(context),
                  ),
                ),
                const VerticalDivider(
                  width: 24,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'Resp.'.tr(context),
                    value: snapshot.todayRespiratoryRate != null
                        ? snapshot.todayRespiratoryRate!.toStringAsFixed(1)
                        : '—',
                    unit: snapshot.todayRespiratoryRate == null ? '' : ' rpm',
                    deltaText: snapshot.isSicknessWarning
                        ? 'Elevated'.tr(context)
                        : 'In range'.tr(context),
                    deltaColor: snapshot.isSicknessWarning
                        ? AppTheme.alertCoral
                        : AppTheme.recoveryEmerald,
                    subtitle: snapshot.isSicknessWarning
                        ? 'Warning'.tr(context)
                        : 'Stable'.tr(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
        ],

        // Habit Impact Analytics Row
        CyraFocusableTap(
          useMaterialInk: true,
          expand: true,
          onTap: () {
            HapticFeedback.lightImpact();
            HabitImpactAnalyticsSheet.show(context);
          },
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Habit impact on recovery'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '30-day overview'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.lightDisclosureChevronColor,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoTelemetryCell({
    required String label,
    required String value,
    required String unit,
    required String deltaText,
    required Color deltaColor,
    String? subtitle,
  }) {
    final dotIndex = value.indexOf('.');
    final String primaryPart = dotIndex > 0
        ? value.substring(0, dotIndex)
        : value;
    final String dimmedPart = dotIndex > 0
        ? '${value.substring(dotIndex)}$unit'
        : unit;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          DimmedFractionMetric(
            integerPart: primaryPart,
            fractionOrUnitPart: dimmedPart,
            primaryColor: const Color(0xFF111111),
            dimmedColor: const Color(0xFF6C6C70),
            fontSize: 22,
            primaryWeight: FontWeight.w700,
            dimmedScale: 0.60,
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: deltaText,
                  style: TextStyle(
                    color: AppTheme.resolveLightForeground(
                      deltaColor,
                      AppTheme.shellSurface,
                      minRatio: 4.5,
                    ),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null)
                  TextSpan(
                    text: ' · $subtitle',
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryStripColumn({
    required String label,
    required Widget metric,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        metric,
      ],
    );
  }

  String _deltaString(double delta, {required bool invertGood}) {
    if (delta.abs() < 0.5) return 'In range'.tr();
    final sign = delta > 0 ? '+' : '';
    final arrow = delta > 0 ? '↑ ' : '↓ ';
    return '$arrow$sign${delta.toStringAsFixed(1)} vs 30d';
  }

  Color _deltaColor(double delta, {required bool invertGood}) {
    if (delta.abs() < 0.5) return const Color(0xFF6C6C70);
    if (invertGood) {
      // Lower RHR is good
      return delta < 0 ? AppTheme.recoveryEmerald : AppTheme.warningAmber;
    } else {
      // Higher HRV is good
      return delta > 0 ? AppTheme.recoveryEmerald : AppTheme.warningAmber;
    }
  }

  Widget _buildVo2MaxCapsule(
    BuildContext context, {
    bool isBaseline = false,
    double? estimatedVo2Max,
  }) {
    final hasMeasuredVo2 = !isBaseline && estimatedVo2Max != null;
    final classification = hasMeasuredVo2
        ? _getVo2Classification(estimatedVo2Max)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'VO2 Max',
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasMeasuredVo2
                      ? classification!.percentileText
                      : 'Calculated after your first GPS run'.tr(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            hasMeasuredVo2 ? estimatedVo2Max.toStringAsFixed(1) : '—',
            style: const TextStyle(
              color: Color(0xFF111111),
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  ({String label, String percentileText, Color color}) _getVo2Classification(
    double vo2,
  ) {
    // Exact Garmin Czech VO2 Max classification & 5-color gauge standard
    if (vo2 >= 55.0) {
      return (
        label: 'SUPERIOR'.tr(),
        percentileText: 'Top 5% for your age and sex'.tr(),
        color: const Color(0xFFBF5AF2), // Garmin Purple (Superior)
      );
    } else if (vo2 >= 49.0) {
      return (
        label: 'EXCELLENT'.tr(),
        percentileText: 'Top 20% for your age and sex'.tr(),
        color: const Color(0xFF0A84FF), // Garmin Blue (Excellent)
      );
    } else if (vo2 >= 43.0) {
      return (
        label: 'GOOD'.tr(),
        percentileText: 'Above average for your age and sex'.tr(),
        color: const Color(0xFF30D158), // Garmin Green (Good)
      );
    } else if (vo2 >= 36.0) {
      return (
        label: 'FAIR'.tr(),
        percentileText: 'Average for your age and sex'.tr(),
        color: const Color(0xFFFF9F0A), // Garmin Orange (Fair)
      );
    } else {
      return (
        label: 'POOR'.tr(),
        percentileText: 'Below average for your age and sex'.tr(),
        color: const Color(0xFFFF453A), // Garmin Red (Poor)
      );
    }
  }
}
