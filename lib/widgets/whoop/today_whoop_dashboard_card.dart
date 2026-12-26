import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../screens/profile/device_signal_command_screen.dart';
import '../../screens/wellness/vo2_max_estimator_screen.dart';
import '../../services/wellness/wellness_service.dart';
import '../../services/wellness/whoop_biometrics_engine_service.dart';
import '../cyra/juice_metrics.dart';
import 'whoop_colors.dart';
import 'habit_impact_journal_sheet.dart';
import 'habit_impact_analytics_sheet.dart';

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
typedef TodayWhoopDashboardCard = CyraPulseDashboardCard;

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
          const SnackBar(content: Text('Propojeno. Načítám biometrická data…')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              defaultTargetPlatform == TargetPlatform.iOS
                  ? 'Přístup k Apple Health nebyl udělen. Zkontrolujte Oprávnění v Nastavení.'
                  : 'Health Connect není připojen. Zkontrolujte oprávnění zařízení.',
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
                    color: WhoopColors.recoveryGreen,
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
            const Expanded(
              child: Text(
                'Připravenost',
                style: TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                HabitImpactJournalSheet.show(context, onSaved: _loadSnapshot);
              },
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  'Deník návyků',
                  style: TextStyle(
                    color: Color(0xFFFF5E3A),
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
              color: WhoopColors.alertRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: WhoopColors.alertRed.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: WhoopColors.alertRed,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    snapshot.sicknessWarningMessage ??
                        'Zvýšená dechová frekvence ve spánku. Možná infekce nebo silný zánět.',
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
                    ? 'ČEKÁ NA DATA'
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
                          label: 'Regenerace',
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
                          label: 'Zátěž',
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
                          label: 'Spánek',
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
          const Center(
            child: Text(
              'Připojte Apple Health pro sledování regenerace, HRV, klidového tepu a spánku.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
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
                  ),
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
                              ? 'Připojit Apple Health'
                              : 'Připojit Health Connect',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Senzory a zdroje dat',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: '/device_signal_command_screen',
                      ),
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
              'Cílová zátěž ${snapshot.strainTargetMin.toStringAsFixed(1)}–${snapshot.strainTargetMax.toStringAsFixed(1)} · ${zone.label}',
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
                        : 'Útlum',
                  ),
                ),
                const VerticalDivider(
                  width: 24,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'Klidový tep',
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
                        ? 'V klidu'
                        : 'Zvýšený',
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
                    label: 'Spánek',
                    value:
                        '${snapshot.actualSleepMinutes ~/ 60}h ${(snapshot.actualSleepMinutes % 60).toString().padLeft(2, '0')}m',
                    unit: '',
                    deltaText: '${snapshot.sleepPerformancePercent}% potřeby',
                    deltaColor: snapshot.sleepPerformancePercent >= 85
                        ? WhoopColors.recoveryGreen
                        : WhoopColors.warningYellow,
                    subtitle: snapshot.sleepDebtMinutes > 0
                        ? 'Dluh +${snapshot.sleepDebtMinutes}m'
                        : 'Bez dluhu',
                  ),
                ),
                const VerticalDivider(
                  width: 24,
                  thickness: 0.5,
                  color: Color(0xFFE5E5EA),
                ),
                Expanded(
                  child: _buildBentoTelemetryCell(
                    label: 'Dech',
                    value: snapshot.todayRespiratoryRate != null
                        ? snapshot.todayRespiratoryRate!.toStringAsFixed(1)
                        : '—',
                    unit: snapshot.todayRespiratoryRate == null ? '' : ' rpm',
                    deltaText: snapshot.isSicknessWarning
                        ? 'Zvýšený'
                        : 'V normě',
                    deltaColor: snapshot.isSicknessWarning
                        ? WhoopColors.alertRed
                        : WhoopColors.recoveryGreen,
                    subtitle: snapshot.isSicknessWarning
                        ? 'Varování'
                        : 'Stabilní',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
        ],

        // Habit Impact Analytics Row
        InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            HabitImpactAnalyticsSheet.show(context);
          },
          borderRadius: BorderRadius.circular(10),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vliv návyků na regeneraci',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '30denní přehled',
                        style: TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFAEAEB2),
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
                    color: deltaColor,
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
    if (delta.abs() < 0.5) return 'V normě';
    final sign = delta > 0 ? '+' : '';
    final arrow = delta > 0 ? '↑ ' : '↓ ';
    return '$arrow$sign${delta.toStringAsFixed(1)} vs 30d';
  }

  Color _deltaColor(double delta, {required bool invertGood}) {
    if (delta.abs() < 0.5) return const Color(0xFF6C6C70);
    if (invertGood) {
      // Lower RHR is good
      return delta < 0 ? WhoopColors.recoveryGreen : WhoopColors.warningYellow;
    } else {
      // Higher HRV is good
      return delta > 0 ? WhoopColors.recoveryGreen : WhoopColors.warningYellow;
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

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/vo2_max_estimator_screen'),
            builder: (_) => const Vo2MaxEstimatorScreen(),
          ),
        );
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
                        : (isBaseline
                              ? 'Spočítá se po prvním GPS běhu'
                              : 'Odhad v laboratoři VO2 Max (simulace)'),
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
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hasMeasuredVo2 ? estimatedVo2Max.toStringAsFixed(1) : '—',
                  style: const TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFAEAEB2),
                  size: 18,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ({String label, String percentileText, Color color}) _getVo2Classification(
    double vo2,
  ) {
    // Exact Garmin Czech VO2 Max classification & 5-color gauge standard
    if (vo2 >= 55.0) {
      return (
        label: 'VYNIKAJÍCÍ',
        percentileText: 'Horních 5 % pro váš věk a pohlaví',
        color: const Color(0xFFBF5AF2), // Garmin Purple (Superior)
      );
    } else if (vo2 >= 49.0) {
      return (
        label: 'VÝBORNÁ',
        percentileText: 'Horních 20 % pro váš věk a pohlaví',
        color: const Color(0xFF0A84FF), // Garmin Blue (Excellent)
      );
    } else if (vo2 >= 43.0) {
      return (
        label: 'DOBRÁ',
        percentileText: 'Nadprůměrná pro váš věk a pohlaví',
        color: const Color(0xFF30D158), // Garmin Green (Good)
      );
    } else if (vo2 >= 36.0) {
      return (
        label: 'USPOKOJIVÁ',
        percentileText: 'Průměrná pro váš věk a pohlaví',
        color: const Color(0xFFFF9F0A), // Garmin Orange (Fair)
      );
    } else {
      return (
        label: 'ŠPATNÁ',
        percentileText: 'Podprůměrná pro váš věk a pohlaví',
        color: const Color(0xFFFF453A), // Garmin Red (Poor)
      );
    }
  }
}
